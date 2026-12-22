import 'dart:ui';

import 'package:intl/intl.dart' as intl;

/// Extends the [Locale] class with some utilities functions.
extension LocaleExtension on Locale {
  /// Returns the text direction (RTL or LTR) according to this locale.
  TextDirection get textDirection {
    return intl.Bidi.isRtlLanguage(languageCode) ? TextDirection.rtl : TextDirection.ltr;
  }
}
