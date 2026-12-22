import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';

import '../../../common/extensions/build_context_extension.dart';
import '../../../common/preferences/preference_key.dart';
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

/// Horizontal scrollable filter chip bar for one-tap filtering by note type, pinned state, and visible tags.
class NotesFilterBar extends ConsumerWidget {
  /// Creates a home quick filter bar.
  const NotesFilterBar({super.key, required this.filter, required this.showLabelChips, required this.onChanged});

  /// Active filter state.
  final HomeNoteFilter filter;

  /// Whether to include tag filter chips (disabled when already inside a single-tag page).
  final bool showLabelChips;

  /// Called when the user changes any filter chip.
  final ValueChanged<HomeNoteFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availableTypes = NoteType.available;
    final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;
    final labels = (showLabelChips && enableLabels)
        ? (ref.watch(labelsNavigationProvider).value ?? const <Label>[])
        : const <Label>[];

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 4),
        children: [
          FilterChip(
            label: Text(context.l.filter_all),
            selected: !filter.isActive,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => onChanged(const HomeNoteFilter()),
          ),
          const Gap(8),
          FilterChip(
            avatar: const Icon(Icons.push_pin_outlined, size: 16),
            label: Text(context.l.filter_pinned),
            selected: filter.pinnedOnly,
            visualDensity: VisualDensity.compact,
            onSelected: (selected) => onChanged(filter.copyWith(pinnedOnly: selected)),
          ),
          if (availableTypes.length > 1)
            for (final type in availableTypes) ...[
              const Gap(8),
              FilterChip(
                avatar: Icon(type.icon, size: 16),
                label: Text(type.title(context)),
                selected: filter.noteType == type,
                visualDensity: VisualDensity.compact,
                onSelected: (selected) =>
                    onChanged(selected ? filter.copyWith(noteType: type) : filter.copyWith(clearNoteType: true)),
              ),
            ],
          for (final label in labels) ...[
            const Gap(8),
            FilterChip(
              avatar: Icon(
                label.pinned ? Icons.label_important_outline : Icons.label_outline,
                size: 16,
                color: label.color,
              ),
              label: Text(label.name),
              selected: filter.labelName == label.name,
              visualDensity: VisualDensity.compact,
              onSelected: (selected) =>
                  onChanged(selected ? filter.copyWith(labelName: label.name) : filter.copyWith(clearLabelName: true)),
            ),
          ],
        ],
      ),
    );
  }
}
