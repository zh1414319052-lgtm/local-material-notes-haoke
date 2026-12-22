import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../models/label/label.dart';
import '../../../../models/note/note.dart';
import '../../../../models/note/note_status.dart';
import '../../../../providers/notes/notes_provider.dart';
import '../../../../providers/notifiers/notifiers.dart';
import '../../../../providers/preferences/preferences_provider.dart';
import '../../../../services/notes/notes_search.dart';
import '../../../../services/notes/notes_service.dart';
import '../../../constants/paddings.dart';
import '../../../extensions/build_context_extension.dart';
import '../../../preferences/enums/layout.dart';
import '../../../preferences/enums/sort_method.dart';
import '../../../preferences/preference_key.dart';
import '../../../preferences/watched_preferences.dart';
import '../../../widgets/notes/note_tile.dart';
import '../../../widgets/placeholders/empty_placeholder.dart';

/// Notes list and bin's app bar.
///
/// Contains:
///   - The title of the notes list route or the bin route.
///   - The button to toggle the notes layout.
///   - The button to change the notes sorting method.
///   - The button to search through the notes (both title and content).
class NotesAppBar extends ConsumerStatefulWidget {
  /// Default constructor.
  const NotesAppBar({super.key, required this.notesStatus, this.label});

  /// Whether the current page is the notes list.
  final NoteStatus notesStatus;

  /// The label used to filter the notes.
  final Label? label;

  @override
  ConsumerState<NotesAppBar> createState() => _NotesAppBarState();
}

class _NotesAppBarState extends ConsumerState<NotesAppBar> {
  static const Duration _searchDebounce = Duration(milliseconds: 250);

  late final SearchController _searchController;
  int _searchGeneration = 0;
  List<Widget> _latestSearchResults = const [];

