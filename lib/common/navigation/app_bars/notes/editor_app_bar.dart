import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';

import '../../../../models/note/note_status.dart';
import '../../../../providers/notifiers/notifiers.dart';
import '../../../actions/notes/about.dart';
import '../../../actions/notes/archive.dart';
import '../../../actions/notes/convert.dart';
import '../../../actions/notes/copy.dart';
import '../../../actions/notes/delete.dart';
import '../../../actions/notes/duplicate.dart';
import '../../../actions/notes/labels.dart';
import '../../../actions/notes/lock.dart';
import '../../../actions/notes/pin.dart';
import '../../../actions/notes/restore.dart';
import '../../../actions/notes/share.dart';
import '../../../actions/notes/unarchive.dart';
import '../../../constants/sizes.dart';
import '../../../extensions/build_context_extension.dart';
import '../../../preferences/preference_key.dart';
import '../../../system_utils.dart';
import '../../../widgets/placeholders/empty_placeholder.dart';
import '../../enums/editor/editor_archived_menu_option.dart';
import '../../enums/editor/editor_available_menu_option.dart';
import '../../enums/editor/editor_deleted_menu_option.dart';

/// Editor app bar with unified undo/redo across all note types, in-note find, duplicate, and type conversion.
class EditorAppBar extends ConsumerStatefulWidget {
  /// App bar of the editor page allowing to perform actions on the note.
  const EditorAppBar({super.key});

  @override
  ConsumerState<EditorAppBar> createState() => _BackAppBarState();
}

class _BackAppBarState extends ConsumerState<EditorAppBar> {
  void switchMode() {
    isEditModeNotifier.value = !isEditModeNotifier.value;
  }

  /// Action to perform on the available note depending on the selected [menuOption].
  Future<void> onAvailableMenuOptionSelected(EditorAvailableMenuOption menuOption) async {
    SystemUtils().closeKeyboard();

    final note = currentNoteNotifier.value;

    if (note == null) {
      return;
    }

    switch (menuOption) {
      case EditorAvailableMenuOption.copy:
        await copyNote(context, note: note, alreadyAuthenticated: true);
      case EditorAvailableMenuOption.share:
        await shareNote(context, note: note, alreadyAuthenticated: true);
      case EditorAvailableMenuOption.findInNote:
        editorSessionNotifier.value?.toggleFindBar();
      case EditorAvailableMenuOption.duplicate:
        await duplicateNote(context, ref, note: note, alreadyAuthenticated: true, openDuplicate: true);
      case EditorAvailableMenuOption.convertType:
        await convertNoteType(context, ref, note: note);
      case EditorAvailableMenuOption.pin:
      case EditorAvailableMenuOption.unpin:
        await togglePinNotes(context, ref, notes: [note]);
      case EditorAvailableMenuOption.lock:
      case EditorAvailableMenuOption.unlock:
        await toggleLockNotes(context, ref, notes: [note]);
      case EditorAvailableMenuOption.selectLabels:
        await selectLabels(context, ref, note: note);
      case EditorAvailableMenuOption.archive:
        await archiveNote(context, ref, note: note, pop: true);
      case EditorAvailableMenuOption.delete:
        await deleteNote(context, ref, note: note, pop: true);
      case EditorAvailableMenuOption.about:
        // Use the root navigator key to avoid popping to the lock screen
        await showAboutNote();
    }
  }

  /// Action to perform on the archived note depending on the selected [menuOption].
  Future<void> onArchivedMenuOptionSelected(EditorArchivedMenuOption menuOption) async {
    SystemUtils().closeKeyboard();

    final note = currentNoteNotifier.value;

    if (note == null) {
      return;
    }

    switch (menuOption) {
      case EditorArchivedMenuOption.copy:
        await copyNote(context, note: note, alreadyAuthenticated: true);
      case EditorArchivedMenuOption.share:
        await shareNote(context, note: note, alreadyAuthenticated: true);
      case EditorArchivedMenuOption.findInNote:
        editorSessionNotifier.value?.toggleFindBar();
      case EditorArchivedMenuOption.duplicate:
        await duplicateNote(context, ref, note: note, alreadyAuthenticated: true, openDuplicate: true);
      case EditorArchivedMenuOption.selectLabels:
        await selectLabels(context, ref, note: note);
      case EditorArchivedMenuOption.unarchive:
        await unarchiveNote(context, ref, note: note, pop: true);
      case EditorArchivedMenuOption.delete:
        await deleteNote(context, ref, note: note, pop: true);
      case EditorArchivedMenuOption.about:
        await showAboutNote();
    }
  }

