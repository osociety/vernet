import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The French counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_fr.arb`, so a value copied from English
/// would pass it and render English inside a French UI. This is the net for that.
///
/// French shares many words with English (interface, ping, stable, excellent),
/// keeps units, protocol tokens, CLI commands and product names in their
/// original form, so a value may equal its English source only where the two
/// languages truly use the same text. The list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final french = _messagesOf('fr');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(french.keys, equals(english.keys));
  });

  test('French differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (french[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kFrenchKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated French '
          'value; anything listed only in the second set has been translated '
          'and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct French, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real French value.
const Set<String> kFrenchKeepsTheEnglish = {
  // Units, protocol tokens and service chips French networking uses as-is.
  'pingMethodIcmp',
  'signalStrengthUnit',
  'portScanChipSsh',
  'portScanChipHttp',
  'portScanChipHttps',
  'neighborVlan',
  'speedTestMbps',
  'speedTestUnitMbps',
  'serverCheckerLatencyMs',
  'serverCheckerHttpStatus',
  'deviceTypeNas',

  // A literal switch CLI command; only the word around it could change.
  'neighborCliHint',

  // Product and protocol names that stay in Latin script.
  'navWakeOnLan',
  'deviceDetailWakeOnLan',
  'speedTestMlabTitle',

  // Nothing but placeholders, or score-card abbreviations read as codes.
  'scanTabCount',
  'healthReportScoreOf',
  'scoreChipVulnerabilities',

  // Words identical in both languages.
  'signalExcellent',
  'speedRatingExcellent',
  'healthReportGradeA',
  'homeInternet',
  'netDetailInterface',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'settingsSectionPing',
  'deviceDetailPing',
  'deviceDetailActions',
  'securitySeverityInfo',
  'scorePointsUnit',
  'updatesChannelStable',

  // "Port" and "logiciel" short labels French networking uses as-is.
  'neighborPortClipboard',
  'deviceDetailPortNumber',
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
