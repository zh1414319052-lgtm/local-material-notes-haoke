import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';

import '../../../../common/constants/paddings.dart';
import '../../../../common/extensions/build_context_extension.dart';
import '../../../../models/note/note.dart';
import '../../editor_session_controller.dart';

class _ChecklistItemEntry {
  _ChecklistItemEntry({required this.id, required this.checked, required String text})
    : controller = TextEditingController(text: text),
      focusNode = FocusNode();

  final int id;
  bool checked;
  final TextEditingController controller;
  final FocusNode focusNode;

  void dispose() {
    controller.dispose();
    focusNode.dispose();
  }
}

typedef _ChecklistSnapshot = List<({bool checked, String text})>;

/// Interactive checklist editor supporting direct checkbox toggling & reordering in reading mode,
/// moving/clearing completed items, undo/redo, and in-note find highlighting.
class ChecklistEditor extends ConsumerStatefulWidget {
  /// Editor allowing to edit or interact with the checklist content of a [ChecklistNote].
  const ChecklistEditor({
    super.key,
    required this.note,
    required this.isNewNote,
    required this.readOnly,
    required this.onChanged,
    required this.session,
  });

  /// The note to display.
  final ChecklistNote note;

  /// Whether the note was just created.
  final bool isNewNote;

  /// Whether text editing is disabled (checkboxes and reordering stay interactive unless the note is deleted).
  final bool readOnly;

  /// Called when the note has changed.
  final ValueChanged<Note> onChanged;

  /// Shared editor session controller for undo/redo, find-in-note, and live stats.
  final EditorSessionController session;

  @override
  ConsumerState<ChecklistEditor> createState() => _ChecklistEditorState();
}

class _ChecklistEditorState extends ConsumerState<ChecklistEditor> {
  static const int _maxHistory = 50;

  final ScrollController _scrollController = ScrollController();
  final List<_ChecklistItemEntry> _items = [];
  final List<_ChecklistSnapshot> _undoStack = [];
  final List<_ChecklistSnapshot> _redoStack = [];

  int _nextId = 0;
  String _findQuery = '';
  List<int> _matchedIndices = [];
  int _activeMatchCursor = -1;

  bool get _canInteract => !widget.note.deleted;
  bool get _canEditText => !widget.readOnly && !widget.note.deleted;

  @override
  void initState() {
    super.initState();

    _loadFromNote();
    _syncSessionDelegates();

    if (widget.isNewNote && _items.isNotEmpty && _canEditText) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _items.isNotEmpty) {
          _items.first.focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant ChecklistEditor oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.note.id != widget.note.id) {
      _disposeItems();
      _undoStack.clear();
      _redoStack.clear();
      _loadFromNote();
    }

