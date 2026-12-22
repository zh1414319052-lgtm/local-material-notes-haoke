import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/note/note.dart';
import '../../../models/note/note_status.dart';
import '../../../models/note/types/note_type.dart';
import '../../../providers/notes/notes_provider.dart';
import '../../../providers/notifiers/notifiers.dart';
import '../../../services/notes/notes_service.dart';
import '../../extensions/build_context_extension.dart';
import '../../ui/snack_bar_utils.dart';

({List<bool> checkboxes, List<String> texts}) _parseLinesAsChecklist(String rawText) {
  final lines = rawText.split('\n').map((line) => line.trimRight()).where((line) => line.trim().isNotEmpty).toList();
  if (lines.isEmpty) {
    return (checkboxes: [false], texts: ['']);
  }

  final checkboxes = <bool>[];
  final texts = <String>[];
  final checkedPrefix = RegExp(r'^(?:[-*]\s*)?\[[xX]\]\s*|^✅\s*');
  final uncheckedPrefix = RegExp(r'^(?:[-*]\s*)?\[\s\]\s*|^⬜\s*|^[-*]\s+');

  for (final line in lines) {
    final trimmed = line.trimLeft();
    if (checkedPrefix.hasMatch(trimmed)) {
      checkboxes.add(true);
      texts.add(trimmed.replaceFirst(checkedPrefix, ''));
    } else if (uncheckedPrefix.hasMatch(trimmed)) {
      checkboxes.add(false);
      texts.add(trimmed.replaceFirst(uncheckedPrefix, ''));
    } else {
      checkboxes.add(false);
      texts.add(trimmed);
    }
  }

  return (checkboxes: checkboxes, texts: texts);
}

String _plainTextToFleatherJson(String plainText) {
  final normalized = plainText.endsWith('\n') ? plainText : '$plainText\n';

  return jsonEncode([
    {'insert': normalized},
  ]);
}

Note _buildConvertedNote(Note source, NoteType targetType) {
  final now = DateTime.now();

  return switch (targetType) {
    NoteType.plainText => PlainTextNote(
      archived: source.archived,
      deleted: source.deleted,
      pinned: source.pinned,
      locked: source.locked,
      createdTime: source.createdTime,
      editedTime: now,
      deletedTime: source.deletedTime,
      title: source.title,
      content: source.contentAsText.trimRight(),
    ),
    NoteType.markdown => MarkdownNote(
      archived: source.archived,
      deleted: source.deleted,
      pinned: source.pinned,
      locked: source.locked,
      createdTime: source.createdTime,
      editedTime: now,
      deletedTime: source.deletedTime,
      title: source.title,
      content: source.contentAsMarkdown.trimRight(),
    ),
    NoteType.richText => RichTextNote(
      archived: source.archived,
      deleted: source.deleted,
      pinned: source.pinned,
      locked: source.locked,
      createdTime: source.createdTime,
      editedTime: now,
      deletedTime: source.deletedTime,
      title: source.title,
      content: _plainTextToFleatherJson(source.contentAsText.trimRight()),
    ),
    NoteType.checklist => () {
      final sourceText = source is MarkdownNote ? source.content : source.contentAsMarkdown;
      final parsed = _parseLinesAsChecklist(sourceText);

      return ChecklistNote(
        archived: source.archived,
        deleted: source.deleted,
        pinned: source.pinned,
        locked: source.locked,
        createdTime: source.createdTime,
        editedTime: now,
        deletedTime: source.deletedTime,
        title: source.title,
        checkboxes: parsed.checkboxes,
        texts: parsed.texts,
      );
    }(),
  };
}

/// Prompts the user to convert [note] into another [NoteType], preserving title, metadata, and labels.
Future<void> convertNoteType(BuildContext context, WidgetRef ref, {required Note note}) async {
  final targetOptions = NoteType.values.where((type) => type != note.type).toList();
  if (targetOptions.isEmpty) {
    return;
  }

  final targetType = await showAdaptiveDialog<NoteType>(
    context: context,
    useRootNavigator: false,
    builder: (dialogContext) => SimpleDialog(
      title: Text(dialogContext.l.dialog_convert_type_title),
      children: [
        for (final type in targetOptions)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, type),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(type.icon),
              title: Text(type.title(dialogContext)),
            ),
          ),
      ],
    ),
  );

  if (targetType == null) {
    return;
  }

  final labels = note.labels.toList();
  final converted = _buildConvertedNote(note, targetType);

  await NotesService().put(converted);
  if (labels.isNotEmpty) {
    await NotesService().putLabels(converted, labels);
  }
  await NotesService().delete(note);

  currentNoteNotifier.value = converted;

  final status = converted.status;
  await ref.read(notesProvider(status: status).notifier).get();
  if (status == NoteStatus.available) {
    for (final label in labels) {
      await ref.read(notesProvider(status: status, label: label).notifier).get();
    }
  }

  if (context.mounted) {
    SnackBarUtils().show(context, text: context.l.snack_bar_converted_type(targetType.title(context)));
  }
}
