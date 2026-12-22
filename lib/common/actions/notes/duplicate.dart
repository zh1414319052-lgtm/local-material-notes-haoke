import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/label/label.dart';
import '../../../models/note/note.dart';
import '../../../models/note/note_status.dart';
import '../../../providers/notes/notes_provider.dart';
import '../../../providers/notifiers/notifiers.dart';
import '../../../services/notes/notes_service.dart';
import '../../extensions/build_context_extension.dart';
import '../../ui/snack_bar_utils.dart';
import '../authentication.dart';
import 'select.dart';

Note _cloneNote(Note source, String copySuffix) {
  final now = DateTime.now();
  final duplicatedTitle = source.title.isEmpty ? '' : '${source.title} ($copySuffix)';

  return switch (source) {
    PlainTextNote note => PlainTextNote(
      archived: false,
      deleted: false,
      pinned: false,
      locked: note.locked,
      createdTime: now,
      editedTime: now,
      title: duplicatedTitle,
      content: note.content,
    ),
    MarkdownNote note => MarkdownNote(
      archived: false,
      deleted: false,
      pinned: false,
      locked: note.locked,
      createdTime: now,
      editedTime: now,
      title: duplicatedTitle,
      content: note.content,
    ),
    RichTextNote note => RichTextNote(
      archived: false,
      deleted: false,
      pinned: false,
      locked: note.locked,
      createdTime: now,
      editedTime: now,
      title: duplicatedTitle,
      content: note.content,
    ),
    ChecklistNote note => ChecklistNote(
      archived: false,
      deleted: false,
      pinned: false,
      locked: note.locked,
      createdTime: now,
      editedTime: now,
      title: duplicatedTitle,
      checkboxes: [...note.checkboxes],
      texts: [...note.texts],
    ),
  };
}

/// Duplicates [note] as a new available note with its labels preserved.
///
/// When [openDuplicate] is `true`, switches [currentNoteNotifier] directly to the duplicated note.
Future<Note?> duplicateNote(
  BuildContext context,
  WidgetRef ref, {
  required Note note,
  bool alreadyAuthenticated = false,
  bool openDuplicate = false,
}) async {
  if (!alreadyAuthenticated && !await authenticateIfRequired(context, [note])) {
    return null;
  }

  if (!context.mounted) {
    return null;
  }

  final copy = _cloneNote(note, context.l.note_copy_suffix);
  final labels = note.labels.toList();

  await NotesService().put(copy);
  if (labels.isNotEmpty) {
    await NotesService().putLabels(copy, labels);
  }

  await ref.read(notesProvider(status: NoteStatus.available).notifier).get();
  for (final label in labels) {
    await ref.read(notesProvider(status: NoteStatus.available, label: label).notifier).get();
  }

  if (openDuplicate) {
    currentNoteNotifier.value = copy;
  }

  if (context.mounted) {
    SnackBarUtils().show(context, text: context.l.snack_bar_duplicated(1));
  }

  return copy;
}

/// Duplicates all selected [notes] and exits selection mode.
Future<void> duplicateNotes(BuildContext context, WidgetRef ref, {required List<Note> notes}) async {
  if (notes.isEmpty) {
    return;
  }

  if (!await authenticateIfRequired(context, notes)) {
    return;
  }

  if (!context.mounted) {
    return;
  }

  final suffix = context.l.note_copy_suffix;
  final affectedLabels = <Label>{};
  for (final source in notes) {
    final copy = _cloneNote(source, suffix);
    final labels = source.labels.toList();
    await NotesService().put(copy);
    if (labels.isNotEmpty) {
      await NotesService().putLabels(copy, labels);
      affectedLabels.addAll(labels);
    }
  }

  await ref.read(notesProvider(status: NoteStatus.available).notifier).get();
  for (final label in affectedLabels) {
    await ref.read(notesProvider(status: NoteStatus.available, label: label).notifier).get();
  }

  if (context.mounted) {
    exitNotesSelectionMode(context, ref, notesStatus: notes.first.status);
    SnackBarUtils().show(context, text: context.l.snack_bar_duplicated(notes.length));
  }
}
