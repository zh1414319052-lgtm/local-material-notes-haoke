part of '../note.dart';

/// Rich text note.
@JsonSerializable()
@Collection()
class RichTextNote extends Note {
  /// Empty content in fleather data representation.
  static const _emptyContent = '[{"insert":"\\n"}]';

  /// The content of the note, as rich text in the fleather representation.
  @JsonKey(defaultValue: _emptyContent)
  String content;

  /// A note with rich text content.
  RichTextNote({
    required super.archived,
    required super.deleted,
    required super.pinned,
    super.locked,
    required super.createdTime,
    required super.editedTime,
    super.deletedTime,
    required super.title,
    super.type = NoteType.richText,
    required this.content,
  });

  /// Rich text note with empty title and content.
  factory RichTextNote.empty() => RichTextNote(
    archived: false,
    deleted: false,
    pinned: false,
    createdTime: DateTime.now(),
    editedTime: DateTime.now(),
    title: '',
    content: _emptyContent,
  );

  /// Rich text note with the provided [content].
  factory RichTextNote.content(String content) => RichTextNote(
    archived: false,
    deleted: false,
    pinned: false,
    createdTime: DateTime.now(),
    editedTime: DateTime.now(),
    title: '',
    content: content,
  );

  /// Rich text note from [json] data.
  factory RichTextNote.fromJson(Map<String, dynamic> json) => _$RichTextNoteFromJson(json);

  /// Rich text note from [json] data, decrypted with [encrypter].
  factory RichTextNote.fromJsonEncrypted(Map<String, dynamic> json, Encrypter encrypter) {
    final decryptedContent = EncryptionUtils().decryptText(encrypter, (json['content'] as String?) ?? '');

    return _$RichTextNoteFromJson(json)
      ..title = EncryptionUtils().decryptText(encrypter, (json['title'] as String?) ?? '')
      ..content = decryptedContent.isEmpty ? _emptyContent : decryptedContent;
  }

  /// Rich text note to JSON.
  @override
  Map<String, dynamic> toJson() => _$RichTextNoteToJson(this);

  @override
  Note encrypted(Encrypter encrypter) => this
    ..title = EncryptionUtils().encryptText(encrypter, title)
    ..content = EncryptionUtils().encryptText(encrypter, content);

  /// Returns whether [contentAsJson] is valid fleather data.
  ///
  /// If the content is encrypted, [encrypter] must be provided.
  static bool isFleatherData(dynamic contentAsJson, [Encrypter? encrypter]) {
    if (contentAsJson is! String || contentAsJson.isEmpty) {
      return false;
    }

    try {
      final decodedString = encrypter != null ? EncryptionUtils().decryptText(encrypter, contentAsJson) : contentAsJson;
      final content = jsonDecode(decodedString);
      ParchmentDocument.fromJson(content);
    } catch (_) {
      return false;
    }

    return true;
  }

  /// Document containing the fleather content representation.
  ///
  /// If the [content] can't be decoded, returns a document with the raw [content] as plain text,
  /// so that it is still shown and never lost.
  @ignore
  ParchmentDocument get document {
    try {
      return ParchmentDocument.fromJson(jsonDecode(content) as List);
    } catch (exception, stackTrace) {
      // The exception itself is not logged, since it can contain a part of the content of the note
      logger.e(
        'Failed to decode the content of a rich text note (${exception.runtimeType}), showing it as plain text',
        null,
        stackTrace,
      );

      return ParchmentDocument.fromJson([
        {'insert': '$content\n'},
      ]);
    }
  }

  @ignore
  @override
  String get contentAsText => document.toPlainText();

  @ignore
  @override
  String get contentAsMarkdown => parchmentMarkdownCodec.encode(document);

  @ignore
  @JsonKey(includeFromJson: false, includeToJson: false)
  String? _cachedContentPreviewSource;

  @ignore
  @JsonKey(includeFromJson: false, includeToJson: false)
  String? _cachedContentPreview;

  @ignore
  @override
  String get contentPreview {
    if (_cachedContentPreviewSource == content && _cachedContentPreview != null) {
      return _cachedContentPreview!;
    }

    final buffer = StringBuffer();

    for (final child in document.root.children) {
      final operations = child.toDelta().toList();

      for (var i = 0; i < operations.length; i++) {
        final operation = operations[i];

        // Skip horizontal rules
        if (operation.data is Map &&
            (operation.data as Map).containsKey('_type') &&
            (operation.data as Map)['_type'] == 'hr') {
          continue;
        }

        final nextOperation = i == operations.length - 1 ? null : operations[i + 1];

        final checklist =
            nextOperation != null &&
            nextOperation.attributes != null &&
            nextOperation.attributes!.containsKey('block') &&
            nextOperation.attributes!['block'] == 'cl';

        if (checklist) {
          final checked = nextOperation.attributes!.containsKey('checked');
          buffer.write('${checked ? '✅' : '⬜'} ${operation.value}');
        } else {
          buffer.write(operation.value.toString());
        }
      }
    }

    final preview = buffer.toString().trim();
    _cachedContentPreviewSource = content;
    _cachedContentPreview = preview;

    return preview;
  }

  @ignore
  @override
  bool get isContentEmpty => content == _emptyContent;
}
