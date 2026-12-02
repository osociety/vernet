import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Ukrainian counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_uk.arb`, so a value copied from
/// English would pass it and render English inside a Ukrainian UI. This is the net
/// for that.
///
/// Ukrainian keeps protocol tokens, units and product names (Wi-Fi, VLAN, NAS,
/// Mbps, HTTP, Windows PC) in Latin script but writes everything else in
/// Cyrillic, so a value may equal its English source only where the two
/// languages truly use the same text. The list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final ukrainian = _messagesOf('uk');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(ukrainian.keys, equals(english.keys));
  });

  test('Ukrainian differs from English except where the terms are the same',
      () {
    final identical = <String>{
      for (final key in english.keys)
        if (ukrainian[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kUkrainianKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Ukrainian value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Ukrainian. Adding to this list is a
/// decision about copy, not a test fix — prefer giving the key a real Ukrainian
/// value.
const Set<String> kUkrainianKeepsTheEnglish = {
  'deviceDetailPing',
  'deviceTypeNas',
  'deviceTypeWindowsPc',
  'healthReportScoreOf',
  'neighborVlan',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'pingMethodIcmp',
  'portScanChipFtpControl',
  'portScanChipFtpData',
  'portScanChipHttp',
  'portScanChipHttps',
  'portScanChipSsh',
  'scanTabCount',
  'serverCheckerHttpStatus',
  'settingsSectionPing',
  'signalStrengthUnit',
  'speedTestMbps',
  'speedTestMlabTitle',
  'speedTestUnitMbps',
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