  @override
  void initState() {
    super.initState();

    _searchController = SearchController();
  }

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }

  /// Returns the title of the app bar.
  String title(BuildContext context) {
    switch (widget.notesStatus) {
      case NoteStatus.available:
        return widget.label?.name ?? context.l.navigation_notes;
      case NoteStatus.archived:
        return context.l.navigation_archives;
      case NoteStatus.deleted:
        return context.l.navigation_bin;
    }
  }

  /// Returns the placeholder for the search button used when the search isn't available.
  Widget searchButtonPlaceholder(BuildContext context) {
    return IconButton(onPressed: null, icon: const Icon(Icons.search), tooltip: context.l.tooltip_search);
  }

  /// Toggles the notes layout.
  void toggleLayout(Layout currentLayout) {
    final newLayout = currentLayout == Layout.list ? Layout.grid : Layout.list;

    PreferenceKey.layout.set(newLayout.name);

    ref.read(preferencesProvider.notifier).update(WatchedPreferences(layout: newLayout));
  }

  /// Sorts the notes according to the [sortMethod] and whether they should be sorted in [ascending] order.
  void sort(BuildContext context, {SortMethod? sortMethod, bool? ascending}) {
    // The 'Ascending' menu item was taped
    if (sortMethod == SortMethod.ascending) {
      final oldAscendingPreference = PreferenceKey.sortAscending.preferenceOrDefault;

      PreferenceKey.sortAscending.set(!oldAscendingPreference);
    }
    // The 'Creation date', 'Edited date' or 'Title' menu items were taped
    else if (sortMethod != null) {
      final oldSortMethod = SortMethod.fromPreference();

      PreferenceKey.sortMethod.set(sortMethod.name);

      // Force the ascending sort when sorting by title
      if (sortMethod == SortMethod.title) {
        PreferenceKey.sortAscending.set(true);
      }
      // Force the descending sort when sorting by a date and if the previous sort was not based on a date
      else if (!oldSortMethod.onDate && sortMethod.onDate) {
        PreferenceKey.sortAscending.set(false);
      }
    }
    // The checkbox of the 'Ascending' menu item was toggled
    else if (ascending != null) {
      PreferenceKey.sortAscending.set(ascending);

      Navigator.pop(context);
    }

    ref.read(notesProvider(status: widget.notesStatus, label: currentLabelFilter).notifier).sort();
  }

  /// Debounced background full-text search that discards stale futures.
  Future<List<Widget>> searchNotes(BuildContext context, String? search) async {
    final trimmed = search?.trim() ?? '';
    if (!isValidSearchQuery(trimmed)) {
      _searchGeneration++;
      _latestSearchResults = const [];

      return _latestSearchResults;
    }

    final generation = ++_searchGeneration;
    await Future<void>.delayed(_searchDebounce);
    if (generation != _searchGeneration || !mounted) {
      return _latestSearchResults;
    }

    final labelName = widget.notesStatus == NoteStatus.available
        ? (widget.label?.name ?? currentLabelFilter?.name)
        : null;
    final notes = await NotesService().search(trimmed, widget.notesStatus, labelName);
    if (generation != _searchGeneration || !mounted || !context.mounted) {
      return _latestSearchResults;
    }

    if (notes.isEmpty) {
      _latestSearchResults = [
        Padding(
          padding: Paddings.all(32),
          child: Center(
            child: Text(
              context.l.search_no_results,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ];

      return _latestSearchResults;
    }

    _latestSearchResults = notes
        .map((note) => NoteTile(key: ValueKey('search_${note.id}'), note: note, search: trimmed))
        .toList();

    return _latestSearchResults;
  }

  /// Returns the child of the widget.
  ///
  /// The child is either the [searchButtonPlaceholder] if the [notes] are empty, or the search anchor with the [notes]
  /// to search otherwise.
  Widget child(BuildContext context, List<Note> notes) {
    if (notes.isEmpty) {
      return searchButtonPlaceholder(context);
    }

    return SearchAnchor(
      viewHintText: context.l.search_hint_content,
      searchController: _searchController,
      viewBackgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context, controller) => IconButton(
        onPressed: () => controller.openView(),
        icon: const Icon(Icons.search),
        tooltip: context.l.tooltip_search,
      ),
      suggestionsBuilder: (context, controller) => searchNotes(context, controller.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortMethod = SortMethod.fromPreference();
    final sortAscending = PreferenceKey.sortAscending.preferenceOrDefault;
    final layout = ref.watch(preferencesProvider.select((preferences) => preferences.layout));
    final labelFilter = widget.notesStatus == NoteStatus.available ? (widget.label ?? currentLabelFilter) : null;

    return AppBar(
      title: Text(title(context)),
      actions: [
        IconButton(
          onPressed: () => toggleLayout(layout),
          tooltip: layout == Layout.list ? context.l.tooltip_layout_grid : context.l.tooltip_layout_list,
          icon: Icon(layout == Layout.list ? Icons.grid_view : Icons.view_list),
        ),
        PopupMenuButton<SortMethod>(
          icon: const Icon(Icons.sort),
          tooltip: context.l.tooltip_sort,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: SortMethod.createdDate,
              child: ListTile(
                selected: sortMethod == SortMethod.createdDate,
                leading: const Icon(Symbols.calendar_add_on),
                title: Text(context.l.button_sort_creation_date),
              ),
            ),
            PopupMenuItem(
              value: SortMethod.editedDate,
              child: ListTile(
                selected: sortMethod == SortMethod.editedDate,
                leading: const Icon(Icons.edit_calendar),
                title: Text(context.l.button_sort_edition_date),
              ),
            ),
            PopupMenuItem(
              value: SortMethod.title,
              child: ListTile(
                selected: sortMethod == SortMethod.title,
                leading: const Icon(Icons.sort_by_alpha),
                title: Text(context.l.button_sort_title),
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: SortMethod.ascending,
              child: ListTile(
                title: Text(context.l.button_sort_ascending),
                trailing: Checkbox(
                  value: sortAscending,
                  onChanged: (ascending) => sort(context, ascending: ascending),
                ),
              ),
            ),
          ],
          onSelected: (sortMethod) => sort(context, sortMethod: sortMethod),
        ),
        ref
            .watch(notesProvider(status: widget.notesStatus, label: labelFilter))
            .when(
              data: (notes) => child(context, notes),
              error: (error, stackTrace) => const EmptyPlaceholder(),
              loading: () => searchButtonPlaceholder(context),
            ),
        const Gap(8),
      ],
    );
  }
}
