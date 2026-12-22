import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/note/note.dart';
import '../../extensions/build_context_extension.dart';
import '../../preferences/enums/share_format.dart';
import '../../ui/snack_bar_utils.dart';
import '../authentication.dart';

/// Resolves whether to output [notes] as plain text or Markdown based on preferences and note types.
///
/// Returns `null` if the user cancels the format picker sheet.
Future<ShareFormat?> resolveNoteOutputFormat(
  BuildContext context, {
  required List<Note> notes,
  required bool forShare,
}) async {
  // Plain text notes have no distinct Markdown representation
  final hasFormattedNote = notes.any((note) => note is! PlainTextNote);
  if (!hasFormattedNote) {
    return ShareFormat.plainText;
  }

  final pref = ShareFormat.fromPreference();
  if (pref != ShareFormat.ask) {
    return pref;
  }

  if (!context.mounted) {
    return null;
  }

  return showModalBottomSheet<ShareFormat>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                forShare ? sheetContext.l.dialog_share_format_title : sheetContext.l.dialog_copy_format_title,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.text_fields),
            title: Text(sheetContext.l.share_format_plain_text),
            onTap: () => Navigator.pop(sheetContext, ShareFormat.plainText),
          ),
          ListTile(
            leading: const Icon(Icons.code),
            title: Text(sheetContext.l.share_format_markdown),
            onTap: () => Navigator.pop(sheetContext, ShareFormat.markdown),
          ),
        ],
      ),
    ),
  );
}

/// Formats [note] for clipboard copy in [format].
String formatNoteForCopy(Note note, ShareFormat format) {
  if (format == ShareFormat.markdown) {
    return note.contentAsMarkdown.trim();
  }

  return note.contentPreview;
}

/// Formats [note] for sharing (including title) in [format].
String formatNoteForShare(Note note, ShareFormat format) {
  if (format == ShareFormat.markdown) {
    final body = note.contentAsMarkdown.trim();

    return note.isTitleEmpty ? body : '# ${note.title}\n\n$body';
  }

  return note.shareText;
}

/// Copies the content of [note] to the clipboard in the chosen format.
///
/// Asks for authentication if [note] requires it, unless the user [alreadyAuthenticated] (in the editor).
Future<void> copyNote(BuildContext context, {required Note note, bool alreadyAuthenticated = false}) async {
  if (!alreadyAuthenticated && !await authenticateIfRequired(context, [note])) {
    return;
  }

  if (!context.mounted) {
    return;
  }

  final format = await resolveNoteOutputFormat(context, notes: [note], forShare: false);
  if (format == null) {
    return;
  }

  await Clipboard.setData(ClipboardData(text: formatNoteForCopy(note, format)));

  if (context.mounted) {
    SnackBarUtils().show(context, text: context.l.snack_bar_copied(1));
  }
}

/// Copies the content of [notes] to the clipboard in the chosen format.
///
/// Asks for authentication if any of [notes] requires it.
Future<void> copyNotes(BuildContext context, {required List<Note> notes}) async {
  if (!await authenticateIfRequired(context, notes)) {
    return;
  }

  if (!context.mounted) {
    return;
  }

  final format = await resolveNoteOutputFormat(context, notes: notes, forShare: false);
  if (format == null) {
    return;
  }

  final text = notes.map((note) => formatNoteForCopy(note, format)).join('\n\n\n').trim();

  await Clipboard.setData(ClipboardData(text: text));

  if (context.mounted) {
    SnackBarUtils().show(context, text: context.l.snack_bar_copied(notes.length));
  }
}
