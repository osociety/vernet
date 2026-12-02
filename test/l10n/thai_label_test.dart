import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Thai counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_th.arb`, so a value copied from
/// English would pass it and render English inside a Thai UI. This is the net
/// for that.
///
/// Thai keeps protocol tokens, units and product names (Wi-Fi, VLAN, NAS,
/// Mbps, HTTP, Windows PC) in Latin script but writes everything else in Thai
/// script, so a value may equal its English source only where the two
/// languages truly use the same text. The list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final thai = _messagesOf('th');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(thai.keys, equals(english.keys));
  });

  test('Thai differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (thai[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kThaiKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Thai value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Thai. Adding to this list is a
/// decision about copy, not a test fix — prefer giving the key a real Thai
/// value.
const Set<String> kThaiKeepsTheEnglish = {
  'deviceDetailPing',
  'deviceTypeNas',
  'deviceTypeWindowsPc',
  'neighborVlan',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'pingMethodIcmp',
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
