import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Spanish counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_es.arb`, so a value copied from English
/// would pass it and render English inside a Spanish UI. This is the net for
/// that.
///
/// Spanish keeps protocol tokens, units and product names as English writes
/// them, so a value may equal its English source only where the two languages
/// truly use the same text, and the list below has to stay exact: a new
/// copy-paste fails, and a translation that lands forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final spanish = _messagesOf('es');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(spanish.keys, equals(english.keys));
  });

  test('Spanish differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (spanish[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kSpanishKeepsTheEnglish),
      reason:
          'anything listed only in the first set is an untranslated Spanish '
          'value; anything listed only in the second set has been translated '
          'and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Spanish, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Spanish value.
const Set<String> kSpanishKeepsTheEnglish = {
  // Units, protocol tokens and port numbers networking uses as-is.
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
  'deviceDetailPing',
  'settingsSectionPing',

  // Product and protocol names that keep their English spelling.
  'speedTestMlabTitle',
  'deviceDetailWakeOnLan',

  // Words Spanish writes the same way.
  'valueNo',
  'homeInternet',
  'updatesChannelBeta',
  'scoreChipVulnerabilities',

  // Nothing but a placeholder.
  'scanTabCount',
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
