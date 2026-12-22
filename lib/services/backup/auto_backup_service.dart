import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:saf_util/saf_util.dart';

import '../../common/constants/constants.dart';
import '../../common/files/files_utils.dart';
import '../../common/preferences/preference_key.dart';
import 'backup_service.dart';

/// Service for the automatic backup (export and import) of the database.
///
/// This class is a singleton.
class AutoExportUtils {
  static final AutoExportUtils _singleton = AutoExportUtils._internal();

  /// Default constructor.
  factory AutoExportUtils() => _singleton;

  AutoExportUtils._internal();

  final _safUtil = SafUtil();

  /// Directory where automatic exports are saved.
  late String autoExportDirectory;

  /// Whether the directory selected by the user for the automatic exports is no longer accessible, in which case
  /// they are saved in the default directory.
  bool isAutoExportDirectoryLost = false;

  /// Whether the last automatic export was needed but could not be performed.
  bool autoExportFailed = false;

  Future<void>? _directoryInitialization;
  Future<void>? _initialization;

  /// Ensures the utility is initialized.
  Future<void> ensureInitialized() => _initialization ??= _initialize();

  /// Sets the automatic export directory then performs the automatic export if it is needed.
  ///
  /// The errors are logged here, so that waiting for [directoryInitialized] or [initialized] never throws.
  Future<void> _initialize() async {
    _directoryInitialization = setAutoExportDirectory().onError(_logError);
    await _directoryInitialization;

    await performAutoExportIfNeeded().onError(_logError);
  }

  void _logError(Object exception, StackTrace stackTrace) {
    logger.e(exception.toString(), exception, stackTrace);
  }

  /// Completes when the automatic export directory is set, which tells whether it is [isAutoExportDirectoryLost].
  Future<void> get directoryInitialized async => await _directoryInitialization;

  /// Completes when the utility is initialized, including the automatic export if it was needed.
  Future<void> get initialized async => await _initialization;

  /// Sets the directory where automatic exports are located depending on the user preference and the available
  /// permissions.
  Future<void> setAutoExportDirectory() async {
    isAutoExportDirectoryLost = false;

    final autoExportDirectoryPreference = PreferenceKey.autoExportDirectory.preferenceOrDefault;

    // Set to default if the user didn't choose a directory
    if (autoExportDirectoryPreference.isEmpty) {
      return setAutoExportDirectoryToDefault();
    }

    final autoExportDirectorySaf = await _safUtil.documentFileFromUri(autoExportDirectoryPreference, true);

    // Set to default if the directory doesn't exist
    try {
      if (autoExportDirectorySaf == null || !(await doesDirectoryExist(autoExportDirectorySaf.uri))) {
        logger.w('The automatic export directory selected by the user is no longer accessible, using the default one');
        isAutoExportDirectoryLost = true;

        await setAutoExportDirectoryToDefault();

        return;
      }
    } catch (exception, stackTrace) {
      logger.e(exception.toString(), exception, stackTrace);

      // URIs for SAF used before v1.7.1 are not compatible and need to be discarded
      log("[Auto export] Discarding an URI in the old format for the SAF auto export directory.");
      await PreferenceKey.autoExportDirectory.remove();

      return setAutoExportDirectoryToDefault();
    }

    autoExportDirectory = autoExportDirectorySaf.uri;
  }

  /// Sets the automatic export directory to its default value.
  ///
  /// The default automatic export directory is the downloads directory,
  /// or the application documents directory if it does not exist.
  Future<void> setAutoExportDirectoryToDefault() async {
    autoExportDirectory = await autoExportDirectoryDefault;

    await createDirectory(autoExportDirectory);
  }

  /// The default automatic export directory.
  Future<String> get autoExportDirectoryDefault async {
    final baseDirectory = (await getApplicationDocumentsDirectory()).path;

    return join(baseDirectory, 'backups');
  }

