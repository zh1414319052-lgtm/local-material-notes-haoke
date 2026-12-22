import 'dart:ui';

/// Preference value indicating that the application should follow the system primary language.
const systemLocalePreferenceValue = 'system';

/// Resolves the application locale strictly from the first entry in [systemLocales].
///
/// Only the primary system locale's language subtag is inspected:
/// - Any `zh` variant (`zh`, `zh-CN`, `zh-SG`, `zh-Hans`, `zh-Hant`, `zh-HK`, `zh-TW`, `zh-MO`) maps to
///   Simplified Chinese (`zh`).
/// - `en` and any non-`zh` / non-`en` language (or an empty list) maps to English (`en`).
Locale resolvePrimarySystemLocale(List<Locale> systemLocales) {
  if (systemLocales.isEmpty) {
    return const Locale('en');
  }

  final primarySubtag = _extractLanguageSubtag(systemLocales.first.languageCode);
  if (primarySubtag == 'zh') {
    return const Locale('zh');
  }

  return const Locale('en');
}

/// Resolves the active application locale from [preferenceValue] and [systemLocales].
///
/// When [preferenceValue] is empty or [systemLocalePreferenceValue], [resolvePrimarySystemLocale] is used.
Locale resolveAppLocale({required String preferenceValue, required List<Locale> systemLocales}) {
  final normalized = preferenceValue.trim();
  if (normalized.isEmpty || normalized == systemLocalePreferenceValue) {
    return resolvePrimarySystemLocale(systemLocales);
  }

  return parseLocaleTag(normalized) ?? resolvePrimarySystemLocale(systemLocales);
}

/// Returns the device's primary locale from [systemLocales], falling back to parsing [platformLocaleName].
Locale parseDeviceLocale(List<Locale> systemLocales, String platformLocaleName) {
  if (systemLocales.isNotEmpty) {
    return systemLocales.first;
  }

  return parseLocaleTag(platformLocaleName) ?? const Locale('en');
}

/// Parses a BCP-47 or POSIX locale tag (such as `zh-CN`, `zh_Hant`, `zh-Hant-TW`, or `en_US`) into a [Locale].
Locale? parseLocaleTag(String tag) {
  final parts = tag.trim().split(RegExp('[-_]')).where((part) => part.isNotEmpty).toList();
  if (parts.isEmpty) {
    return null;
  }

  final languageCode = parts.first.toLowerCase();
  String? scriptCode;
  String? countryCode;

  if (parts.length == 2) {
    if (parts[1].length == 4) {
      scriptCode = '${parts[1][0].toUpperCase()}${parts[1].substring(1).toLowerCase()}';
    } else {
      countryCode = parts[1].toUpperCase();
    }
  } else if (parts.length >= 3) {
    scriptCode = '${parts[1][0].toUpperCase()}${parts[1].substring(1).toLowerCase()}';
    countryCode = parts[2].toUpperCase();
  }

  return Locale.fromSubtags(languageCode: languageCode, scriptCode: scriptCode, countryCode: countryCode);
}

String _extractLanguageSubtag(String rawTag) {
  final trimmed = rawTag.trim().toLowerCase();
  if (trimmed.isEmpty) {
    return '';
  }

  return trimmed.split(RegExp('[-_]')).first;
}
