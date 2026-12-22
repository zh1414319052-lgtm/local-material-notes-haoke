import 'dart:convert';
import 'dart:isolate';

import 'package:isar_community/isar.dart';
import 'package:parchment/parchment.dart';
import 'package:remove_markdown/remove_markdown.dart';

import '../../models/label/label.dart';
import '../../models/note/note.dart';
import '../../models/note/note_status.dart';
import '../../models/note/types/note_type.dart';
import '../database_service.dart';

/// Matches any CJK ideograph, Hiragana, Katakana, or Hangul character.
final RegExp _cjkCharacterRegex = RegExp(r'[\u3040-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uAC00-\uD7AF\uF900-\uFAFF]');

/// Result of a background full-text search grouped into title matches and content matches.
typedef SearchNotesMatchIds = ({List<(NoteType, int)> titleMatches, List<(NoteType, int)> contentMatches});

/// Returns whether [query] is long enough to trigger a search.
///
/// Allows a single character when [query] contains CJK characters, and requires at least 2 characters otherwise.
bool isValidSearchQuery(String query) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) {
    return false;
  }

  return trimmed.length >= 2 || _cjkCharacterRegex.hasMatch(trimmed);
}

/// Splits [query] into normalized lowercase search terms.
List<String> tokenizeSearchQuery(String query) {
  return query.trim().toLowerCase().split(RegExp(r'\s+')).where((term) => term.isNotEmpty).toList();
}

/// Runs a full-text search across titles and note contents inside a background isolate.
///
/// Locked notes (and notes with a locked label when [lockLabel] is enabled) are matched only by their title so
/// protected content is never disclosed in search results.
Future<SearchNotesMatchIds> searchNotesInIsolate({
  required String databaseName,
  required String databaseDirectory,
  required String query,
  required NoteStatus notesStatus,
  required String? label,
  required bool lockNote,
  required bool lockLabel,
  required int contentLimit,
}) {
  return Isolate.run(
    () => _searchNotesInDatabase(
      databaseName: databaseName,
      databaseDirectory: databaseDirectory,
      query: query,
      notesStatus: notesStatus,
      label: label,
      lockNote: lockNote,
      lockLabel: lockLabel,
      contentLimit: contentLimit,
    ),
  );
}

