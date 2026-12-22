import 'package:flutter/foundation.dart';

/// Coordinates undo/redo, in-note find/replace, and live statistics between [EditorPage],
/// [EditorAppBar], and the active content editor.
class EditorSessionController {
  /// Whether an undo step is currently available in the active editor.
  final ValueNotifier<bool> canUndo = ValueNotifier<bool>(false);

  /// Whether a redo step is currently available in the active editor.
  final ValueNotifier<bool> canRedo = ValueNotifier<bool>(false);

  /// Whether the in-note find bar is currently visible.
  final ValueNotifier<bool> findBarVisible = ValueNotifier<bool>(false);

  /// Active in-note search query.
  final ValueNotifier<String> findQuery = ValueNotifier<String>('');

  /// Total number of matches for [findQuery].
  final ValueNotifier<int> matchCount = ValueNotifier<int>(0);

  /// Zero-based index of the active match, or `-1` when there is no match.
  final ValueNotifier<int> currentMatchIndex = ValueNotifier<int>(-1);

  /// Whether the active editor currently supports text replacement.
  final ValueNotifier<bool> supportsReplace = ValueNotifier<bool>(false);

  /// Monotonically incremented whenever the note's text or checklist items change.
  final ValueNotifier<int> statsTick = ValueNotifier<int>(0);

  VoidCallback? _onUndo;
  VoidCallback? _onRedo;
  void Function(String query)? _onFindQueryChanged;
  VoidCallback? _onFindNext;
  VoidCallback? _onFindPrevious;
  int Function(String replacement)? _onReplaceCurrent;
  int Function(String replacement)? _onReplaceAll;

  /// Registers the undo/redo callbacks and availability for the active editor.
  void registerUndo({
    required bool canUndoValue,
    required bool canRedoValue,
    VoidCallback? onUndo,
    VoidCallback? onRedo,
  }) {
    _onUndo = onUndo;
    _onRedo = onRedo;
    canUndo.value = canUndoValue;
    canRedo.value = canRedoValue;
  }

  /// Updates only the undo/redo availability flags.
  void updateUndoAvailability({required bool canUndoValue, required bool canRedoValue}) {
    canUndo.value = canUndoValue;
    canRedo.value = canRedoValue;
  }

  /// Invokes the active editor's undo action if available.
  void undo() {
    if (canUndo.value) {
      _onUndo?.call();
    }
  }

  /// Invokes the active editor's redo action if available.
  void redo() {
    if (canRedo.value) {
      _onRedo?.call();
    }
  }

  /// Registers the in-note find/replace delegate for the active editor.
  void registerFindDelegate({
    required bool supportsReplaceValue,
    required void Function(String query) onQueryChanged,
    required VoidCallback onNext,
    required VoidCallback onPrevious,
    int Function(String replacement)? onReplaceCurrent,
    int Function(String replacement)? onReplaceAll,
  }) {
    supportsReplace.value = supportsReplaceValue;
    _onFindQueryChanged = onQueryChanged;
    _onFindNext = onNext;
    _onFindPrevious = onPrevious;
    _onReplaceCurrent = onReplaceCurrent;
    _onReplaceAll = onReplaceAll;

    if (findBarVisible.value && findQuery.value.isNotEmpty) {
      _onFindQueryChanged?.call(findQuery.value);
    }
  }

  /// Updates the current match summary shown in the find bar.
  void updateFindMatches({required int count, required int activeIndex}) {
    matchCount.value = count;
    currentMatchIndex.value = activeIndex;
  }

  /// Opens or closes the in-note find bar.
  void toggleFindBar() {
    if (findBarVisible.value) {
      closeFindBar();
    } else {
      findBarVisible.value = true;
      if (findQuery.value.isNotEmpty) {
        _onFindQueryChanged?.call(findQuery.value);
      }
    }
  }

  /// Closes the in-note find bar and clears active match highlights.
  void closeFindBar() {
    findBarVisible.value = false;
    findQuery.value = '';
    matchCount.value = 0;
    currentMatchIndex.value = -1;
    _onFindQueryChanged?.call('');
  }

  /// Updates the active in-note search query and refreshes matches.
  void setFindQuery(String query) {
    findQuery.value = query;
    _onFindQueryChanged?.call(query);
  }

  /// Jumps to the next match in the active editor.
  void findNext() => _onFindNext?.call();

  /// Jumps to the previous match in the active editor.
  void findPrevious() => _onFindPrevious?.call();

  /// Replaces the currently selected match with [replacement], returning how many matches were replaced.
  int replaceCurrent(String replacement) => _onReplaceCurrent?.call(replacement) ?? 0;

  /// Replaces all matches with [replacement], returning how many matches were replaced.
  int replaceAll(String replacement) => _onReplaceAll?.call(replacement) ?? 0;

  /// Triggers a lightweight refresh of the live word-count and reading-time bar.
  void bumpStats() {
    statsTick.value = statsTick.value + 1;
  }

  /// Releases all owned notifiers.
  void dispose() {
    canUndo.dispose();
    canRedo.dispose();
    findBarVisible.dispose();
    findQuery.dispose();
    matchCount.dispose();
    currentMatchIndex.dispose();
    supportsReplace.dispose();
    statsTick.dispose();
  }
}
