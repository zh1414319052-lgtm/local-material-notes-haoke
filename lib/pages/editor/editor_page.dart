import 'dart:async';

import 'package:fleather/fleather.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';

import '../../common/actions/notes/edit.dart';
import '../../common/constants/constants.dart';
import '../../common/constants/paddings.dart';
import '../../common/extensions/build_context_extension.dart';
import '../../common/navigation/app_bars/notes/editor_app_bar.dart';
import '../../common/navigation/top_navigation.dart';
import '../../common/preferences/preference_key.dart';
import '../../common/widgets/placeholders/loading_placeholder.dart';
import '../../models/note/note.dart';
import '../../models/note/note_status.dart';
import '../../providers/notes/notes_provider.dart';
import '../../providers/notifiers/notifiers.dart';
import '../lock/lock_page.dart';
import 'editor_session_controller.dart';
import 'widgets/editor_find_bar.dart';
import 'widgets/editor_labels_list.dart';
import 'widgets/editors/checklist_editor.dart';
import 'widgets/editors/markdown_editor.dart';
import 'widgets/editors/plain_text_editor.dart';
import 'widgets/editors/rich_text_editor.dart';
import 'widgets/editors/title_editor.dart';
import 'widgets/toolbar/markdown_toolbar.dart';
import 'widgets/toolbar/toolbar.dart';

/// Editor page.
class EditorPage extends ConsumerStatefulWidget {
  /// Page allowing to edit a note.
  const EditorPage({super.key, required this.isNewNote});

  /// Whether the note was just created.
  final bool isNewNote;

  @override
  ConsumerState<EditorPage> createState() => _EditorState();
}

class _EditorState extends ConsumerState<EditorPage> {
  Timer? saveDebounce;
  Note? pendingNote;

  late final EditorSessionController _sessionController;

  FleatherController? _fleatherController;
  RichTextNote? _fleatherControllerNote;

  TextEditingController? _markdownController;
  MarkdownNote? _markdownControllerNote;

  /// Saves the pending changes when the application goes to the background, where it can be killed.
  late final AppLifecycleListener appLifecycleListener;

  @override
  void initState() {
    super.initState();

    _sessionController = EditorSessionController();
    editorSessionNotifier.value = _sessionController;

    appLifecycleListener = AppLifecycleListener(onPause: savePendingNote);

    // If this is a new note, force the editor to be in edit mode on first build
    if (widget.isNewNote) {
      isEditModeNotifier.value = true;
    }
  }

  @override
  void dispose() {
    appLifecycleListener.dispose();

    savePendingNote(globalRef);

    // ignore: riverpod_lint/avoid_ref_inside_state_dispose
    globalRef.read(notesProvider(status: NoteStatus.available).notifier).removeEmpty();
    // ignore: riverpod_lint/avoid_ref_inside_state_dispose
    globalRef.read(notesProvider(status: NoteStatus.archived).notifier).removeEmpty();

    if (editorSessionNotifier.value == _sessionController) {
      editorSessionNotifier.value = null;
    }
    _sessionController.dispose();

    fleatherControllerNotifier.value = null;
    _fleatherController?.dispose();
    _markdownController?.dispose();

    super.dispose();
  }

  void requestEditorFocus() {
    editorFocusNode.requestFocus();
  }

  /// If a save is waiting to happen, performs it immediately.
  void savePendingNote([WidgetRef? widgetRef]) {
    final note = pendingNote;
    if (note == null) {
      return;
    }

    saveDebounce?.cancel();
    if (note.deleted) {
      pendingNote = null;

      return;
    }

    save(note, widgetRef);
  }

  void scheduleSave(Note note) {
    pendingNote = note;
    _sessionController.bumpStats();

    saveDebounce?.cancel();
    saveDebounce = Timer(const Duration(milliseconds: 1000), () => save(note));
  }

  void save(Note note, [WidgetRef? widgetRef]) {
    editNote(widgetRef ?? ref, note);

    pendingNote = null;
  }

  FleatherController getFleatherController(RichTextNote note) {
    // Do not reset the controller if the note hasn't changed (happens when the editing mode switches)
    if (_fleatherController != null && _fleatherControllerNote == note) {
      return _fleatherController!;
    }

    _fleatherController?.dispose();
    _fleatherController = FleatherController(
      document: note.document,
      autoFormats: AutoFormats(
        autoFormats: [
          const AutoFormatLinks(),
          const MarkdownInlineShortcuts(),
          const MarkdownLineShortcuts(),
          const AutoTextDirection(),
        ],
      ),
    );
    _fleatherControllerNote = note;

    return _fleatherController!;
  }

  TextEditingController getMarkdownController(MarkdownNote note) {
    if (_markdownController != null && _markdownControllerNote == note) {
      return _markdownController!;
    }

    _markdownController?.dispose();
    _markdownController = TextEditingController(text: note.content);
    _markdownControllerNote = note;

    return _markdownController!;
  }

