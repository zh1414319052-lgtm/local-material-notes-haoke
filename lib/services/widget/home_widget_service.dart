import 'dart:convert';

import 'package:flutter/services.dart';

import '../../models/note/note.dart';

/// Synchronizes recent notes to Android home-screen App Widgets and handles widget launch actions.
class HomeWidgetService {
  static final HomeWidgetService _singleton = HomeWidgetService._internal();

  /// Returns the shared [HomeWidgetService] instance.
  factory HomeWidgetService() => _singleton;

  HomeWidgetService._internal();

  static const MethodChannel _channel = MethodChannel('com.maelchiotti.localmaterialnotes/widgets');
  static const int _maxWidgetNotes = 4;

  /// Syncs up to four top available notes to Android home-screen widgets.
  ///
  /// Protected notes ([Note.requiresAuthentication]) never expose their content preview to the widget store.
  Future<void> syncAvailableNotes(List<Note> notes) async {
    final payload = [
      for (final note in notes.take(_maxWidgetNotes))
        <String, Object>{
          'id': note.id,
          'title': note.title,
          'preview': note.requiresAuthentication ? '' : note.contentPreview.replaceAll('\n', ' '),
          'locked': note.requiresAuthentication,
          'pinned': note.pinned,
        },
    ];

    try {
      await _channel.invokeMethod<void>('syncNotes', <String, Object>{'notesJson': jsonEncode(payload)});
    } on MissingPluginException {
      // Ignore on unsupported platforms or non-Android test environments
    } catch (_) {
      // Never disrupt normal note editing if a launcher rejects a widget broadcast
    }
  }

  /// Registers [onAction] for incoming widget tap actions and processes any pending cold-start action.
  Future<void> attachActionHandler(void Function(Map<String, String?> action) onAction) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is Map) {
        final raw = call.arguments as Map;
        onAction(<String, String?>{
          'action': raw['action'] as String?,
          'noteType': raw['noteType'] as String?,
          'noteId': raw['noteId'] as String?,
        });
      }
    });

    try {
      final pending = await _channel.invokeMethod<Object?>('consumePendingAction');
      if (pending is Map) {
        onAction(<String, String?>{
          'action': pending['action'] as String?,
          'noteType': pending['noteType'] as String?,
          'noteId': pending['noteId'] as String?,
        });
      }
    } on MissingPluginException {
      // Ignore on non-Android platforms
    } catch (_) {
      // Ignore transient platform channel errors on startup
    }
  }
}
