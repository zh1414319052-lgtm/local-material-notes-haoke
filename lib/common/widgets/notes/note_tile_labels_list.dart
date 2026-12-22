import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/note/note.dart';
import '../labels/label_badge.dart';
import '../labels/label_placeholder_badge.dart';

/// List of labels on note tiles (Kyoto Monograph horizontal dot-tag row).
class NoteTileLabelsList extends ConsumerStatefulWidget {
  /// The list of labels of the [note] on the note tiles.
  const NoteTileLabelsList({super.key, required this.note});

  /// The note for which the labels are displayed.
  final Note note;

  @override
  ConsumerState<NoteTileLabelsList> createState() => _NoteTileWidgetsState();
}

class _NoteTileWidgetsState extends ConsumerState<NoteTileLabelsList> {
  final maxLabels = 3;

  @override
  Widget build(BuildContext context) {
    final noteLabels = widget.note.labelsVisibleSorted;

    return Wrap(
      spacing: 9.0,
      runSpacing: 4.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...noteLabels.take(maxLabels).map((label) => LabelBadge(label: label)),
        if (noteLabels.length > maxLabels) LabelPlaceholderBadge(text: '+${noteLabels.length - maxLabels}'),
      ],
    );
  }
}
