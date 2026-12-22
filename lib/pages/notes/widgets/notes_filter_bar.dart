import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../common/extensions/build_context_extension.dart';
import '../../../common/preferences/preference_key.dart';
import '../../../common/ui/kyoto_palette.dart';
import '../../../models/label/label.dart';
import '../../../models/note/note.dart';
import '../../../models/note/types/note_type.dart';
import '../../../providers/labels/labels_navigation/labels_navigation_provider.dart';

/// Immutable quick filter state for the notes home screen.
class HomeNoteFilter {
  /// Creates a home filter configuration.
  const HomeNoteFilter({this.noteType, this.pinnedOnly = false, this.labelName});

  /// Selected note type filter, or `null` for all types.
  final NoteType? noteType;

  /// Whether to show only pinned notes.
  final bool pinnedOnly;

  /// Selected label name filter, or `null` for all labels.
  final String? labelName;

  /// Whether any filter criterion is currently active.
  bool get isActive => noteType != null || pinnedOnly || labelName != null;

  /// Returns whether [note] matches all active filter criteria.
  bool matches(Note note) {
    if (noteType != null && note.type != noteType) {
      return false;
    }
    if (pinnedOnly && !note.pinned) {
      return false;
    }
    if (labelName != null && !note.labels.any((label) => label.name == labelName)) {
      return false;
    }

    return true;
  }

  /// Returns a copy with updated fields.
  HomeNoteFilter copyWith({
    NoteType? noteType,
    bool clearNoteType = false,
    bool? pinnedOnly,
    String? labelName,
    bool clearLabelName = false,
  }) {
    return HomeNoteFilter(
      noteType: clearNoteType ? null : (noteType ?? this.noteType),
      pinnedOnly: pinnedOnly ?? this.pinnedOnly,
      labelName: clearLabelName ? null : (labelName ?? this.labelName),
    );
  }
}

/// Editorial underline-tab quick filter bar for one-tap filtering (Kyoto Monograph Style H).
class NotesFilterBar extends ConsumerWidget {
  /// Creates a home quick filter bar.
  const NotesFilterBar({super.key, required this.filter, required this.showLabelChips, required this.onChanged});

  /// Active filter state.
  final HomeNoteFilter filter;

  /// Whether to include tag filter tabs (disabled when already inside a single-tag page).
  final bool showLabelChips;

  /// Called when the user changes any filter tab.
  final ValueChanged<HomeNoteFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = KyotoPalette.of(context);
    final availableTypes = NoteType.available;
    final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;
    final labels = (showLabelChips && enableLabels)
        ? (ref.watch(labelsNavigationProvider).value ?? const <Label>[])
        : const <Label>[];
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration = reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    return Container(
      height: 39,
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(bottom: BorderSide(color: palette.hairline, width: 1)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 18),
        children: [
          _EditorialTab(
            label: context.l.filter_all,
            selected: !filter.isActive,
            palette: palette,
            duration: animDuration,
            onTap: () => onChanged(const HomeNoteFilter()),
          ),
          _EditorialTab(
            label: context.l.filter_pinned,
            selected: filter.pinnedOnly,
            palette: palette,
            duration: animDuration,
            onTap: () => onChanged(filter.copyWith(pinnedOnly: !filter.pinnedOnly)),
          ),
          if (availableTypes.length > 1)
            for (final type in availableTypes)
              _EditorialTab(
                label: type.title(context),
                selected: filter.noteType == type,
                palette: palette,
                duration: animDuration,
                onTap: () => onChanged(
                  filter.noteType == type ? filter.copyWith(clearNoteType: true) : filter.copyWith(noteType: type),
                ),
              ),
          for (final label in labels)
            _EditorialTab(
              label: label.name,
              dotColor: label.color,
              selected: filter.labelName == label.name,
              palette: palette,
              duration: animDuration,
              onTap: () => onChanged(
                filter.labelName == label.name
                    ? filter.copyWith(clearLabelName: true)
                    : filter.copyWith(labelName: label.name),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditorialTab extends StatelessWidget {
  const _EditorialTab({
    required this.label,
    required this.selected,
    required this.palette,
    required this.duration,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final KyotoPalette palette;
  final Duration duration;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dotColor != null) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                  ],
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
                      fontSize: 12.6,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? palette.indigo : palette.inkMuted,
                    ),
                    child: Text(label),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              height: 2.4,
              width: selected ? 26 : 0,
              decoration: BoxDecoration(
                color: selected ? palette.indigo : Colors.transparent,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
