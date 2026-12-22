import 'package:flutter/material.dart';

import '../../../../common/extensions/build_context_extension.dart';
import '../../../../common/ui/kyoto_palette.dart';

/// Compact horizontal Markdown formatting toolbar displayed above the keyboard while editing a Markdown note.
class MarkdownToolbar extends StatelessWidget {
  /// Creates a Markdown toolbar bound to [controller].
  const MarkdownToolbar({super.key, required this.controller, required this.onChanged});

  /// Text controller of the Markdown editor.
  final TextEditingController controller;

  /// Called after inserting or wrapping Markdown syntax so changes are saved.
  final VoidCallback onChanged;

  void _wrapSelection(String prefix, String suffix, {String placeholder = ''}) {
    final value = controller.value;
    final text = value.text;
    final selection = value.selection;

    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final selected = start < end ? text.substring(start, end) : placeholder;

    final updatedText = '${text.substring(0, start)}$prefix$selected$suffix${text.substring(end)}';
    final newSelectionStart = start + prefix.length;
    final newSelectionEnd = newSelectionStart + selected.length;

    controller.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection(baseOffset: newSelectionStart, extentOffset: newSelectionEnd),
    );
    onChanged();
  }

  void _insertLinePrefix(String prefix) {
    final value = controller.value;
    final text = value.text;
    final selection = value.selection;
    final cursor = selection.isValid ? selection.start : text.length;

    final lineStart = cursor == 0 ? 0 : text.lastIndexOf('\n', cursor - 1) + 1;
    final updatedText = '${text.substring(0, lineStart)}$prefix${text.substring(lineStart)}';
    final newCursor = cursor + prefix.length;

    controller.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    onChanged();
  }

  void _insertSnippet(String snippet, {int? cursorOffset}) {
    final value = controller.value;
    final text = value.text;
    final selection = value.selection;

    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;

    final updatedText = '${text.substring(0, start)}$snippet${text.substring(end)}';
    final newCursor = start + (cursorOffset ?? snippet.length);

    controller.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);

    return Container(
      decoration: BoxDecoration(
        color: palette.toolbarSurface,
        border: Border(top: BorderSide(color: palette.hairline, width: 1)),
      ),
      height: 44,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
        child: Row(
          children: [
            _ToolbarAction(
              icon: Icons.title,
              tooltip: context.l.md_toolbar_heading,
              onPressed: () => _insertLinePrefix('## '),
            ),
            _ToolbarAction(
              icon: Icons.format_bold,
              tooltip: context.l.md_toolbar_bold,
              onPressed: () => _wrapSelection('**', '**'),
            ),
            _ToolbarAction(
              icon: Icons.format_italic,
              tooltip: context.l.md_toolbar_italic,
              onPressed: () => _wrapSelection('*', '*'),
            ),
            _ToolbarAction(
              icon: Icons.format_strikethrough,
              tooltip: context.l.md_toolbar_strike,
              onPressed: () => _wrapSelection('~~', '~~'),
            ),
            _ToolbarAction(
              icon: Icons.code,
              tooltip: context.l.md_toolbar_code,
              onPressed: () => _wrapSelection('`', '`'),
            ),
            _ToolbarAction(
              icon: Icons.data_object,
              tooltip: context.l.md_toolbar_code_block,
              onPressed: () => _wrapSelection('\n```\n', '\n```\n'),
            ),
            _ToolbarAction(
              icon: Icons.check_box_outlined,
              tooltip: context.l.md_toolbar_checklist,
              onPressed: () => _insertLinePrefix('- [ ] '),
            ),
            _ToolbarAction(
              icon: Icons.format_list_bulleted,
              tooltip: context.l.md_toolbar_bullet_list,
              onPressed: () => _insertLinePrefix('- '),
            ),
            _ToolbarAction(
              icon: Icons.format_list_numbered,
              tooltip: context.l.md_toolbar_numbered_list,
              onPressed: () => _insertLinePrefix('1. '),
            ),
            _ToolbarAction(
              icon: Icons.format_quote,
              tooltip: context.l.md_toolbar_quote,
              onPressed: () => _insertLinePrefix('> '),
            ),
            _ToolbarAction(
              icon: Icons.link,
              tooltip: context.l.md_toolbar_link,
              onPressed: () => _wrapSelection('[', '](https://)'),
            ),
            _ToolbarAction(
              icon: Icons.horizontal_rule,
              tooltip: context.l.md_toolbar_divider,
              onPressed: () => _insertSnippet('\n---\n'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarAction extends StatelessWidget {
  const _ToolbarAction({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
    );
  }
}
