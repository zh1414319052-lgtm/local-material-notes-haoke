import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:substring_highlight/substring_highlight.dart';

import '../../../models/note/note.dart';
import '../../../models/note/note_status.dart';
import '../../../navigation/navigation_routes.dart';
import '../../../providers/notifiers/notifiers.dart';
import '../../../providers/preferences/preferences_provider.dart';
import '../../../services/notes/notes_search.dart';
import '../../actions/notes/pop.dart';
import '../../actions/notes/select.dart';
import '../../enums/swipe_direction.dart';
import '../../extensions/build_context_extension.dart';
import '../../extensions/date_time_extensions.dart';
import '../../preferences/enums/layout.dart';
import '../../preferences/enums/sort_method.dart';
import '../../preferences/enums/swipe_actions/archived_swipe_action.dart';
import '../../preferences/enums/swipe_actions/available_swipe_action.dart';
import '../../preferences/enums/swipe_actions/deleted_swipe_action.dart';
import '../../preferences/preference_key.dart';
import '../../types.dart';
import '../../ui/kyoto_palette.dart';
import 'dismissible/archived_dismissible.dart';
import 'dismissible/available_dismissible.dart';
import 'dismissible/deleted_dismissible.dart';
import 'note_tile_labels_list.dart';

/// Returns a preview snippet of [preview] shifted near the first match of [terms] when it occurs far into the text.
String buildSearchPreviewSnippet(String preview, List<String> terms) {
  if (preview.isEmpty || terms.isEmpty) {
    return preview;
  }

  final lowerPreview = preview.toLowerCase();
  var earliestIndex = -1;
  for (final term in terms) {
    if (term.isEmpty) {
      continue;
    }
    final index = lowerPreview.indexOf(term);
    if (index != -1 && (earliestIndex == -1 || index < earliestIndex)) {
      earliestIndex = index;
    }
  }

  const jumpThreshold = 80;
  const leadingContext = 30;
  if (earliestIndex <= jumpThreshold) {
    return preview;
  }

  var start = earliestIndex - leadingContext;
  if (start < 0) {
    start = 0;
  }

  if (start > 0 && start < preview.length) {
    final codeUnit = preview.codeUnitAt(start);
    if (codeUnit >= 0xDC00 && codeUnit <= 0xDFFF) {
      start--;
    }
  }

  final newlineIndex = preview.lastIndexOf('\n', earliestIndex);
  if (newlineIndex >= start && newlineIndex < earliestIndex) {
    start = newlineIndex + 1;
  }

  final sliced = preview.substring(start).trimLeft();

  return start > 0 ? '…$sliced' : sliced;
}

/// Editorial note tile styled for Kyoto Monograph (Style H) across ruled lists, pinned callouts, and grids.
class NoteTile extends ConsumerStatefulWidget {
  /// Note tile shown in the notes list, pinned callout, grid, or search view.
  const NoteTile({super.key, required this.note, this.search, this.inPinnedSection = false});

  /// Note to display.
  final Note note;

  /// Search text if this tile is shown in the search view.
  final String? search;

  /// Whether this tile is displayed inside the warm-sand pinned callout block.
  final bool inPinnedSection;

  @override
  ConsumerState<NoteTile> createState() => _NoteTileState();
}

class _NoteTileState extends ConsumerState<NoteTile> {
  DismissDirection _getAvailableDismissDirection(
    AvailableSwipeAction rightSwipeAction,
    AvailableSwipeAction leftSwipeAction,
  ) {
    if (rightSwipeAction.isEnabled && leftSwipeAction.isEnabled) {
      return DismissDirection.horizontal;
    } else if (rightSwipeAction.isEnabled && leftSwipeAction.isDisabled) {
      return DismissDirection.startToEnd;
    } else if (leftSwipeAction.isEnabled && rightSwipeAction.isDisabled) {
      return DismissDirection.endToStart;
    }

    return DismissDirection.none;
  }

