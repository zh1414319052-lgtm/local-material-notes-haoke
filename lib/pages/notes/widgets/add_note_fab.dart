import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_expandable_fab/flutter_expandable_fab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../common/actions/notes/add.dart';
import '../../../common/actions/notes/pop.dart';
import '../../../common/constants/constants.dart';
import '../../../common/extensions/build_context_extension.dart';
import '../../../common/ui/kyoto_palette.dart';
import '../../../models/label/label.dart';
import '../../../models/note/types/note_type.dart';
import '../../../providers/notifiers/notifiers.dart';

/// Kyoto Monograph Indigo Pill Floating Action Button (`＋ 记一笔` / `+ Write`).
class AddNoteFab extends ConsumerStatefulWidget {
  /// Default constructor.
  const AddNoteFab({super.key, required this.label});

  /// The current label.
  final Label? label;

  @override
  ConsumerState<AddNoteFab> createState() => _AddNoteFabState();
}

class _AddNoteFabState extends ConsumerState<AddNoteFab> {
  void onOpen() {
    canPopNotifier.update();
  }

  void onClose() {
    canPopNotifier.update();
  }

  FloatingActionButtonBuilder _buildPillToggle({
    required String heroTag,
    required IconData icon,
    required bool isOpenButton,
  }) {
    return FloatingActionButtonBuilder(
      size: 46,
      builder: (context, onPressed, progress) {
        final palette = KyotoPalette.of(context);
        final reduceMotion = MediaQuery.disableAnimationsOf(context);

        return AnimatedBuilder(
          animation: progress,
          builder: (context, _) {
            final angle = reduceMotion ? 0.0 : progress.value * math.pi / 4;

            return isOpenButton
                ? SizedBox(
                    height: 46,
                    child: FloatingActionButton.extended(
                      heroTag: heroTag,
                      onPressed: onPressed,
                      backgroundColor: palette.indigo,
                      foregroundColor: palette.onIndigo,
                      elevation: 5,
                      shape: const StadiumBorder(),
                      extendedPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
                      icon: Transform.rotate(angle: angle, child: Icon(icon, size: 18)),
                      label: Text(
                        context.l.kyoto_fab_write,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.4),
                      ),
                    ),
                  )
                : SizedBox(
                    width: 46,
                    height: 46,
                    child: FloatingActionButton(
                      heroTag: heroTag,
                      onPressed: onPressed,
                      backgroundColor: palette.indigo,
                      foregroundColor: palette.onIndigo,
                      elevation: 5,
                      shape: const CircleBorder(),
                      child: Icon(icon, size: 20),
                    ),
                  );
          },
        );
      },
    );
  }

  void onPressed(NoteType noteType) {
    closeAddNoteFabIfOpen();

    addNote(context, ref, noteType: noteType);
  }

  Widget _buildSubOption(BuildContext context, NoteType noteType, String heroTag, String tooltip) {
    final palette = KyotoPalette.of(context);

    return FloatingActionButton.extended(
      heroTag: heroTag,
      tooltip: tooltip,
      onPressed: () => onPressed(noteType),
      backgroundColor: palette.surfaceElevated,
      foregroundColor: palette.indigo,
      elevation: 3,
      shape: StadiumBorder(side: BorderSide(color: palette.pinnedHairline, width: 1)),
      icon: Icon(noteType.icon, size: 18),
      label: Text(noteType.title(context), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableNotesTypes = NoteType.available;
    final palette = KyotoPalette.of(context);

    return availableNotesTypes.length == 1
        ? SizedBox(
            height: 46,
            child: FloatingActionButton.extended(
              tooltip: context.l.tooltip_fab_add_note,
              backgroundColor: palette.indigo,
              foregroundColor: palette.onIndigo,
              elevation: 5,
              shape: const StadiumBorder(),
              extendedPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
              onPressed: () => onPressed(availableNotesTypes.first),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                context.l.kyoto_fab_write,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.4),
              ),
            ),
          )
        : ExpandableFab(
            key: widget.label == null ? addNoteFabKey : labeledAddNoteFabKey,
            type: ExpandableFabType.up,
            childrenAnimation: ExpandableFabAnimation.none,
            distance: 62,
            overlayStyle: ExpandableFabOverlayStyle(
              color: Colors.black.withValues(alpha: palette.isDark ? 0.42 : 0.16),
            ),
            openButtonBuilder: _buildPillToggle(
              heroTag: '<open add note FAB hero tag>',
              icon: Icons.add_rounded,
              isOpenButton: true,
            ),
            closeButtonBuilder: _buildPillToggle(
              heroTag: '<close add note FAB hero tag>',
              icon: Icons.close_rounded,
              isOpenButton: false,
            ),
            afterOpen: onOpen,
            afterClose: onClose,
            children: [
              if (availableNotesTypes.contains(NoteType.plainText))
                _buildSubOption(
                  context,
                  NoteType.plainText,
                  '<add plain text note hero tag>',
                  context.l.tooltip_fab_add_plain_text_note,
                ),
              if (availableNotesTypes.contains(NoteType.markdown))
                _buildSubOption(
                  context,
                  NoteType.markdown,
                  '<add markdown note hero tag>',
                  context.l.tooltip_fab_add_markdown_note,
                ),
              if (availableNotesTypes.contains(NoteType.richText))
                _buildSubOption(
                  context,
                  NoteType.richText,
                  '<add rich text note hero tag>',
                  context.l.tooltip_fab_add_rich_text_note,
                ),
              if (availableNotesTypes.contains(NoteType.checklist))
                _buildSubOption(
                  context,
                  NoteType.checklist,
                  '<add checklist note hero tag>',
                  context.l.tooltip_fab_add_checklist_note,
                ),
            ],
          );
  }
}
