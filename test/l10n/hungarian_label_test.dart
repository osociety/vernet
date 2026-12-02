import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Hungarian counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_hu.arb`, so a value copied from
/// English would pass it and render English inside a Hungarian UI. This is the net
/// for that.
///
/// Like the other Latin-script locales, Hungarian keeps protocol tokens, units
/// and product names (Wi-Fi, VLAN, NAS, Mbps, HTTP, Windows PC) in Latin
/// script, so a value may equal its English source only where the two
/// languages truly use the same text. The list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final hungarian = _messagesOf('hu');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(hungarian.keys, equals(english.keys));
  });

  test('Hungarian differs from English except where the terms are the same',
      () {
    final identical = <String>{
      for (final key in english.keys)
        if (hungarian[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kHungarianKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Hungarian value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Hungarian. Adding to this list is a
/// decision about copy, not a test fix — prefer giving the key a real Hungarian
/// value.
const Set<String> kHungarianKeepsTheEnglish = {
  'deviceDetailPing',
  'deviceDetailWakeOnLan',
  'deviceTypeNas',
  'deviceTypeWindowsPc',
  'healthReportScoreOf',
  'homeInternet',
  'homeWifiRouter',
  'monthShort1',
  'monthShort11',
  'monthShort12',
  'monthShort2',
  'monthShort8',
  'navWakeOnLan',
  'neighborPortClipboard',
  'neighborSwitchPort',
  'neighborVlan',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'pingMethodIcmp',
  'portScanChipHttp',
  'portScanChipHttps',
  'portScanChipSsh',
  'scanTabCount',
  'serverCheckerHttpStatus',
  'serverCheckerLatencyMs',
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