  DismissDirection _getArchivedDismissDirection(
    ArchivedSwipeAction rightSwipeAction,
    ArchivedSwipeAction leftSwipeAction,
  ) {
    if (rightSwipeAction.isEnabled && leftSwipeAction.isEnabled) {
      return DismissDirection.horizontal;
    } else if (rightSwipeAction.isEnabled && leftSwipeAction.isDisabled) {
      return DismissDirection.startToEnd;
    } else if (leftSwipeAction.isEnabled && rightSwipeAction.isDisabled) {
      return DismissDirection.endToStart;
    }

    return DismissDirection.none;
  }

  DismissDirection _getDeletedDismissDirection(
    DeletedSwipeAction rightSwipeAction,
    DeletedSwipeAction leftSwipeAction,
  ) {
    if (rightSwipeAction.isEnabled && leftSwipeAction.isEnabled) {
      return DismissDirection.horizontal;
    } else if (rightSwipeAction.isEnabled && leftSwipeAction.isDisabled) {
      return DismissDirection.startToEnd;
    } else if (leftSwipeAction.isEnabled && rightSwipeAction.isDisabled) {
      return DismissDirection.endToStart;
    }

    return DismissDirection.none;
  }

  Future<bool> _onAvailableDismissed(
    DismissDirection direction,
    AvailableSwipeAction rightSwipeAction,
    AvailableSwipeAction leftSwipeAction,
  ) async {
    return direction == DismissDirection.startToEnd
        ? await rightSwipeAction.execute(context, ref, widget.note)
        : await leftSwipeAction.execute(context, ref, widget.note);
  }

  Future<bool> _onArchivedDismissed(
    DismissDirection direction,
    ArchivedSwipeAction rightSwipeAction,
    ArchivedSwipeAction leftSwipeAction,
  ) async {
    return direction == DismissDirection.startToEnd
        ? await rightSwipeAction.execute(context, ref, widget.note)
        : await leftSwipeAction.execute(context, ref, widget.note);
  }

  Future<bool> _onDeletedDismissed(
    DismissDirection direction,
    DeletedSwipeAction rightSwipeAction,
    DeletedSwipeAction leftSwipeAction,
  ) async {
    return direction == DismissDirection.startToEnd
        ? await rightSwipeAction.execute(context, ref, widget.note)
        : await leftSwipeAction.execute(context, ref, widget.note);
  }

  void _onTap() {
    if (isNotesSelectionModeNotifier.value) {
      toggleSelectNote(ref, note: widget.note);
    } else {
      isEditModeNotifier.value = !PreferenceKey.openEditorReadingMode.preferenceOrDefault;
      currentNoteNotifier.value = widget.note;

      if (widget.search != null) {
        Navigator.pop(context);
      }

      closeAddNoteFabIfOpen();
      lockNoteNotifier.value = widget.note.requiresAuthentication;

      final EditorPageExtra extra = (isNewNote: false);
      context.pushNamed(NavigationRoute.editor.name, extra: extra);
    }
  }

  void _onLongPress() {
    isNotesSelectionModeNotifier.value = true;
    canPopNotifier.update();
    toggleSelectNote(ref, note: widget.note);
  }

