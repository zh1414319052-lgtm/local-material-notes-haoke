import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../../models/label/label.dart';
import '../../../models/note/note.dart';
import '../../../models/note/note_status.dart';
import '../../../providers/notes/notes_provider.dart';
import '../../../providers/preferences/preferences_provider.dart';
import '../../constants/paddings.dart';
import '../../constants/sizes.dart';
import '../../extensions/build_context_extension.dart';
import '../../preferences/enums/layout.dart';
import '../../preferences/preference_key.dart';
import '../../ui/kyoto_palette.dart';
import '../placeholders/empty_placeholder.dart';
import '../placeholders/error_placeholder.dart';
import '../placeholders/loading_placeholder.dart';
import 'note_tile.dart';

/// List of notes with Kyoto Monograph editorial pinned callout and ruled entries.
class NotesList extends ConsumerWidget {
  /// Default constructor.
  const NotesList({super.key, required this.notesStatus, this.label, this.filterPredicate});

  /// The status of the notes in the page.
  final NoteStatus notesStatus;

  /// The current label filter.
  ///
  /// Used instead of [currentLabelFilter] to avoid a provider rebuild when it changes.
  final Label? label;

  /// Optional in-memory filter applied to the displayed notes.
  final bool Function(Note note)? filterPredicate;

  Widget _buildPinnedCallout(BuildContext context, List<Note> pinnedNotes, KyotoPalette palette) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: palette.pinnedContainer,
        borderRadius: const BorderRadiusDirectional.only(
          topStart: Radius.circular(2),
          bottomStart: Radius.circular(2),
          topEnd: Radius.circular(10),
          bottomEnd: Radius.circular(10),
        ),
        border: BorderDirectional(start: BorderSide(color: palette.indigo, width: 3.0)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(13, 11, 13, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5.5,
                        height: 5.5,
                        decoration: BoxDecoration(color: palette.vermilion, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        context.l.kyoto_pinned_index,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: palette.indigo,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    context.l.kyoto_count_unit(pinnedNotes.length),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: palette.indigo),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < pinnedNotes.length; i++) ...[
              NoteTile(key: ValueKey(pinnedNotes[i].id), note: pinnedNotes[i], inPinnedSection: true),
              if (i < pinnedNotes.length - 1) Divider(height: 1, thickness: 1, color: palette.pinnedHairline),
            ],
          ],
        ),
      ),
    );
  }

  /// Returns the child of the widget.
  Widget child(BuildContext context, WidgetRef ref, List<Note> notes) {
    final palette = KyotoPalette.of(context);

    if (notes.isEmpty) {
      return switch (notesStatus) {
        NoteStatus.available => EmptyPlaceholder.available(context),
        NoteStatus.archived => EmptyPlaceholder.archived(context),
        NoteStatus.deleted => EmptyPlaceholder.deleted(context),
      };
    }

    final visibleNotes = filterPredicate == null ? notes : notes.where(filterPredicate!).toList();
    if (visibleNotes.isEmpty) {
      return Center(
        child: Padding(
          padding: Paddings.all(32),
          child: Text(
            context.l.placeholder_filtered_empty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: palette.inkMuted),
          ),
        ),
      );
    }

    final showTilesBackground = PreferenceKey.showTilesBackground.preferenceOrDefault;
    final layout = ref.watch(preferencesProvider.select((preferences) => preferences.layout));

    // Grid layout
    if (layout == Layout.grid) {
      final columnsCount = MediaQuery.of(context).size.width ~/ Sizes.gridLayoutColumnWidth.size;
      final crossAxisCount = columnsCount > 2 ? columnsCount : 2;

      return AlignedGridView.count(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        crossAxisCount: crossAxisCount,
        itemCount: visibleNotes.length,
        itemBuilder: (context, index) {
          final note = visibleNotes[index];

          return NoteTile(key: ValueKey(note.id), note: note);
        },
      );
    }

    // List layout with explicit card backgrounds enabled
    if (showTilesBackground) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: visibleNotes.length,
        itemBuilder: (context, index) => NoteTile(key: ValueKey(visibleNotes[index].id), note: visibleNotes[index]),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
      );
    }

    // Default Kyoto Monograph editorial list: warm sand Pinned Index block + open ruled entries
    final pinnedNotes = notesStatus == NoteStatus.available
        ? visibleNotes.where((n) => n.pinned).toList()
        : const <Note>[];
    final regularNotes = notesStatus == NoteStatus.available
        ? visibleNotes.where((n) => !n.pinned).toList()
        : visibleNotes;

    final hasPinned = pinnedNotes.isNotEmpty;
    final itemCount = (hasPinned ? 1 : 0) + regularNotes.length;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 96),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (hasPinned && index == 0) {
          return _buildPinnedCallout(context, pinnedNotes, palette);
        }

        final regularIndex = hasPinned ? index - 1 : index;
        final note = regularNotes[regularIndex];
        final isLast = regularIndex == regularNotes.length - 1;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NoteTile(key: ValueKey(note.id), note: note),
            if (!isLast) Divider(height: 1, thickness: 1, color: palette.hairline),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(notesProvider(status: notesStatus, label: label))
        .when(
          data: (notes) => child(context, ref, notes),
          error: (exception, stackTrace) => ErrorPlaceholder(exception: exception, stackTrace: stackTrace),
          loading: () => const LoadingPlaceholder(),
        );
  }
}