  /// Action to perform on the deleted note depending on the selected [menuOption].
  Future<void> onDeletedMenuOptionSelected(EditorDeletedMenuOption menuOption) async {
    SystemUtils().closeKeyboard();

    final note = currentNoteNotifier.value;

    if (note == null) {
      return;
    }

    switch (menuOption) {
      case EditorDeletedMenuOption.restore:
        await restoreNote(context, ref, note: note, pop: true);
      case EditorDeletedMenuOption.deletePermanently:
        await permanentlyDeleteNote(context, ref, note: note, pop: true);
      case EditorDeletedMenuOption.about:
        await showAboutNote();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentNoteNotifier,
      builder: (context, note, _) {
        if (note == null) {
          return const EmptyPlaceholder();
        }

        final showEditorModeButton = PreferenceKey.editorModeButton.preferenceOrDefault;
        final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;
        final lockNote = PreferenceKey.lockNote.preferenceOrDefault;

        return ValueListenableBuilder(
          valueListenable: isEditModeNotifier,
          builder: (context, isEditMode, child) {
            return ValueListenableBuilder(
              valueListenable: editorSessionNotifier,
              builder: (context, session, _) {
                return AppBar(
                  leading: const BackButton(),
                  actions: [
                    if (note.status == NoteStatus.available && session != null) ...[
                      ValueListenableBuilder<bool>(
                        valueListenable: session.canUndo,
                        builder: (context, canUndo, _) {
                          return IconButton(
                            icon: const Icon(Icons.undo),
                            tooltip: context.l.tooltip_undo,
                            onPressed: canUndo ? session.undo : null,
                          );
                        },
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: session.canRedo,
                        builder: (context, canRedo, _) {
                          return IconButton(
                            icon: const Icon(Icons.redo),
                            tooltip: context.l.tooltip_redo,
                            onPressed: canRedo ? session.redo : null,
                          );
                        },
                      ),
                    ],
                    if (note.status != NoteStatus.deleted && session != null)
                      IconButton(
                        icon: const Icon(Icons.find_in_page_outlined),
                        tooltip: context.l.action_find_in_note,
                        onPressed: session.toggleFindBar,
                      ),
                    if (note.status == NoteStatus.available) ...[
                      if (showEditorModeButton)
                        IconButton(
                          icon: Icon(isEditMode ? Icons.visibility : Icons.edit),
                          tooltip: isEditMode
                              ? context.l.tooltip_fab_toggle_editor_mode_read
                              : context.l.tooltip_fab_toggle_editor_mode_edit,
                          onPressed: switchMode,
                        ),
                      PopupMenuButton<EditorAvailableMenuOption>(
                        itemBuilder: (context) => ([
                          EditorAvailableMenuOption.copy.popupMenuItem(context),
                          EditorAvailableMenuOption.share.popupMenuItem(context),
                          EditorAvailableMenuOption.duplicate.popupMenuItem(context),
                          EditorAvailableMenuOption.convertType.popupMenuItem(context),
                          const PopupMenuDivider(),
                          if (note.pinned) EditorAvailableMenuOption.unpin.popupMenuItem(context),
                          if (!note.pinned) EditorAvailableMenuOption.pin.popupMenuItem(context),
                          if (lockNote && note.locked) EditorAvailableMenuOption.unlock.popupMenuItem(context),
                          if (lockNote && !note.locked) EditorAvailableMenuOption.lock.popupMenuItem(context),
                          if (enableLabels) EditorAvailableMenuOption.selectLabels.popupMenuItem(context),
                          const PopupMenuDivider(),
                          EditorAvailableMenuOption.archive.popupMenuItem(context),
                          EditorAvailableMenuOption.delete.popupMenuItem(context),
                          const PopupMenuDivider(),
                          EditorAvailableMenuOption.about.popupMenuItem(context),
                        ]),
                        onSelected: onAvailableMenuOptionSelected,
                      ),
                    ],
                    if (note.status == NoteStatus.archived)
                      PopupMenuButton<EditorArchivedMenuOption>(
                        itemBuilder: (context) => ([
                          EditorArchivedMenuOption.copy.popupMenuItem(context),
                          EditorArchivedMenuOption.share.popupMenuItem(context),
                          EditorArchivedMenuOption.duplicate.popupMenuItem(context),
                          const PopupMenuDivider(),
                          EditorArchivedMenuOption.unarchive.popupMenuItem(context),
                          EditorArchivedMenuOption.delete.popupMenuItem(context),
                          const PopupMenuDivider(),
                          EditorArchivedMenuOption.about.popupMenuItem(context),
                        ]),
                        onSelected: onArchivedMenuOptionSelected,
                      ),
                    if (note.status == NoteStatus.deleted)
                      PopupMenuButton<EditorDeletedMenuOption>(
                        itemBuilder: (context) => ([
                          EditorDeletedMenuOption.restore.popupMenuItem(context),
                          EditorDeletedMenuOption.deletePermanently.popupMenuItem(context),
                          const PopupMenuDivider(),
                          EditorDeletedMenuOption.about.popupMenuItem(context),
                        ]),
                        onSelected: onDeletedMenuOptionSelected,
                      ),
                    Gap(Sizes.appBarEnd.size),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
