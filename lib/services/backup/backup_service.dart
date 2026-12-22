import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dart_helper_utils/dart_helper_utils.dart';
import 'package:flutter/material.dart';
import 'package:sanitize_filename/sanitize_filename.dart';

import '../../common/constants/constants.dart';
import '../../common/enums/mime_type.dart';
import '../../common/extensions/build_context_extension.dart';
import '../../common/extensions/date_time_extensions.dart';
import '../../common/extensions/iterable_extension.dart';
import '../../common/files/encryption_utils.dart';
import '../../common/files/files_utils.dart';
import '../../common/preferences/preference_key.dart';
import '../../common/preferences/preferences_wrapper.dart';
import '../../common/system_utils.dart';
import '../../common/ui/snack_bar_utils.dart';
import '../../models/label/label.dart';
import '../../models/note/note.dart';
import '../../models/note/types/note_type.dart';
import '../../pages/settings/dialogs/auto_export_password_dialog.dart';
import '../labels/labels_service.dart';
import '../notes/notes_service.dart';
import 'auto_backup_service.dart';

/// Service for the manual backup (export and import) of the database.
class ManualBackupService {
  final _notesService = NotesService();
  final _labelsService = LabelsService();

  /// Returns the file name of the export file depending of the current date and time and its [extension].
  String _exportFileName(String extension) {
    final timestamp = DateTime.timestamp().filename;

    return 'materialnotes_export_$timestamp.$extension';
  }

  /// Imports all the notes from a JSON file picked by the user and returns whether the import was successful.
  Future<bool> import(BuildContext context) async {
    final importedFile = await selectAndReadFile(MimeType.json.value);

    if (importedFile == null) {
      return false;
    }

    final Object? decodedJson;
    try {
      decodedJson = jsonDecode(utf8.decode(importedFile));
    } catch (exception, stackTrace) {
      logger.e(exception.toString(), exception, stackTrace);

      if (context.mounted) {
        SnackBarUtils().show(context, text: context.l.snack_bar_import_invalid_file);
      }

      return false;
    }

    // If the imported JSON is not a map (e.g. a legacy pre-v1 list of notes), reject it cleanly
    if (decodedJson is! Map<String, dynamic>) {
      logger.w('The imported JSON file does not use a supported backup format');

      if (context.mounted) {
        SnackBarUtils().show(context, text: context.l.snack_bar_import_invalid_file);
      }

      return false;
    }

    final importedJson = decodedJson;

    if (!context.mounted) {
      return false;
    }

    // Import the labels and the notes
    final labelsAsJson = (importedJson['labels'] as List?) ?? [];
    final labels = labelsAsJson.map((labelAsJson) => Label.fromJson(labelAsJson)).toList();
    final notesAsJson = importedJson.getList<dynamic>("notes");
    final encrypted = importedJson.tryGetBool("encrypted") ?? false;
    final encryptionParameters = importedJson['encryption'];
    final importedNotes = await _importNotes(context, notesAsJson, encrypted, encryptionParameters, labels);
    if (!importedNotes) {
      return false;
    }

    await _importPreferences(importedJson);

    return true;
  }

