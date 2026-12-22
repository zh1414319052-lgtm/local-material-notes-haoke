import 'dart:async';
import 'dart:convert';

import 'package:fleather/fleather.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../common/constants/constants.dart';
import '../../../../common/constants/paddings.dart';
import '../../../../common/extensions/build_context_extension.dart';
import '../../../../common/system_utils.dart';
import '../../../../common/preferences/enums/font.dart';
import '../../../../common/preferences/preference_key.dart';
import '../../../../models/note/note.dart';
import '../../../../providers/notifiers/notifiers.dart';
import '../../editor_session_controller.dart';

/// Rich text editor.
class RichTextEditor extends ConsumerStatefulWidget {
  /// Text editor allowing to edit the rich text content of a [RichTextNote].
  const RichTextEditor({
    super.key,
    required this.fleatherController,
    required this.note,
    required this.readOnly,
    required this.autofocus,
    required this.onChanged,
    required this.session,
  });

  /// The note to display.
  final RichTextNote note;

  /// The controller of the Fleather text field.
  final FleatherController fleatherController;

  /// Whether the text fields are read only.
  final bool readOnly;

  /// Whether the text field should request focus.
  final bool autofocus;

  /// Called when the note has changed.
  final ValueChanged<Note> onChanged;

  /// Shared editor session controller for undo/redo, find-in-note, and live stats.
  final EditorSessionController session;

  @override
  ConsumerState<RichTextEditor> createState() => _RichTextEditorState();
}

class _RichTextEditorState extends ConsumerState<RichTextEditor> {
  late StreamSubscription<ParchmentChange> changes;
  Timer? saveDebounce;

  /// Timer to update the undo and redo actions once fleather has updated its history.
  Timer? undoRedoTimer;

  String _findQuery = '';
  List<(int start, int end)> _matches = [];
  int _activeMatchIndex = -1;

  @override
  void initState() {
    super.initState();

    changes = widget.fleatherController.document.changes.listen((_) => onChanged());
    _syncSessionDelegates();
  }

  @override
  void didUpdateWidget(covariant RichTextEditor oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.fleatherController != widget.fleatherController) {
      unawaited(changes.cancel());
      changes = widget.fleatherController.document.changes.listen((_) => onChanged());
    }

