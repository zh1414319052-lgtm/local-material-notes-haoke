import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
import '../../../ui/kyoto_palette.dart';
import '../../../widgets/notes/note_tile.dart';
import '../../../widgets/placeholders/empty_placeholder.dart';

/// Notes list, archive, and bin editorial masthead app bar (Kyoto Monograph Style H).
class NotesAppBar extends ConsumerStatefulWidget implements PreferredSizeWidget {
  /// Default constructor.
  const NotesAppBar({super.key, required this.notesStatus, this.label});

  /// Whether the current page is the notes list, archive, or bin.
  final NoteStatus notesStatus;

  /// The label used to filter the notes.
  final Label? label;

  bool get _isHomeMasthead => notesStatus == NoteStatus.available && label == null;

  @override
  Size get preferredSize => Size.fromHeight(_isHomeMasthead ? 74.0 : 56.0);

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

  String _title(BuildContext context) {
    switch (widget.notesStatus) {
      case NoteStatus.available:
        return widget.label?.name ?? context.l.navigation_notes;
      case NoteStatus.archived:
        return context.l.navigation_archives;
      case NoteStatus.deleted:
        return context.l.navigation_bin;
    }
  }

  String _formattedToday(BuildContext context) {
    final now = DateTime.now();
    final locale = Localizations.localeOf(context);
    final isZh = locale.languageCode.toLowerCase() == 'zh';
    if (isZh) {
      const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

      return '${now.month}月${now.day}日 · ${weekdays[now.weekday - 1]}';
    }

    return DateFormat('MMM d · E', locale.toLanguageTag()).format(now);
  }