  Future<bool> _importNotes(
    BuildContext context,
    List<dynamic> notesAsJson,
    bool encrypted,
    Object? encryptionParameters,
    List<Label> labels,
  ) async {
    List<Note> notes = [];

    for (final noteAsJson in notesAsJson) {
      _fixStatus(noteAsJson);
    }

    if (encrypted && context.mounted) {
      final password = await showAdaptiveDialog<String>(
        context: context,
        useRootNavigator: false,
        builder: (context) => AutoExportPasswordDialog(
          title: context.l.settings_import,
          description: context.l.dialog_import_encryption_password_description,
          validateStrength: false,
        ),
      );

      if (password == null) {
        return false;
      }

      try {
        final encrypter = await EncryptionUtils().forImport(password, encryptionParameters);

        for (final noteAsJsonEncrypted in notesAsJson) {
          final noteType = NoteType.values.byNameOrNull(noteAsJsonEncrypted['type']);

          // If the note type is null, it's an export from before v2.0.0 when only rich text notes were available
          if (noteType == null) {
            if (RichTextNote.isFleatherData(noteAsJsonEncrypted['content'], encrypter)) {
              notes.add(RichTextNote.fromJsonEncrypted(noteAsJsonEncrypted, encrypter));
            } else {
              logger.w(
                'Imported an encrypted note without a type as a plain text note because its content is not fleather data',
              );
              notes.add(PlainTextNote.fromJsonEncrypted(noteAsJsonEncrypted, encrypter));
            }
          } else {
            switch (noteType) {
              case NoteType.plainText:
                notes.add(PlainTextNote.fromJsonEncrypted(noteAsJsonEncrypted, encrypter));
              case NoteType.markdown:
                notes.add(MarkdownNote.fromJsonEncrypted(noteAsJsonEncrypted, encrypter));
              case NoteType.richText:
                notes.add(RichTextNote.fromJsonEncrypted(noteAsJsonEncrypted, encrypter));
              case NoteType.checklist:
                notes.add(ChecklistNote.fromJsonEncrypted(noteAsJsonEncrypted, encrypter));
            }
          }
        }
      } catch (exception, stackTrace) {
        logger.e(exception.toString(), exception, stackTrace);

        if (context.mounted) {
          SnackBarUtils().show(context, text: context.l.dialog_import_encryption_password_error);
        }

        return false;
      }
    } else {
      for (final noteAsJson in notesAsJson) {
        final noteType = NoteType.values.byNameOrNull(noteAsJson['type']);

        // If the note type is null, it's an export from before v2.0.0 when only rich text notes were available
        if (noteType == null) {
          _addRichTextNote(
            noteAsJson,
            notes,
            'Imported a note without a type as a plain text note because its content is not fleather data',
          );
        } else {
          switch (noteType) {
            case NoteType.plainText:
              notes.add(PlainTextNote.fromJson(noteAsJson));
            case NoteType.markdown:
              notes.add(MarkdownNote.fromJson(noteAsJson));
            case NoteType.richText:
              _addRichTextNote(
                noteAsJson,
                notes,
                'Imported a rich text note as a plain text note because its content is not fleather data',
              );
            case NoteType.checklist:
              notes.add(ChecklistNote.fromJson(noteAsJson));
          }
        }
      }
    }

    // Link the notes to their labels only if the file contains labels
    final notesLabelsNames = [
      for (final noteAsJson in notesAsJson)
        labels.isEmpty ? <String>[] : ((noteAsJson['labels'] as List?) ?? []).cast<String>(),
    ];

    // Add the labels, the notes and their links to the database at once
    await _notesService.import(labels, notes, notesLabelsNames);

    return true;
  }

  /// Unarchives the note of [noteAsJson] if it is also deleted, which can only happen if the file was edited by hand.
  void _fixStatus(dynamic noteAsJson) {
    if (noteAsJson['archived'] == true && noteAsJson['deleted'] == true) {
      logger.w('Imported a note that was both archived and deleted as only deleted');

      noteAsJson['archived'] = false;
    }
  }

  void _addRichTextNote(dynamic noteAsJson, List<Note> notes, String warningMessage) {
    if (RichTextNote.isFleatherData(noteAsJson['content'] as String)) {
      notes.add(RichTextNote.fromJson(noteAsJson));
    } else {
      logger.w(warningMessage);

      notes.add(PlainTextNote.fromJson(noteAsJson));
    }
  }

  /// Restores the preferences of the [importedJson].
  ///
  /// The preferences that don't exist, are not backed up or have a value of the wrong type are skipped.
  Future<void> _importPreferences(Map<String, dynamic> importedJson) async {
    final preferencesAndValues = importedJson['preferences'];

    if (preferencesAndValues == null) {
      return;
    }

    if (preferencesAndValues is! Map<String, dynamic>) {
      logger.w('While restoring the preferences from JSON, the preferences are not a map');

      return;
    }

    for (final MapEntry(key: preference, :value) in preferencesAndValues.entries) {
      final preferenceKey = PreferenceKey.values.byNameOrNull(preference);

      if (preferenceKey == null) {
        logger.w("While restoring the preferences from JSON, the preference '$preference' doesn't exist");

        continue;
      }

      if (!preferenceKey.backup) {
        continue;
      }

      final restoredValue = preferenceKey.parse(value);

      if (restoredValue == null) {
        logger.w("While restoring the preferences from JSON, the value of the preference '$preference' is invalid");

        continue;
      }

      await preferenceKey.set(restoredValue);
    }
  }

  /// Exports notes in a JSON file with [fileName] in [directory].
  ///
  /// When [label] is provided, only notes belonging to [label] and that label definition are included.
  Future<bool> _exportAsJson({
    required bool encrypt,
    required String? password,
    required String directory,
    required String fileName,
    Label? label,
  }) async {
    // Never write the notes in plain text when the encryption was requested
    if (encrypt && (password == null || password.isEmpty)) {
      logger.w('The export was not performed because the encryption was enabled without a password');

      return false;
    }

    final version = SystemUtils().appVersion;
    final buildNumber = SystemUtils().buildNumber;

    var notes = await _notesService.getAll();
    if (label != null) {
      notes = notes.where((note) => note.labels.any((noteLabel) => noteLabel.name == label.name)).toList();
    }

    Map<String, Object>? encryptionParameters;
    if (encrypt) {
      final exportEncryption = await EncryptionUtils().forExport(password!);
      encryptionParameters = exportEncryption.parameters;
      notes = notes.map((note) => note.encrypted(exportEncryption.encrypter)).toList();
    }

    final labels = label != null ? [label] : await _labelsService.getAll();

    final preferences = label != null ? <String, dynamic>{} : PreferencesWrapper().toJson();

    final exportData = {
      'version': version,
      'build_number': buildNumber,
      'encrypted': encrypt,
      'encryption': ?encryptionParameters,
      'notes': notes,
      'labels': labels,
      'preferences': preferences,
    };
    final exportDataAsJson = utf8.encode(jsonEncode(exportData));

    return await writeFile(
      directory: directory,
      fileName: fileName,
      mimeType: MimeType.json.value,
      data: exportDataAsJson,
    );
  }

