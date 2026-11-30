import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Russian counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_ru.arb`, so a value copied from English
/// would pass it and render English inside a Russian UI. This is the net for
/// that.
///
/// Russian keeps protocol and product names (Wi-Fi, VLAN, M-Lab, NAS) in Latin
/// script, along with placeholder-only strings and score-chip codes, so a value
/// may equal its English source only where the two languages truly use the same
/// text. The list below has to stay exact: a new copy-paste fails, and a
/// translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final russian = _messagesOf('ru');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(russian.keys, equals(english.keys));
  });

  test('Russian differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (russian[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kRussianKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Russian value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Russian, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Russian value.
const Set<String> kRussianKeepsTheEnglish = {
  // Protocol tokens and service chips Russian networking uses as-is.
  'pingMethodIcmp',
  'portScanChipSsh',
  'portScanChipHttp',
  'portScanChipHttps',
  'neighborVlan',
  'serverCheckerHttpStatus',
  'deviceTypeNas',

  // Product names that stay in Latin script.
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'speedTestMlabTitle',

  // Nothing but placeholders, or score-card codes read as abbreviations.
  'scanTabCount',
  'healthReportScoreOf',
  'scoreChipSecurity',
  'scoreChipHealth',
  'scoreChipReliability',
  'scoreChipSpeed',
  'scoreChipVulnerabilities',
};

/// The message entries of one ARB file, metadata (`@`-prefixed) left out.
Map<String, String> _messagesOf(String locale) {
  final decoded =
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;
  return {
    for (final entry in decoded.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value as String,
  };
}