    _syncSessionDelegates();
  }

  @override
  void dispose() {
    _disposeItems();
    _scrollController.dispose();

    super.dispose();
  }

  void _disposeItems() {
    for (final item in _items) {
      item.dispose();
    }
    _items.clear();
  }

  void _loadFromNote() {
    final count = widget.note.checkboxes.length < widget.note.texts.length
        ? widget.note.checkboxes.length
        : widget.note.texts.length;

    if (count == 0) {
      _items.add(_ChecklistItemEntry(id: _nextId++, checked: false, text: ''));
    } else {
      for (var i = 0; i < count; i++) {
        _items.add(_ChecklistItemEntry(id: _nextId++, checked: widget.note.checkboxes[i], text: widget.note.texts[i]));
      }
    }
  }

  _ChecklistSnapshot _captureSnapshot() {
    return [for (final item in _items) (checked: item.checked, text: item.controller.text)];
  }

  void _pushUndoSnapshot() {
    _undoStack.add(_captureSnapshot());
    if (_undoStack.length > _maxHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _restoreSnapshot(_ChecklistSnapshot snapshot) {
    _disposeItems();
    if (snapshot.isEmpty) {
      _items.add(_ChecklistItemEntry(id: _nextId++, checked: false, text: ''));
    } else {
      for (final entry in snapshot) {
        _items.add(_ChecklistItemEntry(id: _nextId++, checked: entry.checked, text: entry.text));
      }
    }
    _commitToNote(recordUndo: false);
  }

  void _undo() {
    if (_undoStack.isEmpty) {
      return;
    }
    _redoStack.add(_captureSnapshot());
    final previous = _undoStack.removeLast();
    setState(() {
      _restoreSnapshot(previous);
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) {
      return;
    }
    _undoStack.add(_captureSnapshot());
    final next = _redoStack.removeLast();
    setState(() {
      _restoreSnapshot(next);
    });
  }

  void _syncSessionDelegates() {
    widget.session.registerUndo(
      canUndoValue: _canInteract && _undoStack.isNotEmpty,
      canRedoValue: _canInteract && _redoStack.isNotEmpty,
      onUndo: _undo,
      onRedo: _redo,
    );
    widget.session.registerFindDelegate(
      supportsReplaceValue: false,
      onQueryChanged: _updateFindQuery,
      onNext: _findNext,
      onPrevious: _findPrevious,
    );
  }

  void _commitToNote({bool recordUndo = false}) {
    if (recordUndo) {
      _pushUndoSnapshot();
    }

    widget.note
      ..checkboxes = [for (final item in _items) item.checked]
      ..texts = [for (final item in _items) item.controller.text];

    widget.onChanged(widget.note);
    widget.session.bumpStats();
    widget.session.updateUndoAvailability(
      canUndoValue: _canInteract && _undoStack.isNotEmpty,
      canRedoValue: _canInteract && _redoStack.isNotEmpty,
    );

    if (_findQuery.isNotEmpty) {
      _recomputeMatches(jumpToActive: false);
    }
  }

  void _toggleItem(int index, bool checked) {
    if (!_canInteract) {
      return;
    }

    _pushUndoSnapshot();
    setState(() {
      _items[index].checked = checked;
    });
    _commitToNote();
  }

  void _onItemTextChanged(int index, String value) {
    if (!_canEditText) {
      return;
    }

    // Record undo snapshot on structural/word boundary edits when redo stack is empty or text changed significantly
    if (_undoStack.isEmpty || _undoStack.last.length != _items.length || _undoStack.last[index].text != value) {
      // Avoid pushing a snapshot on every single character by grouping within the same item if already captured
      final last = _undoStack.isNotEmpty ? _undoStack.last : null;
      if (last == null || last.length != _items.length || (last[index].text.length - value.length).abs() >= 6) {
        _pushUndoSnapshot();
      }
    }

    _commitToNote();
  }

  void _insertItem({int? afterIndex}) {
    if (!_canEditText) {
      return;
    }

    _pushUndoSnapshot();
    final insertIndex = afterIndex == null ? _items.length : (afterIndex + 1).clamp(0, _items.length);
    final newItem = _ChecklistItemEntry(id: _nextId++, checked: false, text: '');
    setState(() {
      _items.insert(insertIndex, newItem);
    });
    _commitToNote();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        newItem.focusNode.requestFocus();
      }
    });
  }

  void _removeItem(int index) {
    if (!_canEditText) {
      return;
    }

    _pushUndoSnapshot();
    setState(() {
      if (_items.length == 1) {
        _items[0].checked = false;
        _items[0].controller.clear();
      } else {
        final removed = _items.removeAt(index);
        removed.dispose();
      }
    });
    _commitToNote();
  }

  void _reorderItems(int oldIndex, int newIndex) {
    if (!_canInteract) {
      return;
    }

    _pushUndoSnapshot();
    setState(() {
      final moved = _items.removeAt(oldIndex);
      _items.insert(newIndex, moved);
    });
    _commitToNote();
  }

  void _moveCheckedToBottom() {
    if (!_canInteract) {
      return;
    }

    _pushUndoSnapshot();
    setState(() {
      final unchecked = _items.where((item) => !item.checked).toList();
      final checked = _items.where((item) => item.checked).toList();
      _items
        ..clear()
        ..addAll(unchecked)
        ..addAll(checked);
    });
    _commitToNote();
  }

  void _clearChecked() {
    if (!_canInteract) {
      return;
    }

    _pushUndoSnapshot();
    setState(() {
      final toRemove = _items.where((item) => item.checked).toList();
      _items.removeWhere((item) => item.checked);
      for (final item in toRemove) {
        item.dispose();
      }
      if (_items.isEmpty) {
        _items.add(_ChecklistItemEntry(id: _nextId++, checked: false, text: ''));
      }
    });
    _commitToNote();
  }

  void _updateFindQuery(String query) {
    _findQuery = query.trim().toLowerCase();
    _recomputeMatches(jumpToActive: true);
  }

  void _recomputeMatches({required bool jumpToActive}) {
    if (_findQuery.isEmpty) {
      setState(() {
        _matchedIndices = [];
        _activeMatchCursor = -1;
      });
      widget.session.updateFindMatches(count: 0, activeIndex: -1);

      return;
    }

    final matches = <int>[];
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].controller.text.toLowerCase().contains(_findQuery)) {
        matches.add(i);
      }
    }

    var nextCursor = _activeMatchCursor;
    if (matches.isEmpty) {
      nextCursor = -1;
    } else if (jumpToActive || nextCursor < 0 || nextCursor >= matches.length) {
      nextCursor = 0;
    }

    setState(() {
      _matchedIndices = matches;
      _activeMatchCursor = nextCursor;
    });
    widget.session.updateFindMatches(count: matches.length, activeIndex: nextCursor);

    if (jumpToActive && nextCursor >= 0) {
      _scrollToItemIndex(matches[nextCursor]);
    }
  }

  void _findNext() {
    if (_matchedIndices.isEmpty) {
      return;
    }
    setState(() {
      _activeMatchCursor = (_activeMatchCursor + 1) % _matchedIndices.length;
    });
    widget.session.updateFindMatches(count: _matchedIndices.length, activeIndex: _activeMatchCursor);
    _scrollToItemIndex(_matchedIndices[_activeMatchCursor]);
  }

  void _findPrevious() {
    if (_matchedIndices.isEmpty) {
      return;
    }
    setState(() {
      _activeMatchCursor = (_activeMatchCursor - 1 + _matchedIndices.length) % _matchedIndices.length;
    });
    widget.session.updateFindMatches(count: _matchedIndices.length, activeIndex: _activeMatchCursor);
    _scrollToItemIndex(_matchedIndices[_activeMatchCursor]);
  }

  void _scrollToItemIndex(int index) {
    if (!_scrollController.hasClients) {
      return;
    }
    final targetOffset = (index * 52.0).clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(targetOffset, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final checkedCount = _items.where((item) => item.checked).length;
    final activeItemIndex = _activeMatchCursor >= 0 && _activeMatchCursor < _matchedIndices.length
        ? _matchedIndices[_activeMatchCursor]
        : -1;

    return Column(
      children: [
        if (_canInteract && checkedCount > 0)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 6),
            child: Row(
              children: [
                Text(
                  context.l.checklist_progress(checkedCount, _items.length),
                  style: theme.textTheme.labelMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _moveCheckedToBottom,
                  icon: const Icon(Icons.vertical_align_bottom, size: 16),
                  label: Text(context.l.checklist_move_checked_bottom),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
                TextButton.icon(
                  onPressed: _clearChecked,
                  icon: const Icon(Icons.cleaning_services_outlined, size: 16),
                  label: Text(context.l.checklist_clear_checked),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
              ],
            ),
          ),
        Expanded(
          child: ReorderableListView.builder(
            scrollController: _scrollController,
            padding: EdgeInsets.only(bottom: Paddings.bottomSystemUi.bottom),
            buildDefaultDragHandles: false,
            itemCount: _items.length,
            onReorderItem: _reorderItems,
            footer: _canEditText
                ? ListTile(
                    leading: const Icon(Icons.add),
                    title: Text(context.l.checklist_add_item),
                    onTap: () => _insertItem(),
                    visualDensity: VisualDensity.compact,
                    contentPadding: const EdgeInsetsDirectional.only(start: 20, end: 16),
                  )
                : null,
            itemBuilder: (context, index) {
              final item = _items[index];
              final isMatched = _matchedIndices.contains(index);
              final isActiveMatch = index == activeItemIndex;
              final tileColor = isActiveMatch
                  ? colorScheme.primaryContainer.withValues(alpha: 0.7)
                  : isMatched
                  ? colorScheme.primaryContainer.withValues(alpha: 0.3)
                  : null;

              final textStyle = theme.textTheme.bodyLarge?.copyWith(
                decoration: item.checked ? TextDecoration.lineThrough : null,
                color: item.checked ? colorScheme.onSurfaceVariant : null,
              );

              return Material(
                key: ValueKey('checklist_item_${item.id}'),
                color: tileColor ?? Colors.transparent,
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (_canInteract)
                        ReorderableDragStartListener(
                          index: index,
                          child: Tooltip(
                            message: context.l.tooltip_checklist_drag,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(Icons.drag_indicator, size: 20, color: colorScheme.onSurfaceVariant),
                            ),
                          ),
                        )
                      else
                        const Gap(12),
                      Checkbox(
                        value: item.checked,
                        onChanged: _canInteract ? (value) => _toggleItem(index, value ?? false) : null,
                      ),
                      Expanded(
                        child: _canEditText
                            ? TextField(
                                controller: item.controller,
                                focusNode: item.focusNode,
                                style: textStyle,
                                textCapitalization: TextCapitalization.sentences,
                                textInputAction: TextInputAction.next,
                                maxLines: null,
                                decoration: InputDecoration.collapsed(hintText: context.l.checklist_hint_item),
                                onChanged: (value) => _onItemTextChanged(index, value),
                                onSubmitted: (_) => _insertItem(afterIndex: index),
                              )
                            : InkWell(
                                onTap: _canInteract ? () => _toggleItem(index, !item.checked) : null,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                  child: Text(item.controller.text, style: textStyle),
                                ),
                              ),
                      ),
                      if (_canEditText)
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: context.l.tooltip_checklist_remove,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _removeItem(index),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
