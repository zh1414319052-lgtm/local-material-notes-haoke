import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../common/constants/constants.dart';
import '../../../../common/constants/paddings.dart';
import '../../../../common/extensions/build_context_extension.dart';
import '../../../../models/note/note.dart';
import '../../editor_session_controller.dart';

/// Plain text editor with built-in undo/redo and in-note find/replace support.
class PlainTextEditor extends ConsumerStatefulWidget {
  /// Text editor allowing to edit the plain text content of a [PlainTextNote].
  const PlainTextEditor({
    super.key,
    required this.note,
    required this.readOnly,
    required this.autofocus,
    required this.onChanged,
    required this.session,
  });

  /// The note to display.
  final PlainTextNote note;

  /// Whether the text fields are read only.
  final bool readOnly;

  /// Whether the text field should request focus.
  final bool autofocus;

  /// Called when the note has changed.
  final ValueChanged<Note> onChanged;

  /// Shared editor session controller for undo/redo, find/replace, and live stats.
  final EditorSessionController session;

  @override
  ConsumerState<PlainTextEditor> createState() => _PlainTextEditorState();
}

class _PlainTextEditorState extends ConsumerState<PlainTextEditor> {
  late final TextEditingController contentTextController;
  late final UndoHistoryController _undoController;

  String _findQuery = '';
  List<(int start, int end)> _matches = [];
  int _activeMatchIndex = -1;

  @override
  void initState() {
    super.initState();

    contentTextController = TextEditingController(text: widget.note.content);
    _undoController = UndoHistoryController();
    _undoController.addListener(_onUndoChanged);

    _syncSessionDelegates();
  }

  @override
  void didUpdateWidget(covariant PlainTextEditor oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.note.id != widget.note.id) {
      contentTextController.text = widget.note.content;
    }

    _syncSessionDelegates();
  }

  @override
  void dispose() {
    _undoController.removeListener(_onUndoChanged);
    _undoController.dispose();
    contentTextController.dispose();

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
    final note = widget.note..content = contentTextController.text;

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

    final lowerText = contentTextController.text.toLowerCase();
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
    if (selectCurrent && _activeMatchIndex >= 0) {
      _selectMatch(_activeMatchIndex);
    }
  }

  void _selectMatch(int index) {
    if (index < 0 || index >= _matches.length) {
      return;
    }
    final (start, end) = _matches[index];
    contentTextController.selection = TextSelection(baseOffset: start, extentOffset: end);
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
    final text = contentTextController.text;
    final updated = '${text.substring(0, start)}$replacement${text.substring(end)}';
    contentTextController.value = TextEditingValue(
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
    final text = contentTextController.text;
    final buffer = StringBuffer();
    var cursor = 0;
    for (final (start, end) in _matches) {
      buffer.write(text.substring(cursor, start));
      buffer.write(replacement);
      cursor = end;
    }
    buffer.write(text.substring(cursor));

    contentTextController.value = TextEditingValue(
      text: buffer.toString(),
      selection: TextSelection.collapsed(offset: buffer.length),
    );
    onChanged();
    _recomputeMatches(selectCurrent: false);

    return count;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Paddings.pageHorizontal,
      child: TextField(
        controller: contentTextController,
        undoController: _undoController,
        focusNode: editorFocusNode,
        readOnly: widget.readOnly,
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
