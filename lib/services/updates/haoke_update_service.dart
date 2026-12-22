import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/extensions/build_context_extension.dart';
import '../../common/ui/kyoto_palette.dart';
import '../../common/ui/snack_bar_utils.dart';
import '../../providers/notifiers/notifiers.dart';

/// Verified Haoke update metadata returned by the native Ed25519 update client.
class HaokeUpdateOffer {
  /// Creates a verified update offer.
  const HaokeUpdateOffer({
    required this.versionCode,
    required this.versionName,
    required this.notesZh,
    required this.notesEn,
    required this.pageUrl,
  });

  /// Target Android versionCode.
  final int versionCode;

  /// Human-readable version name.
  final String versionName;

  /// Simplified Chinese release notes.
  final String notesZh;

  /// English release notes.
  final String notesEn;

  /// Verified `https://haoke.org/...` release page URL.
  final String pageUrl;

  /// Returns localized release notes matching [locale].
  String localizedNotes(Locale locale) {
    final isZh = locale.languageCode.toLowerCase() == 'zh';
    if (isZh && notesZh.isNotEmpty) {
      return notesZh;
    }
    if (notesEn.isNotEmpty) {
      return notesEn;
    }

    return notesZh;
  }
}

/// Manages Haoke Ed25519 signed update checks, quiet foreground retry policy, and Kyoto Monograph update dialog.
class HaokeUpdateService {
  static final HaokeUpdateService _singleton = HaokeUpdateService._internal();

  /// Singleton accessor.
  factory HaokeUpdateService() => _singleton;

  HaokeUpdateService._internal();

  static const MethodChannel _channel = MethodChannel('com.maelchiotti.localmaterialnotes/updates');

  bool _isDialogOpen = false;
  int _sessionRetryCount = 0;
  Timer? _retryTimer;
  int _generation = 0;

  /// Cancels any pending automatic foreground retry timer (e.g. when going background or entering editor).
  void cancelPendingAutomaticCheck() {
    _generation++;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  /// Triggers a quiet automatic foreground check when settled on the home screen.
  Future<void> checkQuietlyOnHome(BuildContext context) async {
    if (!Platform.isAndroid || _isDialogOpen || lockAppNotifier.value || lockNoteNotifier.value) {
      return;
    }
    final gen = ++_generation;

    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>('checkForUpdates', <String, Object>{
        'manual': false,
      });
      if (gen != _generation || !context.mounted || lockAppNotifier.value || _isDialogOpen) {
        return;
      }
      final status = raw?['status']?.toString() ?? 'error';
      if (status == 'update_available') {
        _sessionRetryCount = 0;
        final offer = _parseOffer(raw!);
        if (offer != null && context.mounted) {
          await _presentOfferDialog(context, offer);
        }
      } else if (status == 'network_error' && _sessionRetryCount < 2) {
        final delay = _sessionRetryCount == 0 ? const Duration(minutes: 1) : const Duration(minutes: 5);
        _sessionRetryCount++;
        _retryTimer?.cancel();
        _retryTimer = Timer(delay, () {
          if (context.mounted) {
            unawaited(checkQuietlyOnHome(context));
          }
        });
      }
    } catch (_) {
      // Automatic foreground checks fail silently without disturbing the user.
    }
  }

  /// Triggers a user-initiated manual update check from Settings -> About.
  Future<void> checkManually(BuildContext context) async {
    if (!Platform.isAndroid) {
      return;
    }

    SnackBarUtils().show(context, text: context.l.update_checking);

    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>('checkForUpdates', <String, Object>{'manual': true});
      if (!context.mounted) {
        return;
      }
      final status = raw?['status']?.toString() ?? 'error';
      if (status == 'update_available') {
        final offer = _parseOffer(raw!);
        if (offer != null) {
          await _presentOfferDialog(context, offer);

          return;
        }
      } else if (status == 'up_to_date') {
        SnackBarUtils().show(context, text: context.l.update_up_to_date);

        return;
      } else if (status == 'busy') {
        return;
      }
      SnackBarUtils().show(context, text: context.l.update_check_failed);
    } catch (_) {
      if (context.mounted) {
        SnackBarUtils().show(context, text: context.l.update_check_failed);
      }
    }
  }

  HaokeUpdateOffer? _parseOffer(Map<Object?, Object?> raw) {
    final versionCode = (raw['versionCode'] as num?)?.toInt() ?? 0;
    final versionName = raw['versionName']?.toString() ?? '';
    final pageUrl = raw['pageUrl']?.toString() ?? '';
    if (versionCode <= 0 || pageUrl.isEmpty) {
      return null;
    }

    return HaokeUpdateOffer(
      versionCode: versionCode,
      versionName: versionName,
      notesZh: raw['notesZh']?.toString() ?? '',
      notesEn: raw['notesEn']?.toString() ?? '',
      pageUrl: pageUrl,
    );
  }

  Future<void> _presentOfferDialog(BuildContext context, HaokeUpdateOffer offer) async {
    if (_isDialogOpen || !context.mounted) {
      return;
    }
    _isDialogOpen = true;
    // Persist acknowledgement synchronously at the actual UI presentation boundary
    unawaited(_channel.invokeMethod<void>('acknowledgeVersion', <String, Object>{'versionCode': offer.versionCode}));

    final palette = KyotoPalette.of(context);
    final locale = Localizations.localeOf(context);
    final notes = offer.localizedNotes(locale);

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dialogContext.l.update_dialog_kicker,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: palette.vermilion,
                  ),
                ),
                const SizedBox(height: 4),
                Text(dialogContext.l.update_available_title(offer.versionName)),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                child: Text(notes.isEmpty ? dialogContext.l.update_available_default_notes : notes),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  unawaited(
                    _channel.invokeMethod<void>('ignoreVersion', <String, Object>{'versionCode': offer.versionCode}),
                  );
                  Navigator.of(dialogContext).pop();
                },
                child: Text(dialogContext.l.update_action_ignore),
              ),
              TextButton(
                onPressed: () {
                  unawaited(
                    _channel.invokeMethod<void>('snoozeVersion', <String, Object>{'versionCode': offer.versionCode}),
                  );
                  Navigator.of(dialogContext).pop();
                },
                child: Text(dialogContext.l.update_action_later),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  final uri = Uri.tryParse(offer.pageUrl);
                  if (uri != null) {
                    try {
                      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
                      if (!ok && context.mounted) {
                        SnackBarUtils().show(context, text: context.l.snack_bar_open_link_failed);
                      }
                    } catch (_) {
                      if (context.mounted) {
                        SnackBarUtils().show(context, text: context.l.snack_bar_open_link_failed);
                      }
                    }
                  }
                },
                child: Text(dialogContext.l.update_action_download),
              ),
            ],
          );
        },
      );
    } finally {
      _isDialogOpen = false;
    }
  }
}
