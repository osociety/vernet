import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Hindi counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_hi.arb`, so a value copied from English
/// would pass it and render English inside a Hindi UI. This is the net for that.
///
/// Hindi keeps protocol tokens, units, CLI commands and product names in Latin
/// script, so a value may equal its English source only where the two languages
/// truly use the same text, and the list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final hindi = _messagesOf('hi');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(hindi.keys, equals(english.keys));
  });

  test('Hindi differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (hindi[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kHindiKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated Hindi '
          'value; anything listed only in the second set has been translated '
          'and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Hindi, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Hindi value.
const Set<String> kHindiKeepsTheEnglish = {
  // Units, protocol tokens and platform names Hindi networking uses as-is.
  'pingMethodIcmp',
  'signalStrengthUnit',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'portScanChipSsh',
  'portScanChipHttp',
  'portScanChipHttps',
  'neighborVlan',
  'speedTestMbps',
  'speedTestUnitMbps',
  'serverCheckerLatencyMs',
  'serverCheckerHttpStatus',
  'healthReportScoreOf',
  'deviceTypeNas',
  'deviceTypeWindowsPc',

  // A literal switch CLI command; only the word around it could change.
  'neighborCliHint',

  // Product and protocol names that stay in Latin script.
  'speedTestMlabTitle',
  'deviceDetailWakeOnLan',

  // Nothing but placeholders, or score-card abbreviations read as codes.
  'scanTabCount',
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