  /// Whether the auto export directory is the default one.
  Future<bool> get isAutoExportDirectoryDefault async {
    return PreferenceKey.autoExportDirectory.preferenceOrDefault.isEmpty;
  }

  /// Checks if an automatic export should be performed.
  ///
  /// An automatic export should be performed if it is enabled and either if no automatic export has been performed yet,
  /// or the time difference between now and the last automatic export is greater than the automatic export frequency
  /// chosen by the user
  bool _shouldPerformAutoExport() {
    final enableAutoExport = PreferenceKey.enableAutoExport.preferenceOrDefault;
    final autoExportFrequency = PreferenceKey.autoExportFrequency.preferenceOrDefault;

    if (!enableAutoExport) {
      return false;
    }

    final lastAutoExportDatePreference = PreferenceKey.lastAutoExportDate.preferenceOrDefault;
    final lastAutoExportDate = DateTime.tryParse(lastAutoExportDatePreference);

    // If the last automatic export date is null, perform the auto first automatic export now
    if (lastAutoExportDate == null) {
      return true;
    }

    final durationSinceLastAutoExport = DateTime.now().difference(lastAutoExportDate);
    final autoExportFrequencyDuration = Duration(days: autoExportFrequency);

    // If no automatic export has been done for longer than the defined automatic export frequency,
    // then perform an automatic export now
    return durationSinceLastAutoExport > autoExportFrequencyDuration;
  }

  /// Performs an automatic export of the database if it is needed.
  Future<void> performAutoExportIfNeeded() async {
    if (!_shouldPerformAutoExport()) {
      return;
    }

    await performAutoExportNow();
  }

  /// Performs an automatic export immediately using the configured directory, encryption, and retention limit.
  ///
  /// Returns `true` when the backup file was written successfully.
  Future<bool> performAutoExportNow() async {
    await directoryInitialized;

    final encrypt = PreferenceKey.autoExportEncryption.preferenceOrDefault;

    var exported = false;
    try {
      final password = encrypt ? await PreferenceKey.autoExportPassword.preferenceOrDefaultSecure : '';
      exported = await ManualBackupService().autoExportAsJson(encrypt, password);
    } catch (exception, stackTrace) {
      logger.e(exception.toString(), exception, stackTrace);
    }

    autoExportFailed = !exported;

    // Only save the date and prune older backups after a successful export
    if (exported) {
      await PreferenceKey.lastAutoExportDate.set(DateTime.now().toIso8601String());
      await _pruneOldAutoExports();
    }

    return exported;
  }

  /// Deletes older `materialnotes_export_*.json` files in [autoExportDirectory] beyond the configured retention limit.
  Future<void> _pruneOldAutoExports() async {
    final maxBackups = PreferenceKey.autoExportMaxBackups.preferenceOrDefault;
    if (maxBackups <= 0) {
      return;
    }

    try {
      final defaultDir = await autoExportDirectoryDefault;
      if (autoExportDirectory == defaultDir) {
        final dir = Directory(autoExportDirectory);
        if (!dir.existsSync()) {
          return;
        }
        final backups = dir.listSync().whereType<File>().where((file) {
          final name = basename(file.path);

          return name.startsWith('materialnotes_export_') && name.endsWith('.json');
        }).toList()..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));

        for (final stale in backups.skip(maxBackups)) {
          await stale.delete();
        }
      } else {
        final entries = await _safUtil.list(autoExportDirectory);
        final backups =
            entries
                .where(
                  (entry) =>
                      !entry.isDir && entry.name.startsWith('materialnotes_export_') && entry.name.endsWith('.json'),
                )
                .toList()
              ..sort((a, b) => b.lastModified.compareTo(a.lastModified));

        for (final stale in backups.skip(maxBackups)) {
          await _safUtil.delete(stale.uri, false);
        }
      }
    } catch (exception, stackTrace) {
      logger.w('Failed to prune old automatic backup files: $exception', exception, stackTrace);
    }
  }
}