  Widget _buildLiveStatsBar(BuildContext context, Note note) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant);

    return ValueListenableBuilder<int>(
      valueListenable: _sessionController.statsTick,
      builder: (context, _, _) {
        final words = note.wordsCount;
        final readingMinutes = words == 0 ? 0 : (words / 220).ceil().clamp(1, 999);
        final statsText = switch (note) {
          ChecklistNote checklistNote =>
            '${context.l.checklist_progress(checklistNote.checkboxes.where((c) => c).length, checklistNote.checkboxes.length)} · ${context.l.editor_stats_words_read(words, readingMinutes)}',
          _ => context.l.editor_stats_words_read(words, readingMinutes),
        };

        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 16, 4),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(statsText, style: textStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentNoteNotifier,
      builder: (context, currentNote, child) {
        return ValueListenableBuilder(
          valueListenable: isEditModeNotifier,
          builder: (context, isEditorInEditMode, child) {
            if (currentNote == null) {
              return const LoadingPlaceholder();
            }

            final showEditorModeButton = PreferenceKey.editorModeButton.preferenceOrDefault;
            final focusTitleOnNewNote = PreferenceKey.focusTitleOnNewNote.preferenceOrDefault;
            final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;
            final showLabelsListInEditorPage = PreferenceKey.showLabelsListInEditorPage.preferenceOrDefault;
            final showEditorWordCount = PreferenceKey.showEditorWordCount.preferenceOrDefault;

            final readOnly = currentNote.deleted || (showEditorModeButton && !isEditorInEditMode);
            final autofocus = widget.isNewNote && !focusTitleOnNewNote;
            final showLabelsList =
                enableLabels && showLabelsListInEditorPage && currentNote.labelsVisibleSorted.isNotEmpty;

            Widget contentEditor;
            Widget? toolbar;
            switch (currentNote) {
              case PlainTextNote note:
                fleatherControllerNotifier.value = null;
                contentEditor = PlainTextEditor(
                  key: ValueKey('plain_${note.id}'),
                  note: note,
                  readOnly: readOnly,
                  autofocus: autofocus,
                  onChanged: scheduleSave,
                  session: _sessionController,
                );
              case RichTextNote note:
                final fleatherController = getFleatherController(note);
                fleatherControllerNotifier.value = fleatherController;
                contentEditor = RichTextEditor(
                  key: ValueKey('rich_${note.id}'),
                  note: note,
                  fleatherController: fleatherController,
                  readOnly: readOnly,
                  autofocus: autofocus,
                  onChanged: scheduleSave,
                  session: _sessionController,
                );
                toolbar = Toolbar(fleatherController: fleatherController);
              case MarkdownNote note:
                fleatherControllerNotifier.value = null;
                final markdownController = getMarkdownController(note);
                contentEditor = MarkdownEditor(
                  key: ValueKey('md_${note.id}'),
                  note: note,
                  controller: markdownController,
                  readOnly: readOnly,
                  autofocus: autofocus,
                  onChanged: scheduleSave,
                  session: _sessionController,
                );
                toolbar = MarkdownToolbar(
                  controller: markdownController,
                  onChanged: () {
                    note.content = markdownController.text;
                    scheduleSave(note);
                  },
                );
              case ChecklistNote note:
                fleatherControllerNotifier.value = null;
                contentEditor = ChecklistEditor(
                  key: ValueKey('checklist_${note.id}'),
                  note: note,
                  isNewNote: widget.isNewNote,
                  readOnly: readOnly,
                  onChanged: scheduleSave,
                  session: _sessionController,
                );
            }

            final editor = Scaffold(
              appBar: const TopNavigation(appbar: EditorAppBar(), notesStatus: NoteStatus.available),
              body: Column(
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: _sessionController.findBarVisible,
                    builder: (context, visible, _) {
                      final reduceMotion = MediaQuery.disableAnimationsOf(context);

                      return AnimatedSize(
                        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: visible ? EditorFindBar(session: _sessionController) : const SizedBox.shrink(),
                      );
                    },
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        TitleEditor(
                          readOnly: readOnly,
                          isNewNote: widget.isNewNote,
                          onChanged: scheduleSave,
                          onSubmitted: requestEditorFocus,
                        ),
                        const Gap(8.0),
                        Expanded(child: contentEditor),
                      ],
                    ),
                  ),
                  SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showEditorWordCount) _buildLiveStatsBar(context, currentNote),
                        if (showLabelsList)
                          Padding(
                            padding: Paddings.vertical(2),
                            child: EditorLabelsList(readOnly: readOnly),
                          ),
                        if (toolbar != null && !readOnly && !currentNote.deleted) toolbar,
                      ],
                    ),
                  ),
                ],
              ),
            );

            // If the note should not be locked, directly return the editor
            if (!currentNote.requiresAuthentication) {
              return editor;
            }

            return ValueListenableBuilder(
              valueListenable: lockNoteNotifier,
              builder: (context, locked, child) {
                return locked
                    ? LockPage(
                        back: false,
                        lockNotifier: lockNoteNotifier,
                        description: context.l.lock_page_description_note,
                        reason: context.l.lock_page_reason_note,
                      )
                    : editor;
              },
            );
          },
        );
      },
    );
  }
}
