import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Simplified Chinese counterpart of `german_label_test.dart`:
/// `arb_parity_test.dart` only checks that a key exists in `app_zh.arb`, so a
/// value copied from English would pass it and render English inside a Chinese
/// UI. This is the net for that.
///
/// Chinese keeps protocol tokens, units and product names (Wi-Fi, VLAN, NAS,
/// Mbps, HTTP) in Latin script, so a value may equal its English source only
/// where the two languages truly use the same text. The list below has to stay
/// exact: a new copy-paste fails, and a translation that lands forces the list
/// to shrink.
void main() {
  final english = _messagesOf('en');
  final chinese = _messagesOf('zh');

  test('the template has messages to compare', () {
    expect(english, isNotEmpty);
    expect(chinese.keys, equals(english.keys));
  });

  test('Chinese differs from English except where the terms are the same', () {
    final identical = <String>{
      for (final key in english.keys)
        if (chinese[key] == english[key]) key,
    };

    expect(
      identical,
      equals(kChineseKeepsTheEnglish),
      reason: 'anything listed only in the first set is an untranslated '
          'Chinese value; anything listed only in the second set has been '
          'translated and should be removed from the allowlist',
    );
  });
}

/// The keys where English is also correct Chinese, by reason.
///
/// Adding to this list is a decision about copy, not a test fix — prefer giving
/// the key a real Chinese value.
const Set<String> kChineseKeepsTheEnglish = {
  // Protocol tokens, units and chips Chinese networking uses as-is.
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