  /// Automatically exports all the notes in a JSON file.
  ///
  /// If [encrypt] is enabled, the title and the content of the notes is encrypted with the [password].
  Future<bool> autoExportAsJson(bool encrypt, String password) async {
    return await _exportAsJson(
      encrypt: encrypt,
      password: password,
      directory: AutoExportUtils().autoExportDirectory,
      fileName: _exportFileName(MimeType.json.extension),
    );
  }

  /// Manually exports notes in a JSON file, optionally filtered by [label].
  ///
  /// First asks the user to pick a directory where to save the export file.
  Future<bool> manuallyExportAsJson({required bool encrypt, String? password, Label? label}) async {
    final exportDirectory = await selectDirectory();

    if (exportDirectory == null) {
      return false;
    }

    return await _exportAsJson(
      encrypt: encrypt,
      password: password,
      directory: exportDirectory,
      fileName: _exportFileName(MimeType.json.extension),
      label: label,
    );
  }

  /// Exports notes separately in Markdown files stored in a ZIP archive, optionally filtered by [label].
  ///
  /// First asks the user to pick a directory where to save the export file.
  Future<bool> exportAsMarkdown({Label? label}) async {
    final exportDirectory = await selectDirectory();

    if (exportDirectory == null) {
      return false;
    }

    var notes = await _notesService.getAll();
    if (label != null) {
      notes = notes.where((note) => note.labels.any((noteLabel) => noteLabel.name == label.name)).toList();
    }

    final archive = Archive();

    for (final note in notes) {
      final markdown = '${note.labelsAsMarkdown}\n\n${note.contentAsMarkdown}';
      final bytes = utf8.encode(markdown);

      final filenameWithoutExtension = '${note.title} (${note.createdTime.filename})'.trim();
      final filenameWithoutExtensionSanitized = sanitizeFilename(filenameWithoutExtension);

      final folder = note.status.title;

      final filename = '$folder/$filenameWithoutExtensionSanitized.${MimeType.markdown.extension}';

      archive.addFile(ArchiveFile(filename, bytes.length, bytes));
    }

    final encodedArchive = ZipEncoder().encode(archive);

    return await writeFile(
      directory: exportDirectory,
      fileName: _exportFileName(MimeType.zip.extension),
      mimeType: MimeType.zip.value,
      data: Uint8List.fromList(encodedArchive),
    );
  }

  /// Exports notes separately as plain text (`.txt`) files stored in a ZIP archive, optionally filtered by [label].
  ///
  /// First asks the user to pick a directory where to save the export file.
  Future<bool> exportAsPlainText({Label? label}) async {
    final exportDirectory = await selectDirectory();

    if (exportDirectory == null) {
      return false;
    }

    var notes = await _notesService.getAll();
    if (label != null) {
      notes = notes.where((note) => note.labels.any((noteLabel) => noteLabel.name == label.name)).toList();
    }

    final archive = Archive();

    for (final note in notes) {
      final titleHeader = note.isTitleEmpty ? '' : '${note.title}\n\n';
      final labelsLine = note.labelsNamesVisibleSorted.isEmpty
          ? ''
          : '[${note.labelsNamesVisibleSorted.join(', ')}]\n\n';
      final plainText = '$titleHeader$labelsLine${note.contentAsText}';
      final bytes = utf8.encode(plainText);

      final filenameWithoutExtension = '${note.title} (${note.createdTime.filename})'.trim();
      final filenameWithoutExtensionSanitized = sanitizeFilename(filenameWithoutExtension);

      final folder = note.status.title;

      final filename = '$folder/$filenameWithoutExtensionSanitized.${MimeType.plainText.extension}';

      archive.addFile(ArchiveFile(filename, bytes.length, bytes));
    }

    final encodedArchive = ZipEncoder().encode(archive);

    return await writeFile(
      directory: exportDirectory,
      fileName: _exportFileName(MimeType.zip.extension),
      mimeType: MimeType.zip.value,
      data: Uint8List.fromList(encodedArchive),
    );
  }
}
