import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Snap Store keeps one metadata set per snap, so on Linux the desktop
/// entry is the only text the shell shows in the user's language (issue #619).
/// Nothing compiles it, so a locale key that goes missing, names a language the
/// app no longer ships, or drifts from the reviewed Play listing would ship
/// silently. `desktop-file-validate` covers the spec checks on the Ubuntu CI
/// leg; this covers the copy and the relationships between files that tool
/// cannot see.
void main() {
  late Map<String, String> entries;
  late Set<String> uiLocales;

  setUpAll(() {
    entries = parseDesktopEntry(
      File('snap/gui/vernet.desktop').readAsLinesSync(),
    );
    uiLocales = shippedUiLocales();
  });

  test('the launcher keys are the ones snapd renders', () {
    expect(entries['Type'], 'Application');
    expect(entries['Name'], 'Vernet');
    expect(entries['Exec'], 'vernet');
    expect(entries['Terminal'], 'false');
    expect(entries['Categories'], endsWith(';'));
    expect(entries['Comment'], isNotEmpty);
    expect(entries['GenericName'], isNotEmpty);
    expect(entries['Icon'], isNotEmpty);
  });

  test('Vernet is not localized as a name', () {
    expect(
      entries.keys.where((key) => key.startsWith('Name[')),
      isEmpty,
      reason:
          'The app name is a proper noun and reads the same in every locale',
    );
  });

  test('every shipped UI locale translates both labels', () {
    for (final code in uiLocales) {
      for (final key in const ['GenericName', 'Comment']) {
        final localized = entries['$key[$code]'];
        expect(
          localized,
          isNotNull,
          reason: '$code ships in lib/l10n but the launcher has no $key',
        );
        expect(
          localized,
          isNot(entries[key]),
          reason: '$key[$code] is still the English source',
        );
      }
    }
  });

  test('no locale key names a language the app does not ship', () {
    final localized = entries.keys.where((key) => key.contains('[')).toList();
    expect(localized, isNotEmpty);

    for (final key in localized) {
      final match = RegExp(r'^(.+)\[([^\]]+)\]$').firstMatch(key);
      expect(match, isNotNull, reason: '$key is not a key[locale] form');
      expect(
        const ['GenericName', 'Comment'],
        contains(match!.group(1)),
        reason: '$key localizes a key the launcher does not read per language',
      );
      expect(
        uiLocales,
        contains(match.group(2)),
        reason: '$key names ${match.group(2)}, which lib/l10n does not ship; a '
            'desktop entry falls back to English for it instead',
      );
    }
  });

  test('the localized comment is the reviewed Play listing line', () {
    final listing = playShortDescriptions();
    expect(listing, isNotEmpty);

    listing.forEach((code, texts) {
      expect(
        texts,
        hasLength(1),
        reason: 'The Play listings for $code disagree on the tagline',
      );
      expect(
        entries['Comment[$code]'],
        texts.single,
        reason:
            'Comment[$code] has drifted from the short description the Play '
            'listing publishes',
      );
    });
  });

  test('values carry no stray whitespace', () {
    for (final entry in entries.entries) {
      expect(entry.value, entry.value.trim(), reason: entry.key);
      expect(entry.value, isNotEmpty, reason: entry.key);
    }
  });
}

/// Reads a single-group desktop entry into key/value pairs, rejecting anything
/// `desktop-file-validate` would refuse before a locale key is even considered.
Map<String, String> parseDesktopEntry(List<String> lines) {
  final entries = <String, String>{};
  var inGroup = false;

  for (final line in lines) {
    if (line.trim().isEmpty || line.startsWith('#')) continue;

    if (line.startsWith('[')) {
      expect(inGroup, isFalse, reason: 'unexpected group $line');
      expect(line, '[Desktop Entry]');
      inGroup = true;
      continue;
    }

    expect(inGroup, isTrue, reason: 'key outside a group: $line');
    final separator = line.indexOf('=');
    expect(separator, greaterThan(0), reason: 'no key=value in: $line');
    final key = line.substring(0, separator);
    expect(entries.containsKey(key), isFalse, reason: 'duplicate key $key');
    entries[key] = line.substring(separator + 1);
  }

  expect(entries, isNotEmpty);
  return entries;
}

/// Locale codes the app ships, taken from the ARBs so the launcher follows the
/// UI automatically when a locale is added or dropped.
Set<String> shippedUiLocales() {
  final codes = Directory('lib/l10n')
      .listSync()
      .whereType<File>()
      .map((file) => file.uri.pathSegments.last)
      .map((name) => RegExp(r'^app_([a-z]{2,3})\.arb$').firstMatch(name))
      .whereType<RegExpMatch>()
      .map((match) => match.group(1)!)
      .where((code) => code != 'en')
      .toSet();
  expect(codes, isNotEmpty);
  return codes;
}

/// Each Play locale's short description, keyed by the app's base language. The
/// store directory carries the region (`cs-CZ`, `iw-IL`), while the launcher key
/// carries the language the ARB ships (`cs`, `he`).
Map<String, Set<String>> playShortDescriptions() {
  final descriptions = <String, Set<String>>{};

  for (final directory in Directory('android/fastlane/metadata/android')
      .listSync()
      .whereType<Directory>()) {
    final file = File(
      '${directory.path}${Platform.pathSeparator}short_description.txt',
    );
    if (!file.existsSync()) continue;

    final text = file.readAsStringSync().trim();
    if (text.isEmpty) continue;

    var code =
        directory.path.split(Platform.pathSeparator).last.split('-').first;
    if (code == 'iw') code = 'he';
    if (code == 'en') continue;

    descriptions.putIfAbsent(code, () => <String>{}).add(text);
  }

  return descriptions;
}