    _syncSessionDelegates();
  }

  void _syncSessionDelegates() {
    widget.session.registerUndo(
      canUndoValue: !widget.readOnly && widget.fleatherController.canUndo,
      canRedoValue: !widget.readOnly && widget.fleatherController.canRedo,
      onUndo: () {
        if (widget.fleatherController.canUndo) {
          widget.fleatherController.undo();
          updateUndoRedo();
        }
      },
      onRedo: () {
        if (widget.fleatherController.canRedo) {
          widget.fleatherController.redo();
          updateUndoRedo();
        }
      },
    );
    widget.session.registerFindDelegate(
      supportsReplaceValue: false,
      onQueryChanged: _updateFindQuery,
      onNext: _findNext,
      onPrevious: _findPrevious,
    );
  }

  void _updateFindQuery(String query) {
    _findQuery = query;
    _recomputeMatches(selectCurrent: true);
  }

  void _recomputeMatches({required bool selectCurrent}) {
    final lowerQuery = _findQuery.toLowerCase();
    if (lowerQuery.isEmpty) {
      _matches = [];
      _activeMatchIndex = -1;
      widget.session.updateFindMatches(count: 0, activeIndex: -1);

      return;
    }

    final plainText = widget.fleatherController.document.toPlainText().toLowerCase();
    final found = <(int, int)>[];
    var start = 0;
    while (true) {
      final idx = plainText.indexOf(lowerQuery, start);
      if (idx == -1) {
        break;
      }
      found.add((idx, idx + lowerQuery.length));
      start = idx + lowerQuery.length;
    }

    _matches = found;
    if (_matches.isEmpty) {
      _activeMatchIndex = -1;
    } else if (selectCurrent || _activeMatchIndex < 0 || _activeMatchIndex >= _matches.length) {
      _activeMatchIndex = 0;
    }

    widget.session.updateFindMatches(count: _matches.length, activeIndex: _activeMatchIndex);
    if (selectCurrent && _activeMatchIndex >= 0) {
      _selectMatch(_activeMatchIndex);
    }
  }

  void _selectMatch(int index) {
    if (index < 0 || index >= _matches.length) {
      return;
    }
    final (start, end) = _matches[index];
    widget.fleatherController.updateSelection(TextSelection(baseOffset: start, extentOffset: end));
  }

  void _findNext() {
    if (_matches.isEmpty) {
      return;
    }
    _activeMatchIndex = (_activeMatchIndex + 1) % _matches.length;
    widget.session.updateFindMatches(count: _matches.length, activeIndex: _activeMatchIndex);
    _selectMatch(_activeMatchIndex);
  }

  void _findPrevious() {
    if (_matches.isEmpty) {
      return;
    }
    _activeMatchIndex = (_activeMatchIndex - 1 + _matches.length) % _matches.length;
    widget.session.updateFindMatches(count: _matches.length, activeIndex: _activeMatchIndex);
    _selectMatch(_activeMatchIndex);
  }

  void onLaunchUrl(String? url) => unawaited(SystemUtils().openLink(url));

  /// Updates whether the undo and redo actions are available.
  void updateUndoRedo() {
    fleatherControllerCanUndoNotifier.value = widget.fleatherController.canUndo;
    fleatherControllerCanRedoNotifier.value = widget.fleatherController.canRedo;
    widget.session.updateUndoAvailability(
      canUndoValue: !widget.readOnly && widget.fleatherController.canUndo,
      canRedoValue: !widget.readOnly && widget.fleatherController.canRedo,
    );
  }

  void onChanged() {
    updateUndoRedo();

    // Fleather adds the changes to its history after a delay (its `throttleDuration` of 500 milliseconds),
    // so the undo and redo actions must be updated again after that delay
    undoRedoTimer?.cancel();
    undoRedoTimer = Timer(const Duration(milliseconds: 600), updateUndoRedo);

    final content = jsonEncode(widget.fleatherController.document.toJson());
    final note = widget.note..content = content;

    widget.onChanged(note);
    widget.session.bumpStats();
    if (_findQuery.isNotEmpty) {
      _recomputeMatches(selectCurrent: false);
    }
  }

  @override
  void dispose() {
    changes.cancel();
    undoRedoTimer?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final useParagraphsSpacing = PreferenceKey.useParagraphsSpacing.preferenceOrDefault;
    final editorFont = Font.editorFromPreference();

    final linkColor = Theme.brightnessOf(context) == Brightness.light ? Colors.blue[800] : Colors.blue[200];

    return Padding(
      padding: Paddings.pageHorizontal,
      child: DefaultTextStyle.merge(
        style: TextStyle(fontFamily: editorFont.familyName),
        child: Builder(
          builder: (context) {
            final fleatherThemeFallback = FleatherThemeData.fallback(context);
            final fleatherTheme = fleatherThemeFallback.copyWith(
              paragraph: !useParagraphsSpacing
                  ? TextBlockTheme(style: fleatherThemeFallback.paragraph.style, spacing: const VerticalSpacing.zero())
                  : null,
              link: fleatherThemeFallback.link.copyWith(color: linkColor, decorationColor: linkColor),
            );

            return FleatherTheme(
              data: fleatherTheme,
              child: FleatherField(
                controller: widget.fleatherController,
                focusNode: editorFocusNode,
                autofocus: widget.autofocus,
                readOnly: widget.readOnly,
                expands: true,
                onLaunchUrl: onLaunchUrl,
                decoration: InputDecoration.collapsed(hintText: context.l.hint_content),
                spellCheckConfiguration: SpellCheckConfiguration(spellCheckService: DefaultSpellCheckService()),
                padding: Paddings.bottomSystemUi,
              ),
            );
          },
        ),
      ),
    );
  }
}
