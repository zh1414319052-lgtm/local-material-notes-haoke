import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import '../../../common/constants/paddings.dart';
import '../../../common/extensions/build_context_extension.dart';
import '../../../common/ui/kyoto_palette.dart';
import '../../../common/ui/snack_bar_utils.dart';
import '../editor_session_controller.dart';

/// Compact in-note find and optional replace bar shown at the top of the editor.
class EditorFindBar extends StatefulWidget {
  /// Creates an in-note find bar bound to [session].
  const EditorFindBar({super.key, required this.session});

  /// Active editor session controller.
  final EditorSessionController session;

  @override
  State<EditorFindBar> createState() => _EditorFindBarState();
}

class _EditorFindBarState extends State<EditorFindBar> {
  late final TextEditingController _findController;
  late final TextEditingController _replaceController;
  bool _showReplace = false;

  @override
  void initState() {
    super.initState();

    _findController = TextEditingController(text: widget.session.findQuery.value);
    _replaceController = TextEditingController();
  }

  @override
  void dispose() {
    _findController.dispose();
    _replaceController.dispose();

    super.dispose();
  }

  void _replaceOne() {
    final count = widget.session.replaceCurrent(_replaceController.text);
    if (count > 0 && mounted) {
      SnackBarUtils().show(context, text: context.l.editor_replace_done(count));
    }
  }

  void _replaceAll() {
    final count = widget.session.replaceAll(_replaceController.text);
    if (count > 0 && mounted) {
      SnackBarUtils().show(context, text: context.l.editor_replace_done(count));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<bool>(
      valueListenable: widget.session.supportsReplace,
      builder: (context, supportsReplace, _) {
        final showReplaceRow = _showReplace && supportsReplace;

        final palette = KyotoPalette.of(context);

        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 4),
          child: Material(
            color: palette.pinnedContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: palette.pinnedHairline, width: 1),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 8, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (supportsReplace)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: context.l.editor_find_replace_toggle,
                          icon: Icon(_showReplace ? Icons.expand_less : Icons.expand_more),
                          onPressed: () {
                            setState(() {
                              _showReplace = !_showReplace;
                            });
                          },
                        ),
                      Expanded(
                        child: TextField(
                          controller: _findController,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: context.l.editor_find_hint,
                            prefixIcon: const Icon(Icons.search, size: 18),
                            prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          ),
                          onChanged: widget.session.setFindQuery,
                          onSubmitted: (_) => widget.session.findNext(),
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: widget.session.matchCount,
                        builder: (context, total, _) {
                          return ValueListenableBuilder<int>(
                            valueListenable: widget.session.currentMatchIndex,
                            builder: (context, activeIndex, _) {
                              final label = total == 0 ? '0/0' : '${activeIndex + 1}/$total';

                              return Padding(
                                padding: Paddings.horizontal(4),
                                child: Text(
                                  label,
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                                ),
                              );
                            },
                          );
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.l.editor_find_previous,
                        icon: const Icon(Icons.keyboard_arrow_up),
                        onPressed: widget.session.findPrevious,
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.l.editor_find_next,
                        icon: const Icon(Icons.keyboard_arrow_down),
                        onPressed: widget.session.findNext,
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.fl.closeButtonTooltip,
                        icon: const Icon(Icons.close),
                        onPressed: widget.session.closeFindBar,
                      ),
                    ],
                  ),
                  if (showReplaceRow) ...[
                    const Gap(4),
                    Row(
                      children: [
                        const Gap(40),
                        Expanded(
                          child: TextField(
                            controller: _replaceController,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: context.l.editor_replace_hint,
                            ),
                            onSubmitted: (_) => _replaceOne(),
                          ),
                        ),
                        TextButton(onPressed: _replaceOne, child: Text(context.l.editor_replace_one)),
                        TextButton(onPressed: _replaceAll, child: Text(context.l.editor_replace_all)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
