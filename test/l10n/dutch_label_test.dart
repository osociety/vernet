import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Dutch counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_nl.arb`, so a value copied from
/// English would pass it and render English inside a Dutch UI. This is the net
/// for that.
///
/// Like the other Latin-script locales, Dutch keeps protocol tokens, units
/// and product names (Wi-Fi, VLAN, NAS, Mbps, HTTP, Windows PC) in Latin
/// script, so a value may equal its English source only where the two
/// languages truly use the same text. The list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final dutch = _messagesOf('nl');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(dutch.keys, equals(english.keys));
  });

  test('Dutch differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (dutch[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kDutchKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Dutch value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Dutch. Adding to this list is a
/// decision about copy, not a test fix — prefer giving the key a real Dutch
/// value.
const Set<String> kDutchKeepsTheEnglish = {
  'deviceDetailGateway',
  'deviceDetailPing',
  'deviceDetailWakeOnLan',
  'deviceMakeRouterGateway',
  'deviceTypeCamera',
  'deviceTypeNas',
  'deviceTypePrinter',
  'deviceTypeServer',
  'deviceTypeWindowsPc',
  'healthReportInfoTitle',
  'healthReportScoreOf',
  'homeDownload',
  'homeGateway',
  'homeInternet',
  'homeUpload',
  'navHome',
  'navWakeOnLan',
  'neighborVlan',
  'netDetailInterface',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'pingMethodIcmp',
  'pingSummaryMax',
  'pingSummaryMin',
  'portDescDns',
  'portDescFtp',
  'portDescIpp',
  'portDescRdp',
  'portDescSsh',
  'portDescVnc',
  'portScanChipFtpControl',
  'portScanChipFtpData',
  'portScanChipHttp',
  'portScanChipHttps',
  'portScanChipSsh',
  'scanHistoryScansLabel',
  'scanHistoryStatusColumn',
  'scanTabCount',
  'scoreFactorsInfo',
  'scoreSpeedServerAt',
  'securitySeverityInfo',
  'serverCheckerHttpStatus',
  'serverCheckerLatencyMs',
  'serverCheckerUptime',
  'serverCheckerUptimeNone',
  'settingsSectionPing',
  'signalStrengthUnit',
  'speedTestMbps',
  'speedTestMetricDownload',
  'speedTestMetricUpload',
  'speedTestMlabTitle',
  'speedTestServerAt',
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
