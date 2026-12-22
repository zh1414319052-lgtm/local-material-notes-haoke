import 'package:flutter/material.dart';

import '../../ui/kyoto_palette.dart';

/// Compact overflow indicator badge (`+1`) matching Kyoto Monograph dot tags.
class LabelPlaceholderBadge extends StatelessWidget {
  /// Displays a muted overflow count [text].
  const LabelPlaceholderBadge({super.key, required this.text});

  /// The text to display in the badge.
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);

    return Text(
      text.replaceAll(' ', ''),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: palette.inkMuted),
    );
  }
}
