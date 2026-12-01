import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Slovak counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_sk.arb`, so a value copied from
/// English would pass it and render English inside a Slovak UI. This is the net
/// for that.
///
/// Like the other Latin-script locales, Slovak keeps protocol tokens, units
/// and product names (Wi-Fi, VLAN, NAS, Mbps, HTTP, Windows PC) in Latin
/// script, so a value may equal its English source only where the two
/// languages truly use the same text. The list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final slovak = _messagesOf('sk');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(slovak.keys, equals(english.keys));
  });

  test('Slovak differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (slovak[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kSlovakKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Slovak value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Slovak. Adding to this list is a
/// decision about copy, not a test fix — prefer giving the key a real Slovak
/// value.
const Set<String> kSlovakKeepsTheEnglish = {
  'deviceDetailPing',
  'deviceDetailPortNumber',
  'deviceTypeNas',
  'deviceTypeServer',
  'deviceTypeWindowsPc',
  'healthReportScoreOf',
  'homeInternet',
  'homeWifiRouter',
  'neighborPortClipboard',
  'neighborVlan',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'pingMethodIcmp',
  'pingSummaryMax',
  'pingSummaryMin',
  'portScanChipHttp',
  'portScanChipHttps',
  'portScanChipSsh',
  'scanTabCount',
  'scoreSpeedServerAt',
  'securitySeverityInfo',
  'serverCheckerHttpStatus',
  'serverCheckerLatencyMs',
  'serverCheckerTcpPort',
  'settingsSectionPing',
  'signalStrengthUnit',
  'speedTestMbps',
  'speedTestMlabTitle',
  'speedTestServerAt',
  'speedTestUnitMbps',
  'updatesChannelBeta',
  'wakeOnLanPortLabel',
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
