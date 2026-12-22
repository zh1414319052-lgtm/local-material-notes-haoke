import 'package:flutter/material.dart';

import '../../extensions/build_context_extension.dart';
import '../../extensions/iterable_extension.dart';
import '../preference_key.dart';

// ignore_for_file: public_member_api_docs

/// Preferred text format when copying or sharing formatted notes.
enum ShareFormat {
  ask,
  plainText,
  markdown;

  /// Reads the stored [ShareFormat] preference, resetting malformed values to the default.
  factory ShareFormat.fromPreference() {
    final stored = ShareFormat.values.byNameOrNull(PreferenceKey.shareFormat.preference);
    if (stored == null) {
      PreferenceKey.shareFormat.reset();

      return ShareFormat.values.byName(PreferenceKey.shareFormat.defaultValue);
    }

    return stored;
  }

  /// Localized label for this format option.
  String title(BuildContext context) {
    return switch (this) {
      ShareFormat.ask => context.l.share_format_ask,
      ShareFormat.plainText => context.l.share_format_plain_text,
      ShareFormat.markdown => context.l.share_format_markdown,
    };
  }
}