  Widget _buildChecklistPreview(ChecklistNote note, KyotoPalette palette, int maxItems) {
    final lines = note.checklistLines.where((l) => l.text.trim().isNotEmpty).take(maxItems).toList();
    if (lines.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Wrap(
        spacing: 12,
        runSpacing: 5,
        children: [
          for (final item in lines)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 13,
                  height: 13,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: item.toggled ? palette.indigo : Colors.transparent,
                    border: Border.all(color: item.toggled ? palette.indigo : palette.inkMuted, width: 1.25),
                    borderRadius: BorderRadius.circular(2.6),
                  ),
                  child: item.toggled ? Icon(Icons.check_rounded, size: 10, color: palette.onIndigo) : null,
                ),
                const SizedBox(width: 5.5),
                Flexible(
                  child: Text(
                    item.text.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, height: 1.35, color: palette.inkSecondary),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);
    final showTitlesOnly = PreferenceKey.showTitlesOnly.preferenceOrDefault;
    final showTilesBackground = PreferenceKey.showTilesBackground.preferenceOrDefault;
    final showNoteTypeIcon = PreferenceKey.showNoteTypeIcon.preferenceOrDefault;
    final showNoteDate = PreferenceKey.showNoteDate.preferenceOrDefault;
    final sortMethod = SortMethod.fromPreference();
    final showTitlesOnlyDisableInSearchView = PreferenceKey.showTitlesOnlyDisableInSearchView.preferenceOrDefault;
    final maximumContentPreviewLines = PreferenceKey.maximumContentPreviewLines.preferenceOrDefault;
    final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;
    final showLabelsListOnNoteTile = PreferenceKey.showLabelsListOnNoteTile.preferenceOrDefault;
    final lockNote = PreferenceKey.lockNote.preferenceOrDefault;
    final biggerTitles = PreferenceKey.biggerTitles.preferenceOrDefault;
    final layout = ref.watch(preferencesProvider.select((preferences) => preferences.layout));

    final isCardStyle = widget.search != null || layout == Layout.grid || showTilesBackground;
    final requiresAuthentication = widget.note.requiresAuthentication;
    final contentPreview = requiresAuthentication ? '' : widget.note.contentPreview;
    final contentPreviewEmpty = requiresAuthentication || contentPreview.isEmpty;
    final showPreview = !showTitlesOnly && !contentPreviewEmpty;
    final showContentInsteadOfEmptyTitle = showTitlesOnly && widget.note.isTitleEmpty && !contentPreviewEmpty;
    final showInSearchView = widget.search != null && showTitlesOnlyDisableInSearchView && !contentPreviewEmpty;
    final showContent = !requiresAuthentication && (showPreview || showContentInsteadOfEmptyTitle || showInSearchView);
    final useChecklistPreview =
        showContent && widget.search == null && widget.note is ChecklistNote && !widget.note.isTitleEmpty;

    final searchTerms = widget.search != null ? tokenizeSearchQuery(widget.search!) : const <String>[];
    final displayedContentPreview = showContent && widget.search != null
        ? buildSearchPreviewSnippet(contentPreview, searchTerms)
        : contentPreview;
    final hasVisibleLabels = enableLabels && showLabelsListOnNoteTile && widget.note.labelsVisibleSorted.isNotEmpty;

    final titleStyle = TextStyle(
      fontFamily: Theme.of(context).textTheme.titleMedium?.fontFamily,
      fontSize: biggerTitles ? 16.5 : 14.8,
      fontWeight: FontWeight.w700,
      height: 1.36,
      color: palette.inkPrimary,
    );
    final titleStyleHighlighted = titleStyle.copyWith(color: palette.vermilion, fontWeight: FontWeight.w900);

    final contentStyle = TextStyle(
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      fontSize: 12.4,
      height: 1.52,
      color: palette.inkSecondary,
    );
    final contentStyleHighlighted = contentStyle.copyWith(color: palette.indigo, fontWeight: FontWeight.w700);

    Color backgroundColor;
    if (widget.note.selected) {
      backgroundColor = palette.drawerActive;
    } else if (widget.search != null) {
      backgroundColor = palette.surfaceElevated;
    } else if (isCardStyle) {
      backgroundColor = widget.note.pinned ? palette.pinnedContainer : palette.surfaceElevated;
    } else if (widget.inPinnedSection) {
      backgroundColor = palette.pinnedContainer;
    } else {
      backgroundColor = palette.canvas;
    }

    final borderRadius = isCardStyle ? BorderRadius.circular(12) : BorderRadius.circular(6);
    final tilePadding = isCardStyle
        ? const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 11)
        : widget.inPinnedSection
        ? const EdgeInsetsDirectional.fromSTEB(0, 7, 0, 9)
        : const EdgeInsetsDirectional.fromSTEB(2, 11, 2, 11);

    final dateText = showNoteDate
        ? (sortMethod == SortMethod.createdDate ? widget.note.createdTime : widget.note.editedTime).compactTileDate(
            context,
          )
        : null;

    final tile = Material(
      color: backgroundColor,
      shape: isCardStyle
          ? RoundedRectangleBorder(
              borderRadius: borderRadius,
              side: BorderSide(color: widget.note.selected ? palette.indigo : palette.hairline, width: 1),
            )
          : RoundedRectangleBorder(borderRadius: borderRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _onTap,
        onLongPress: widget.search != null ? null : _onLongPress,
        child: Padding(
          padding: tilePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title + compact status icons on top line
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: !widget.note.isTitleEmpty
                        ? (widget.search != null
                              ? SubstringHighlight(
                                  text: widget.note.title,
                                  terms: searchTerms,
                                  maxLines: layout == Layout.grid ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  textStyle: titleStyle,
                                  textStyleHighlight: titleStyleHighlighted,
                                )
                              : Text(
                                  widget.note.title,
                                  maxLines: layout == Layout.grid ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: titleStyle,
                                ))
                        : const SizedBox.shrink(),
                  ),
                  const Gap(8),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showNoteTypeIcon) Icon(widget.note.type.icon, size: 15, color: palette.inkMuted),
                        if (widget.note.pinned && !widget.note.deleted) ...[
                          const Gap(5),
                          Icon(Icons.push_pin_rounded, size: 15, color: palette.vermilion),
                        ],
                        if (lockNote && widget.note.locked) ...[
                          const Gap(5),
                          Icon(Icons.lock_outline_rounded, size: 15, color: palette.indigo),
                        ],
                      ],
                    ),
                  ),
                ],
              ),

              // Locked privacy pill OR Checklist preview OR Body text preview
              if (requiresAuthentication) ...[
                const Gap(6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: palette.lockPillBg, borderRadius: BorderRadius.circular(5)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 13, color: palette.indigo),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          context.l.kyoto_locked_preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: palette.inkSecondary, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (useChecklistPreview)
                _buildChecklistPreview(widget.note as ChecklistNote, palette, layout == Layout.grid ? 3 : 3)
              else if (showContent) ...[
                const Gap(4),
                widget.search != null
                    ? SubstringHighlight(
                        text: displayedContentPreview,
                        terms: searchTerms,
                        maxLines: maximumContentPreviewLines,
                        overflow: TextOverflow.ellipsis,
                        textStyle: contentStyle,
                        textStyleHighlight: contentStyleHighlighted,
                      )
                    : Text(
                        displayedContentPreview,
                        maxLines: maximumContentPreviewLines > 2 ? 2 : maximumContentPreviewLines,
                        overflow: TextOverflow.ellipsis,
                        style: contentStyle,
                      ),
              ],

              // Bottom editorial metadata baseline: colored-dot labels left + compact date right
              if (hasVisibleLabels || dateText != null) ...[
                const Gap(7),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (hasVisibleLabels) Expanded(child: NoteTileLabelsList(note: widget.note)) else const Spacer(),
                    if (dateText != null) ...[
                      const Gap(8),
                      Text(
                        dateText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: palette.inkMuted),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (widget.search != null) {
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5), child: tile);
    }

    final DismissDirection dismissDirection;
    Widget? mainDismissibleWidget;
    Widget? secondaryDismissibleWidget;
    final ConfirmDismissCallback? confirmDismiss;

    switch (widget.note.status) {
      case NoteStatus.available:
        final availableSwipeActionsPreferences = (
          right: PreferenceKey.swipeRightAction.preferenceOrDefault,
          left: PreferenceKey.swipeLeftAction.preferenceOrDefault,
        );
        final availableSwipeActions = (
          right: AvailableSwipeAction.rightFromPreference(
            preference: availableSwipeActionsPreferences.right,
            note: widget.note,
          ),
          left: AvailableSwipeAction.leftFromPreference(
            preference: availableSwipeActionsPreferences.left,
            note: widget.note,
          ),
        );

        dismissDirection = _getAvailableDismissDirection(availableSwipeActions.right, availableSwipeActions.left);
        switch (dismissDirection) {
          case DismissDirection.horizontal:
            mainDismissibleWidget = AvailableDismissible(
              key: ValueKey('${widget.note.id}_right'),
              swipeAction: availableSwipeActions.right,
              direction: SwipeDirection.right,
            );
            secondaryDismissibleWidget = AvailableDismissible(
              key: ValueKey('${widget.note.id}_left'),
              swipeAction: availableSwipeActions.left,
              direction: SwipeDirection.left,
            );
          case DismissDirection.startToEnd:
            mainDismissibleWidget = AvailableDismissible(
              swipeAction: availableSwipeActions.right,
              direction: SwipeDirection.right,
            );
          case DismissDirection.endToStart:
            mainDismissibleWidget = AvailableDismissible(
              swipeAction: availableSwipeActions.left,
              direction: SwipeDirection.left,
            );
          case DismissDirection.none:
            break;
          default:
            throw Exception(
              'Unexpected dismiss direction when building the available dismissible widgets: $dismissDirection',
            );
        }

        confirmDismiss = (DismissDirection direction) =>
            _onAvailableDismissed(direction, availableSwipeActions.right, availableSwipeActions.left);

      case NoteStatus.archived:
        final archivedSwipeActions = (
          right: ArchivedSwipeAction.rightFromPreference(),
          left: ArchivedSwipeAction.leftFromPreference(),
        );

        dismissDirection = _getArchivedDismissDirection(archivedSwipeActions.right, archivedSwipeActions.left);
        switch (dismissDirection) {
          case DismissDirection.horizontal:
            mainDismissibleWidget = ArchivedDismissible(
              key: ValueKey('${widget.note.id}_archived_right'),
              direction: SwipeDirection.right,
            );
            secondaryDismissibleWidget = ArchivedDismissible(
              key: ValueKey('${widget.note.id}_archived_left'),
              direction: SwipeDirection.left,
            );
          case DismissDirection.startToEnd:
            mainDismissibleWidget = ArchivedDismissible(direction: SwipeDirection.right);
          case DismissDirection.endToStart:
            mainDismissibleWidget = ArchivedDismissible(direction: SwipeDirection.left);
          case DismissDirection.none:
            break;
          default:
            throw Exception(
              'Unexpected dismiss direction when building the archived dismissible widgets: $dismissDirection',
            );
        }

        confirmDismiss = (DismissDirection direction) =>
            _onArchivedDismissed(direction, archivedSwipeActions.right, archivedSwipeActions.left);

      case NoteStatus.deleted:
        final deletedSwipeActions = (
          right: DeletedSwipeAction.rightFromPreference(),
          left: DeletedSwipeAction.leftFromPreference(),
        );

        dismissDirection = _getDeletedDismissDirection(deletedSwipeActions.right, deletedSwipeActions.left);
        switch (dismissDirection) {
          case DismissDirection.horizontal:
            mainDismissibleWidget = DeletedDismissible(
              key: ValueKey('${widget.note.id}_deleted_right'),
              direction: SwipeDirection.right,
            );
            secondaryDismissibleWidget = DeletedDismissible(
              key: ValueKey('${widget.note.id}_deleted_left'),
              direction: SwipeDirection.left,
            );
          case DismissDirection.startToEnd:
            mainDismissibleWidget = DeletedDismissible(direction: SwipeDirection.right);
          case DismissDirection.endToStart:
            mainDismissibleWidget = DeletedDismissible(direction: SwipeDirection.left);
          case DismissDirection.none:
            break;
          default:
            throw Exception(
              'Unexpected dismiss direction when building the deleted dismissible widgets: $dismissDirection',
            );
        }

        confirmDismiss = (DismissDirection direction) {
          return _onDeletedDismissed(direction, deletedSwipeActions.right, deletedSwipeActions.left);
        };
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: Dismissible(
        key: Key(widget.note.id),
        direction: dismissDirection,
        background: mainDismissibleWidget,
        secondaryBackground: secondaryDismissibleWidget,
        confirmDismiss: confirmDismiss,
        child: tile,
      ),
    );
  }
}
