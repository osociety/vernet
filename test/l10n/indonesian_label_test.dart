import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Indonesian counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_id.arb`, so a value copied from English
/// would pass it and render English inside an Indonesian UI. This is the net for
/// that.
///
/// Indonesian borrows many English networking and product terms (internet,
/// gateway, Wi-Fi, ping, port, server, beta, router), keeps units, protocol
/// tokens and CLI commands in their original form, so a value may equal its
/// English source only where the two languages truly use the same text. The
/// list below has to stay exact: a new copy-paste fails, and a translation that
/// lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final indonesian = _messagesOf('id');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(indonesian.keys, equals(english.keys));
  });

  test('Indonesian differs from English except where the terms are the same',
      () {
    final identical = <String>{
      for (final key in english.keys)
        if (indonesian[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kIndonesianKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Indonesian value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Indonesian, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Indonesian value.
const Set<String> kIndonesianKeepsTheEnglish = {
  // Units, protocol tokens and service chips Indonesian networking uses as-is.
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

  // Literal switch CLI commands.
  'neighborCliHint',

  // Product and protocol names that stay in Latin script.
  'navWakeOnLan',
  'deviceDetailWakeOnLan',
  'speedTestMlabTitle',
  'updatesChannelBeta',

  // Nothing but placeholders, or labels read as codes.
  'scanTabCount',
  'healthReportScoreOf',
  'scoreSpeedServerAt',

  // English loanwords Indonesian uses unchanged.
  'scanHistoryStatusColumn',
  'homeInternet',
  'homeGateway',
  'homeAccessPoint',
  'netInterfaceWifi',
  'netInterfaceWifiNamed',
  'settingsSectionPing',
  'deviceDetailPing',
  'deviceDetailGateway',
  'securitySeverityInfo',
  'healthReportInfoTitle',
  'scoreFactorsInfo',
  'deviceTypeServer',
  'deviceTypePrinter',
  'deviceMakeRouterGateway',
  'subnetCalcSubnetMask',
  'pingSummaryMin',
  'speedTestServerAt',

  // "Port" short labels Indonesian networking uses as-is.
  'neighborPortClipboard',
  'deviceDetailPortNumber',

  // Month abbreviations that are identical in Indonesian.
  'monthShort1',
  'monthShort2',
  'monthShort3',
  'monthShort4',
  'monthShort6',
  'monthShort7',
  'monthShort9',
  'monthShort11',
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
