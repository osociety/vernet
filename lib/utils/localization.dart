import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:vernet/l10n/app_localizations.dart';

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Locale-aware rendering for numbers a user reads: speeds, latencies, packet
/// loss, uptime.
///
/// Only the decimal mark changes with [localeName]; the units, spacing and
/// digit count belong to the surrounding string. Thousands are deliberately
/// not grouped: grouping would also rewrite the value in English, so a ping
/// total of 1500 ms would read `1,500` where it read `1500` before.
///
/// Machine-facing values — IP addresses, CIDR notation, MAC addresses,
/// database columns, JSON and logs — must never pass through here, or a German
/// device would show `192.168.1.5` as `192,168,1,5`.
String formatDecimal(
  String localeName,
  num value, {
  int fractionDigits = 1,
}) =>
    _decimalFormat(localeName, fractionDigits, fractionDigits).format(value);

/// [formatDecimal] for a value whose precision varies, keeping at least
/// [minFractionDigits] and at most [maxFractionDigits] decimals.
String formatDecimalRange(
  String localeName,
  num value, {
  required int minFractionDigits,
  required int maxFractionDigits,
}) =>
    _decimalFormat(localeName, minFractionDigits, maxFractionDigits)
        .format(value);

final _decimalFormats = <String, NumberFormat>{};

/// Cached because the speed-test cards format inside animation builders, which
/// run once per frame.
NumberFormat _decimalFormat(String localeName, int min, int max) =>
    _decimalFormats.putIfAbsent('$localeName|$min|$max', () {
      final pattern = max == 0 ? '0' : '0.${'0' * min}${'#' * (max - min)}';
      return NumberFormat(pattern, localeName);
    });

/// Names each language calls itself, keyed by the BCP 47 tag gen-l10n emits for
/// the ARB file. Endonyms stay untranslated so a user who has the wrong language
/// active can still find their own.
const Map<String, String> kLanguageNames = {
  'en': 'English',
  'es': 'Español',
  'de': 'Deutsch',
  'hi': 'हिन्दी',
  'pt': 'Português (Brasil)',
  'fr': 'Français',
  'id': 'Bahasa Indonesia',
  'ru': 'Русский',
  'zh': '简体中文',
  'ja': '日本語',
  'ar': 'العربية',
  'bn': 'বাংলা',
  'mr': 'मराठी',
  'ur': 'اردو',
  'it': 'Italiano',
  'nl': 'Nederlands',
  'pl': 'Polski',
  'tr': 'Türkçe',
  'vi': 'Tiếng Việt',
  'ko': '한국어',
  'th': 'ไทย',
  'uk': 'Українська',
  'cs': 'Čeština',
  'da': 'Dansk',
  'fi': 'Suomi',
  'he': 'עברית',
  'hu': 'Magyar',
  'no': 'Norsk',
  'ro': 'Română',
  'sk': 'Slovenčina',
  'sv': 'Svenska',
};

String languageName(Locale locale) =>
    kLanguageNames[locale.toLanguageTag()] ?? locale.toLanguageTag();
