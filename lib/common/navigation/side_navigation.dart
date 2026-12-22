import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../models/label/label.dart';
import '../../navigation/navigation_routes.dart';
import '../../providers/labels/labels_navigation/labels_navigation_provider.dart';
import '../extensions/build_context_extension.dart';
import '../preferences/preference_key.dart';
import '../ui/kyoto_palette.dart';
import '../widgets/asset.dart';

/// Side navigation drawer styled in Kyoto Monograph Washi & Sumi-Ink.
class SideNavigation extends ConsumerStatefulWidget {
  /// Default constructor.
  const SideNavigation({super.key});

  @override
  ConsumerState<SideNavigation> createState() => _SideNavigationState();
}

class _SideNavigationState extends ConsumerState<SideNavigation> {
  /// Index of the currently selected drawer destination.
  late int index;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    setIndex();
  }

  /// Sets the index of the navigation drawer.
  void setIndex() {
    final route = ModalRoute.of(context)?.settings.name;

    assert(route != null, 'Missing current route while navigating');
    route!;

    final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;

    if (enableLabels) {
      final labels = ref.read(labelsNavigationProvider).value ?? [];

      if (route == NavigationRoute.notes.name) {
        index = 0;
      } else if (route == NavigationRoute.labels.name) {
        index = labels.length + 1;
      } else if (route == NavigationRoute.archives.name) {
        index = labels.length + 2;
      } else if (route == NavigationRoute.bin.name) {
        index = labels.length + 3;
      } else if (route == NavigationRoute.settings.name) {
        index = labels.length + 4;
      } else if (labels.isNotEmpty) {
        labels.forEachIndexed((i, label) {
          if (route == NavigationRoute.getLabelRouteName(label)) {
            index = i + 1;
          }
        });
      } else {
        throw Exception('Unknown route when setting the side navigation index: $route');
      }
    } else {
      if (route == NavigationRoute.notes.name) {
        index = 0;
      } else if (route == NavigationRoute.archives.name) {
        index = 1;
      } else if (route == NavigationRoute.bin.name) {
        index = 2;
      } else if (route == NavigationRoute.settings.name) {
        index = 3;
      }
    }
  }

  /// Navigates to the route corresponding to the [newIndex].
  void navigate(int newIndex) {
    Navigator.pop(context);

    if (index == newIndex) {
      return;
    }

    final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;

    if (enableLabels) {
      final labels = ref.read(labelsNavigationProvider).value ?? [];

      if (newIndex == 0) {
        context.goNamed(NavigationRoute.notes.name);
      } else if (newIndex == labels.length + 1) {
        context.goNamed(NavigationRoute.labels.name);
      } else if (newIndex == labels.length + 2) {
        context.goNamed(NavigationRoute.archives.name);
      } else if (newIndex == labels.length + 3) {
        context.goNamed(NavigationRoute.bin.name);
      } else if (newIndex == labels.length + 4) {
        context.goNamed(NavigationRoute.settings.name);
      } else if (labels.isNotEmpty) {
        labels.forEachIndexed((i, label) {
          if (newIndex == i + 1) {
            context.goNamed(NavigationRoute.getLabelRouteName(label));
          }
        });
      } else {
        throw Exception('Unknown new side navigation index: $newIndex');
      }
    } else {
      switch (newIndex) {
        case 0:
          context.goNamed(NavigationRoute.notes.name);
        case 1:
          context.goNamed(NavigationRoute.archives.name);
        case 2:
          context.goNamed(NavigationRoute.bin.name);
        case 3:
          context.goNamed(NavigationRoute.settings.name);
        default:
          throw Exception('Unknown new side navigation index: $newIndex');
      }
    }

    setState(() {
      index = newIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = KyotoPalette.of(context);
    final enableLabels = PreferenceKey.enableLabels.preferenceOrDefault;
    List<Label> labels = [];
    if (enableLabels) {
      labels = ref.watch(labelsNavigationProvider).value ?? [];
    }

    return NavigationDrawer(
      onDestinationSelected: navigate,
      selectedIndex: index,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 14),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.asset(Asset.icon.path, width: 44, height: 44, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l.app_name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: palette.inkPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l.kyoto_drawer_subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(indent: 20, endIndent: 20, color: palette.hairline),
        const SizedBox(height: 6),
        NavigationDrawerDestination(
          icon: const Icon(Icons.description_outlined),
          selectedIcon: const Icon(Icons.description_rounded),
          label: Text(context.l.navigation_notes),
        ),
        Divider(indent: 20, endIndent: 20, color: palette.hairline),
        if (enableLabels) ...[
          for (final label in labels)
            NavigationDrawerDestination(
              icon: Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(color: label.color, shape: BoxShape.circle),
              ),
              selectedIcon: Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.symmetric(horizontal: 5.5),
                decoration: BoxDecoration(
                  color: label.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.indigo, width: 1.5),
                ),
              ),
              label: Expanded(child: Text(label.name, maxLines: 2, overflow: TextOverflow.ellipsis)),
            ),
          NavigationDrawerDestination(
            icon: const Icon(Symbols.auto_label),
            selectedIcon: VariedIcon.varied(Symbols.auto_label, fill: 1.0),
            label: Text(context.l.navigation_manage_labels_destination),
          ),
          Divider(indent: 20, endIndent: 20, color: palette.hairline),
        ],
        NavigationDrawerDestination(
          icon: const Icon(Icons.archive_outlined),
          selectedIcon: const Icon(Icons.archive_rounded),
          label: Text(context.l.navigation_archives),
        ),
        NavigationDrawerDestination(
          icon: const Icon(Icons.delete_outline_rounded),
          selectedIcon: const Icon(Icons.delete_rounded),
          label: Text(context.l.navigation_bin),
        ),
        Divider(indent: 20, endIndent: 20, color: palette.hairline),
        NavigationDrawerDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings_rounded),
          label: Text(context.l.navigation_settings),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
