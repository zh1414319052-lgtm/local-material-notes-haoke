import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../common/constants/paddings.dart';
import '../../../../common/extensions/build_context_extension.dart';
import '../../../../common/preferences/preference_key.dart';
import '../../../../models/note/note.dart';
import '../../../../providers/notifiers/notifiers.dart';

/// Title editor.
class TitleEditor extends ConsumerStatefulWidget {
  /// Text field allowing to edit the title of a note.
  const TitleEditor({
    super.key,
    required this.readOnly,
    required this.isNewNote,
    required this.onChanged,
    required this.onSubmitted,
  });

  /// Whether the page is read only.
  final bool readOnly;

  /// Whether the note was just created.
  final bool isNewNote;

  /// Called when the title changes so saving can be debounced with content edits.
  final ValueChanged<Note> onChanged;

  /// Called when the title is submitted.
  final VoidCallback onSubmitted;

  @override
  ConsumerState<TitleEditor> createState() => _TitleEditorState();
}

class _TitleEditorState extends ConsumerState<TitleEditor> {
  /// Controller of the title of the note.
  late final TextEditingController titleController;
  String? _syncedNoteId;

  @override
  void initState() {
    super.initState();

    final current = currentNoteNotifier.value;
    _syncedNoteId = current?.id;
    titleController = TextEditingController(text: current?.title);
    currentNoteNotifier.addListener(_onCurrentNoteChanged);
  }

  void _onCurrentNoteChanged() {
    final current = currentNoteNotifier.value;
    if (current != null && current.id != _syncedNoteId) {
      _syncedNoteId = current.id;
      titleController.text = current.title;
    }
  }

  @override
  void dispose() {
    currentNoteNotifier.removeListener(_onCurrentNoteChanged);
    titleController.dispose();

    super.dispose();
  }

  /// Updates the [note]'s title and schedules a debounced save.
  void onChanged(Note? note, String? newTitle) {
    if (note == null || newTitle == null) {
      return;
    }

    note.title = newTitle;

    widget.onChanged(note);
  }

  @override
  Widget build(BuildContext context) {
    final focusTitleOnNewNote = PreferenceKey.focusTitleOnNewNote.preferenceOrDefault;
    final biggerTitles = PreferenceKey.biggerTitles.preferenceOrDefault;

    var titleStyle = biggerTitles ? Theme.of(context).textTheme.headlineSmall : Theme.of(context).textTheme.titleLarge;

    return Padding(
      padding: Paddings.pageHorizontal,
      child: ValueListenableBuilder(
        valueListenable: currentNoteNotifier,
        builder: (context, currentNote, child) {
          return TextField(
            readOnly: widget.readOnly,
            autofocus: widget.isNewNote && focusTitleOnNewNote,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            style: titleStyle,
            decoration: InputDecoration.collapsed(hintText: context.l.hint_title),
            controller: titleController,
            onChanged: (text) => onChanged(currentNote, text),
            onSubmitted: (_) => widget.onSubmitted(),
          );
        },
      ),
    );
  }
}
