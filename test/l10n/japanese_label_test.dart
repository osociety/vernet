import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Japanese counterpart of `german_label_test.dart`: `arb_parity_test.dart`
/// only checks that a key exists in `app_ja.arb`, so a value copied from English
/// would pass it and render English inside a Japanese UI. This is the net for
/// that.
///
/// Japanese keeps protocol tokens, units and product names (Wi-Fi, VLAN, NAS,
/// Mbps, HTTP, Windows PC) in Latin script, so a value may equal its English
/// source only where the two languages truly use the same text. The list below
/// has to stay exact: a new copy-paste fails, and a translation that lands
/// forces the list to shrink.
void main() {
  final english = _messagesOf('en');
  final japanese = _messagesOf('ja');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(japanese.keys, equals(english.keys));
  });

  test('Japanese differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (japanese[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kJapaneseKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Japanese value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Japanese, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Japanese value.
const Set<String> kJapaneseKeepsTheEnglish = {
  // Protocol tokens, units and service chips Japanese networking uses as-is.
  'pingMethodIcmp',
  'signalStrengthUnit',
  'settingsSectionPing',
  'deviceDetailPing',
  'neighborVlan',
  'speedTestMbps',
  'speedTestUnitMbps',
  'serverCheckerHttpStatus',
  'deviceTypeNas',

  // Product names that stay in Latin script.
  'netInterfaceWifi',
  'deviceTypeWindowsPc',

  // Nothing but placeholders.
  'healthReportScoreOf',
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
