import 'package:flutter/material.dart';

import '../../../models/label/label.dart';
import '../../preferences/preference_key.dart';
import '../../ui/kyoto_palette.dart';

/// Editorial colored-dot badge of a label (Kyoto Monograph Style H).
class LabelBadge extends StatelessWidget {
  /// A badge displaying the name of a [label] and its color dot.
  const LabelBadge({super.key, required this.label});

  /// The label to display in the badge.
  final Label label;

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);
    final lockLabel = PreferenceKey.lockLabel.preferenceOrDefault;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: label.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4.5),
        if (lockLabel && label.locked) ...[
          Icon(Icons.lock_outline, size: 11, color: palette.inkMuted),
          const SizedBox(width: 2.5),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 96),
          child: Text(
            label.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: palette.inkSecondary),
          ),
        ),
      ],
    );
  }
}
