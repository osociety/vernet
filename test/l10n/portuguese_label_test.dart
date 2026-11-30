import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Brazilian Portuguese counterpart of `german_label_test.dart`:
/// `arb_parity_test.dart` only checks that a key exists in `app_pt.arb`, so a
/// value copied from English would pass it and render English inside a
/// Portuguese UI. This is the net for that.
///
/// Portuguese keeps units, protocol tokens, CLI commands and product names in
/// their original form, and uses several English loanwords that are standard in
/// Brazilian networking copy, so a value may equal its English source only where
/// that is truly correct. The list below has to stay exact: a new copy-paste
/// fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final portuguese = _messagesOf('pt');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(portuguese.keys, equals(english.keys));
  });

  test('Portuguese differs from English except where the terms are the same',
      () {
    final identical = <String>{
      for (final key in english.keys)
        if (portuguese[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kPortugueseKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Portuguese value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Portuguese, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Portuguese value.
const Set<String> kPortugueseKeepsTheEnglish = {
  // Units, protocol tokens and service chips Portuguese networking uses as-is.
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

  // Nothing but placeholders, or abbreviations read as codes.
  'scanTabCount',
  'healthReportScoreOf',
  'scoreChipVulnerabilities',

  // English loanwords that are standard in Brazilian networking copy.
  'scanHistoryStatusColumn',
  'settingsSectionPing',
  'deviceDetailPing',
  'homeInternet',
  'homeGateway',
  'deviceDetailGateway',
  'homeDownload',
  'homeUpload',
  'speedTestMetricDownload',
  'speedTestMetricUpload',
  'netDetailInterface',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'updatesChannelBeta',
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