  Widget _searchButtonPlaceholder(BuildContext context, KyotoPalette palette) {
    return IconButton(
      onPressed: null,
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.search_rounded, size: 22, color: palette.inkMuted),
      tooltip: context.l.tooltip_search,
    );
  }

  void _toggleLayout(Layout currentLayout) {
    final newLayout = currentLayout == Layout.list ? Layout.grid : Layout.list;
    PreferenceKey.layout.set(newLayout.name);
    ref.read(preferencesProvider.notifier).update(WatchedPreferences(layout: newLayout));
  }

  void _sort(BuildContext context, {SortMethod? sortMethod, bool? ascending}) {
    if (sortMethod == SortMethod.ascending) {
      final oldAscendingPreference = PreferenceKey.sortAscending.preferenceOrDefault;
      PreferenceKey.sortAscending.set(!oldAscendingPreference);
    } else if (sortMethod != null) {
      final oldSortMethod = SortMethod.fromPreference();
      PreferenceKey.sortMethod.set(sortMethod.name);
      if (sortMethod == SortMethod.title) {
        PreferenceKey.sortAscending.set(true);
      } else if (!oldSortMethod.onDate && sortMethod.onDate) {
        PreferenceKey.sortAscending.set(false);
      }
    } else if (ascending != null) {
      PreferenceKey.sortAscending.set(ascending);
      Navigator.pop(context);
    }

    ref.read(notesProvider(status: widget.notesStatus, label: currentLabelFilter).notifier).sort();
  }

  Future<List<Widget>> _searchNotes(BuildContext context, String? search) async {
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
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: KyotoPalette.of(context).inkMuted),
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

  Widget _searchAction(BuildContext context, List<Note> notes, KyotoPalette palette) {
    if (notes.isEmpty) {
      return _searchButtonPlaceholder(context, palette);
    }

    return SearchAnchor(
      viewHintText: context.l.search_hint_content,
      searchController: _searchController,
      viewBackgroundColor: palette.canvas,
      builder: (context, controller) => IconButton(
        onPressed: () => controller.openView(),
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.search_rounded, size: 22, color: palette.inkPrimary),
        tooltip: context.l.tooltip_search,
      ),
      suggestionsBuilder: (context, controller) => _searchNotes(context, controller.text),
    );
  }

  Widget _buildActions(BuildContext context, AsyncValue<List<Note>> notesAsync, KyotoPalette palette) {
    final sortMethod = SortMethod.fromPreference();
    final sortAscending = PreferenceKey.sortAscending.preferenceOrDefault;
    final layout = ref.watch(preferencesProvider.select((preferences) => preferences.layout));

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: () => _toggleLayout(layout),
          visualDensity: VisualDensity.compact,
          tooltip: layout == Layout.list ? context.l.tooltip_layout_grid : context.l.tooltip_layout_list,
          icon: Icon(
            layout == Layout.list ? Icons.grid_view_rounded : Icons.view_list_rounded,
            size: 21,
            color: palette.inkSecondary,
          ),
        ),
        PopupMenuButton<SortMethod>(
          icon: Icon(Icons.sort_rounded, size: 22, color: palette.inkSecondary),
          padding: EdgeInsets.zero,
          tooltip: context.l.tooltip_sort,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: SortMethod.createdDate,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                selected: sortMethod == SortMethod.createdDate,
                leading: const Icon(Symbols.calendar_add_on, size: 20),
                title: Text(context.l.button_sort_creation_date),
              ),
            ),
            PopupMenuItem(
              value: SortMethod.editedDate,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                selected: sortMethod == SortMethod.editedDate,
                leading: const Icon(Icons.edit_calendar, size: 20),
                title: Text(context.l.button_sort_edition_date),
              ),
            ),
            PopupMenuItem(
              value: SortMethod.title,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                selected: sortMethod == SortMethod.title,
                leading: const Icon(Icons.sort_by_alpha, size: 20),
                title: Text(context.l.button_sort_title),
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: SortMethod.ascending,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(context.l.button_sort_ascending),
                trailing: Checkbox(
                  value: sortAscending,
                  onChanged: (ascending) => _sort(context, ascending: ascending),
                ),
              ),
            ),
          ],
          onSelected: (sortMethod) => _sort(context, sortMethod: sortMethod),
        ),
        notesAsync.when(
          data: (notes) => _searchAction(context, notes, palette),
          error: (error, stackTrace) => const EmptyPlaceholder(),
          loading: () => _searchButtonPlaceholder(context, palette),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);
    final labelFilter = widget.notesStatus == NoteStatus.available ? (widget.label ?? currentLabelFilter) : null;
    final notesAsync = ref.watch(notesProvider(status: widget.notesStatus, label: labelFilter));
    final noteCount = notesAsync.value?.length ?? 0;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: palette.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: palette.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: palette.isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Material(
        color: palette.canvas,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 2, 18, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 42,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34,
                        height: 36,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          alignment: AlignmentDirectional.centerStart,
                          icon: Icon(Icons.menu_rounded, size: 22, color: palette.inkPrimary),
                          tooltip: context.fl.openAppDrawerTooltip,
                          onPressed: () => Scaffold.maybeOf(context)?.openDrawer(),
                        ),
                      ),
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                _title(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: widget._isHomeMasthead ? 22 : 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: widget._isHomeMasthead ? 1.0 : 0.3,
                                  color: palette.inkPrimary,
                                ),
                              ),
                            ),
                            if (widget._isHomeMasthead) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 18,
                                height: 18,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  border: Border.all(color: palette.vermilion, width: 1.4),
                                  borderRadius: BorderRadius.circular(3.2),
                                ),
                                child: Text(
                                  context.l.kyoto_seal_mark,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                    color: palette.vermilion,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Spacer(),
                      _buildActions(context, notesAsync, palette),
                    ],
                  ),
                ),
                if (widget._isHomeMasthead)
                  Padding(
                    padding: const EdgeInsets.only(top: 0, bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l.kyoto_masthead_subtitle(noteCount),
                          style: TextStyle(fontSize: 11, color: palette.inkMuted, letterSpacing: 0.2),
                        ),
                        Text(
                          _formattedToday(context),
                          style: TextStyle(fontSize: 11, color: palette.inkMuted, letterSpacing: 0.2),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 6),
                Container(height: 1.5, color: palette.mastheadRule),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
