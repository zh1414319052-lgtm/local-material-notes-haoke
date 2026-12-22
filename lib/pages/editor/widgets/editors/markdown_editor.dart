import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:markdown/markdown.dart';

import '../../../../common/constants/constants.dart';
import '../../../../common/constants/paddings.dart';
import '../../../../common/extensions/build_context_extension.dart';
import '../../../../common/system_utils.dart';
import '../../../../models/note/note.dart';
import '../../editor_session_controller.dart';

/// Markdown editor with undo/redo, find/replace, and an external controller for the Markdown toolbar.
class MarkdownEditor extends ConsumerStatefulWidget {
  /// Editor allowing to edit or read the markdown text content of a [MarkdownNote].
  const MarkdownEditor({
    super.key,
    required this.note,
    required this.controller,
    required this.readOnly,
    required this.autofocus,
    required this.onChanged,
    required this.session,
  });

  /// The note to display.
  final MarkdownNote note;

  /// Text controller shared with the Markdown formatting toolbar.
  final TextEditingController controller;

  /// Whether the text fields are read only.
  final bool readOnly;

  /// Whether the text field should request focus.
  final bool autofocus;

  /// Called when the note has changed.
  final ValueChanged<Note> onChanged;

  /// Shared editor session controller for undo/redo, find/replace, and live stats.
  final EditorSessionController session;

  @override
  ConsumerState<MarkdownEditor> createState() => _MarkdownEditorState();
}

class _MarkdownEditorState extends ConsumerState<MarkdownEditor> {
  late final UndoHistoryController _undoController;

  String _findQuery = '';
  List<(int start, int end)> _matches = [];
  int _activeMatchIndex = -1;

  @override
  void initState() {
    super.initState();

    _undoController = UndoHistoryController();
    _undoController.addListener(_onUndoChanged);
    _syncSessionDelegates();
  }

  @override
  void didUpdateWidget(covariant MarkdownEditor oldWidget) {
    super.didUpdateWidget(oldWidget);

    _syncSessionDelegates();
  }

  @override
  void dispose() {
    _undoController.removeListener(_onUndoChanged);
    _undoController.dispose();

    super.dispose();
  }

  void _onUndoChanged() {
    widget.session.updateUndoAvailability(
      canUndoValue: !widget.readOnly && _undoController.value.canUndo,
      canRedoValue: !widget.readOnly && _undoController.value.canRedo,
    );
  }

  void _syncSessionDelegates() {
    widget.session.registerUndo(
      canUndoValue: !widget.readOnly && _undoController.value.canUndo,
      canRedoValue: !widget.readOnly && _undoController.value.canRedo,
      onUndo: () {
        _undoController.undo();
        onChanged();
      },
      onRedo: () {
        _undoController.redo();
        onChanged();
      },
    );
    widget.session.registerFindDelegate(
      supportsReplaceValue: !widget.readOnly,
      onQueryChanged: _updateFindQuery,
      onNext: _findNext,
      onPrevious: _findPrevious,
      onReplaceCurrent: _replaceCurrent,
      onReplaceAll: _replaceAll,
    );
  }

  void onChanged() {
    final note = widget.note..content = widget.controller.text;

    widget.onChanged(note);
    widget.session.bumpStats();

    if (_findQuery.isNotEmpty) {
      _recomputeMatches(selectCurrent: false);
    }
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

    final lowerText = widget.controller.text.toLowerCase();
    final found = <(int, int)>[];
    var start = 0;
    while (true) {
      final idx = lowerText.indexOf(lowerQuery, start);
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
    if (selectCurrent && _activeMatchIndex >= 0 && !widget.readOnly) {
      _selectMatch(_activeMatchIndex);
    }
  }

  void _selectMatch(int index) {
    if (index < 0 || index >= _matches.length || widget.readOnly) {
      return;
    }
    final (start, end) = _matches[index];
    widget.controller.selection = TextSelection(baseOffset: start, extentOffset: end);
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

  int _replaceCurrent(String replacement) {
    if (widget.readOnly || _matches.isEmpty || _activeMatchIndex < 0) {
      return 0;
    }

    final (start, end) = _matches[_activeMatchIndex];
    final text = widget.controller.text;
    final updated = '${text.substring(0, start)}$replacement${text.substring(end)}';
    widget.controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + replacement.length),
    );
    onChanged();
    _recomputeMatches(selectCurrent: true);

    return 1;
  }

  int _replaceAll(String replacement) {
    if (widget.readOnly || _matches.isEmpty) {
      return 0;
    }

    final count = _matches.length;
    final text = widget.controller.text;
    final buffer = StringBuffer();
    var cursor = 0;
    for (final (start, end) in _matches) {
      buffer.write(text.substring(cursor, start));
      buffer.write(replacement);
      cursor = end;
    }
    buffer.write(text.substring(cursor));

    widget.controller.value = TextEditingValue(
      text: buffer.toString(),
      selection: TextSelection.collapsed(offset: buffer.length),
    );
    onChanged();
    _recomputeMatches(selectCurrent: false);

    return count;
  }

  void onOpenLink(String text, String? href, String title) => unawaited(SystemUtils().openLink(href));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: Paddings.pageHorizontal,
      child: widget.readOnly && !widget.note.isContentEmpty
          ? Markdown(
              data: widget.note.content,
              padding: EdgeInsets.zero,
              selectable: true,
              extensionSet: ExtensionSet(ExtensionSet.gitHubFlavored.blockSyntaxes, <InlineSyntax>[
                EmojiSyntax(),
                ...ExtensionSet.gitHubFlavored.inlineSyntaxes,
              ]),
              styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                blockquoteDecoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(2.0),
                ),
                codeblockDecoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
              onTapLink: onOpenLink,
            )
          : TextField(
              controller: widget.controller,
              undoController: _undoController,
              focusNode: editorFocusNode,
              readOnly: widget.readOnly && widget.note.isContentEmpty,
              autofocus: widget.autofocus,
              maxLines: null,
              expands: true,
              decoration: InputDecoration.collapsed(hintText: context.l.hint_content),
              spellCheckConfiguration: SpellCheckConfiguration(spellCheckService: DefaultSpellCheckService()),
              onChanged: (_) => onChanged(),
            ),
    );
  }
}
