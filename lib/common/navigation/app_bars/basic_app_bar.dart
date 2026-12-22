import 'package:flutter/material.dart';

import '../../ui/kyoto_palette.dart';

/// Basic editorial app bar with subtle Kyoto Monograph hairline divider.
class BasicAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// A basic app bar with a title.
  const BasicAppBar({super.key, required this.title});

  /// Title to display in the app bar.
  final String title;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);

    return AppBar(
      title: Text(title),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 16), color: palette.hairline),
      ),
    );
  }
}
