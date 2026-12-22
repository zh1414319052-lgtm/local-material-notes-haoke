import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../models/note/note.dart';
import '../../extensions/build_context_extension.dart';
import '../authentication.dart';
import 'copy.dart';

/// Shares [note] as plain text or Markdown (title and content).
///
/// Asks for authentication if [note] requires it, unless the user [alreadyAuthenticated] (in the editor).
Future<void> shareNote(BuildContext context, {required Note note, bool alreadyAuthenticated = false}) async {
  if (!alreadyAuthenticated && !await authenticateIfRequired(context, [note])) {
    return;
  }

  if (!context.mounted) {
    return;
  }

  final format = await resolveNoteOutputFormat(context, notes: [note], forShare: true);
  if (format == null) {
    return;
  }

  await SharePlus.instance.share(ShareParams(text: formatNoteForShare(note, format), subject: note.title));
}

/// Shares [notes] as plain text or Markdown (title and content), separated by dashes.
///
/// Asks for authentication if any of [notes] requires it.
Future<void> shareNotes(BuildContext context, {required List<Note> notes}) async {
  if (!await authenticateIfRequired(context, notes)) {
    return;
  }

  if (!context.mounted) {
    return;
  }

  final format = await resolveNoteOutputFormat(context, notes: notes, forShare: true);
  if (format == null) {
    return;
  }

  final text = notes.map((note) => formatNoteForShare(note, format)).join('\n\n----------\n\n').trim();

  if (!context.mounted) {
    return;
  }

  await SharePlus.instance.share(ShareParams(text: text, subject: context.l.action_share_subject(notes.length)));
}