Future<SearchNotesMatchIds> _searchNotesInDatabase({
  required String databaseName,
  required String databaseDirectory,
  required String query,
  required NoteStatus notesStatus,
  required String? label,
  required bool lockNote,
  required bool lockLabel,
  required int contentLimit,
}) async {
  final terms = tokenizeSearchQuery(query);
  if (terms.isEmpty) {
    return (titleMatches: <(NoteType, int)>[], contentMatches: <(NoteType, int)>[]);
  }

  final archived = notesStatus == NoteStatus.archived;
  final deleted = notesStatus == NoteStatus.deleted;

  final isar = await Isar.open(
    DatabaseService.schemas,
    name: databaseName,
    directory: databaseDirectory,
    inspector: false,
  );

  try {
    final titleMatches = <(NoteType, int)>[];
    final titleMatchKeys = <(NoteType, int)>{};

    // 1. Collect all title matches across all four collections (case-insensitive substring match for every term)
    final plainTitleIds = await isar.plainTextNotes
        .filter()
        .archivedEqualTo(archived)
        .deletedEqualTo(deleted)
        .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
        .allOf<String, PlainTextNote>(terms, (q, term) => q.titleContains(term, caseSensitive: false))
        .isarIdProperty()
        .findAll();
    for (final id in plainTitleIds) {
      final entry = (NoteType.plainText, id);
      if (titleMatchKeys.add(entry)) {
        titleMatches.add(entry);
      }
    }

    final markdownTitleIds = await isar.markdownNotes
        .filter()
        .archivedEqualTo(archived)
        .deletedEqualTo(deleted)
        .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
        .allOf<String, MarkdownNote>(terms, (q, term) => q.titleContains(term, caseSensitive: false))
        .isarIdProperty()
        .findAll();
    for (final id in markdownTitleIds) {
      final entry = (NoteType.markdown, id);
      if (titleMatchKeys.add(entry)) {
        titleMatches.add(entry);
      }
    }

    final richTitleIds = await isar.richTextNotes
        .filter()
        .archivedEqualTo(archived)
        .deletedEqualTo(deleted)
        .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
        .allOf<String, RichTextNote>(terms, (q, term) => q.titleContains(term, caseSensitive: false))
        .isarIdProperty()
        .findAll();
    for (final id in richTitleIds) {
      final entry = (NoteType.richText, id);
      if (titleMatchKeys.add(entry)) {
        titleMatches.add(entry);
      }
    }

    final checklistTitleIds = await isar.checklistNotes
        .filter()
        .archivedEqualTo(archived)
        .deletedEqualTo(deleted)
        .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
        .allOf<String, ChecklistNote>(terms, (q, term) => q.titleContains(term, caseSensitive: false))
        .isarIdProperty()
        .findAll();
    for (final id in checklistTitleIds) {
      final entry = (NoteType.checklist, id);
      if (titleMatchKeys.add(entry)) {
        titleMatches.add(entry);
      }
    }

    // 2. Collect content matches in bounded batches, skipping locked notes and title-matched notes
    final contentMatches = <(NoteType, int)>[];
    const batchSize = 50;

    bool isProtected(Note note) {
      if (lockNote && note.locked) {
        return true;
      }
      if (lockLabel) {
        note.labels.loadSync();
        if (note.labels.any((noteLabel) => noteLabel.locked)) {
          return true;
        }
      }

      return false;
    }

    // Plain text content
    var offset = 0;
    while (contentMatches.length < contentLimit) {
      final batch = await isar.plainTextNotes
          .filter()
          .archivedEqualTo(archived)
          .deletedEqualTo(deleted)
          .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
          .allOf<String, PlainTextNote>(terms, (q, term) => q.contentContains(term, caseSensitive: false))
          .offset(offset)
          .limit(batchSize)
          .findAll();
      if (batch.isEmpty) {
        break;
      }

      for (final note in batch) {
        final entry = (NoteType.plainText, note.isarId);
        if (titleMatchKeys.contains(entry) || isProtected(note)) {
          continue;
        }
        contentMatches.add(entry);
        if (contentMatches.length >= contentLimit) {
          break;
        }
      }

      if (batch.length < batchSize) {
        break;
      }
      offset += batchSize;
    }

    // Markdown content (verify against stripped plain text so syntax tokens do not false-match)
    offset = 0;
    while (contentMatches.length < contentLimit) {
      final batch = await isar.markdownNotes
          .filter()
          .archivedEqualTo(archived)
          .deletedEqualTo(deleted)
          .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
          .allOf<String, MarkdownNote>(terms, (q, term) => q.contentContains(term, caseSensitive: false))
          .offset(offset)
          .limit(batchSize)
          .findAll();
      if (batch.isEmpty) {
        break;
      }

      for (final note in batch) {
        final entry = (NoteType.markdown, note.isarId);
        if (titleMatchKeys.contains(entry) || isProtected(note)) {
          continue;
        }
        final plainText = note.content.removeMarkdown().toLowerCase();
        if (terms.every(plainText.contains)) {
          contentMatches.add(entry);
          if (contentMatches.length >= contentLimit) {
            break;
          }
        }
      }

      if (batch.length < batchSize) {
        break;
      }
      offset += batchSize;
    }

    // Rich text content (verify against decoded Parchment plain text so JSON keys like "insert" do not false-match)
    offset = 0;
    while (contentMatches.length < contentLimit) {
      final batch = await isar.richTextNotes
          .filter()
          .archivedEqualTo(archived)
          .deletedEqualTo(deleted)
          .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
          .allOf<String, RichTextNote>(terms, (q, term) => q.contentContains(term, caseSensitive: false))
          .offset(offset)
          .limit(batchSize)
          .findAll();
      if (batch.isEmpty) {
        break;
      }

      for (final note in batch) {
        final entry = (NoteType.richText, note.isarId);
        if (titleMatchKeys.contains(entry) || isProtected(note)) {
          continue;
        }
        final plainText = _decodeRichTextPlainText(note.content).toLowerCase();
        if (terms.every(plainText.contains)) {
          contentMatches.add(entry);
          if (contentMatches.length >= contentLimit) {
            break;
          }
        }
      }

      if (batch.length < batchSize) {
        break;
      }
      offset += batchSize;
    }

    // Checklist content (each term must appear in at least one item's text)
    offset = 0;
    while (contentMatches.length < contentLimit) {
      final batch = await isar.checklistNotes
          .filter()
          .archivedEqualTo(archived)
          .deletedEqualTo(deleted)
          .optional(label != null, (q) => q.labels((q2) => q2.nameEqualTo(label!)))
          .allOf<String, ChecklistNote>(terms, (q, term) => q.textsElementContains(term, caseSensitive: false))
          .offset(offset)
          .limit(batchSize)
          .findAll();
      if (batch.isEmpty) {
        break;
      }

      for (final note in batch) {
        final entry = (NoteType.checklist, note.isarId);
        if (titleMatchKeys.contains(entry) || isProtected(note)) {
          continue;
        }
        contentMatches.add(entry);
        if (contentMatches.length >= contentLimit) {
          break;
        }
      }

      if (batch.length < batchSize) {
        break;
      }
      offset += batchSize;
    }

    return (titleMatches: titleMatches, contentMatches: contentMatches);
  } finally {
    await isar.close();
  }
}

/// Decodes Fleather/Parchment JSON into plain text without touching the main-isolate logger.
String _decodeRichTextPlainText(String content) {
  try {
    final decoded = jsonDecode(content);
    if (decoded is List) {
      return ParchmentDocument.fromJson(decoded).toPlainText();
    }
  } catch (_) {
    // Fall back to raw text if the stored delta JSON is malformed
  }

  return content;
}
