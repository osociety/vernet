import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../scripts/localise/localise.dart';

void main() {
  group('changedKeys', () {
    test('reports added and edited template keys in template order', () {
      expect(
        changedKeys({
          'first': 'One',
          'second': 'Two'
        }, {
          'second': 'Two',
          'third': 'Three',
          'first': 'One, edited',
        }),
        ['third', 'first'],
      );
    });

    test('ignores a key the template only lost', () {
      expect(
        changedKeys({'gone': 'Gone', 'kept': 'Kept'}, {'kept': 'Kept'}),
        isEmpty,
      );
    });
  });

  group('messagesOf', () {
    test('leaves the @-prefixed metadata out', () {
      expect(
        messagesOf({
          '@@locale': 'en',
          'greeting': 'Hello',
          '@greeting': {'description': 'A greeting'},
        }),
        {'greeting': 'Hello'},
      );
    });
  });

  group('buildDraftEntries', () {
    const english = {'changed': 'New text', 'added': 'Added', 'kept': 'Kept'};
    const changed = ['changed', 'added'];

    test('scaffolds each changed key with English and a review marker', () {
      final entries = buildDraftEntries(
        english: english,
        changed: changed,
        existing: const {},
      );

      expect(entries.keys, ['changed', 'added']);
      expect(entries['changed']!.value, 'New text');
      expect(entries['changed']!.source, 'New text');
      expect(entries['changed']!.needsReview, isTrue);
    });

    test('keeps a translation whose English source has not moved', () {
      final entries = buildDraftEntries(
        english: english,
        changed: changed,
        existing: const {
          'changed': DraftEntry(value: 'Neuer Text', source: 'New text'),
        },
      );

      expect(entries['changed']!.value, 'Neuer Text');
      expect(entries['changed']!.needsReview, isFalse);
    });

    test('resets a translation whose English source changed', () {
      final entries = buildDraftEntries(
        english: english,
        changed: changed,
        existing: const {
          'changed': DraftEntry(value: 'Alter Text', source: 'Old text'),
        },
      );

      expect(entries['changed']!.value, 'New text');
      expect(entries['changed']!.needsReview, isTrue);
    });

    test('drops entries that are no longer part of the delta', () {
      final entries = buildDraftEntries(
        english: english,
        changed: const ['added'],
        existing: const {
          'changed': DraftEntry(value: 'Neuer Text', source: 'New text'),
        },
      );

      expect(entries.keys, ['added']);
    });
  });

  group('draftJson', () {
    const template = {
      'greeting': 'Hello',
      '@greeting': {'description': 'A greeting'},
      'added': 'Added',
      '@added': {
        'description': 'Something new',
        'placeholders': <String, Object>{}
      },
    };

    test('lists the reviewed keys and copies template metadata', () {
      final json = draftJson(
        locale: 'de',
        since: 'v1.0.0',
        entries: const {
          'greeting': DraftEntry(value: 'Hallo', source: 'Hello'),
          'added':
              DraftEntry(value: 'Added', source: 'Added', needsReview: true),
        },
        template: template,
      );

      expect(json['@@locale'], 'de');
      expect(json['@@since'], 'v1.0.0');
      expect(json['@@needsReview'], ['added']);
      expect(json['greeting'], 'Hallo');
      expect(json['@greeting'], containsPair('description', 'A greeting'));
      expect(json['@greeting'], containsPair('source', 'Hello'));
      expect(json['@greeting'], isNot(contains('needsReview')));
      expect(json['@added'], containsPair('needsReview', true));
      expect(json['@added'], containsPair('description', 'Something new'));
    });
  });

  group('writeDraft', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('localise'));
    tearDown(() => root.deleteSync(recursive: true));

    Map<String, dynamic> readJson(String path) =>
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

    test('creates the output directory and writes a readable draft', () {
      final path = writeDraft(
        out: '${root.path}/drafts',
        locale: 'de',
        since: 'v1.0.0',
        entries: const {
          'greeting':
              DraftEntry(value: 'Hello', source: 'Hello', needsReview: true),
        },
        template: const {'greeting': 'Hello'},
      );

      expect(path, endsWith('drafts${Platform.pathSeparator}app_de.arb'));
      expect(File(path).readAsStringSync(), endsWith('}\n'));
      expect(readJson(path)['@@locale'], 'de');
      expect(readDraft(readJson(path))['greeting']!.needsReview, isTrue);
    });

    test('round-trips a translated entry through readDraft', () {
      final path = writeDraft(
        out: root.path,
        locale: 'de',
        since: 'v1.0.0',
        entries: const {
          'greeting': DraftEntry(value: 'Hallo', source: 'Hello'),
        },
        template: const {'greeting': 'Hello'},
      );

      final entry = readDraft(readJson(path))['greeting']!;
      expect(entry.value, 'Hallo');
      expect(entry.source, 'Hello');
      expect(entry.needsReview, isFalse);
    });

    test('removes a draft once nothing is left to review', () {
      final path = writeDraft(
        out: root.path,
        locale: 'de',
        since: 'v1.0.0',
        entries: const {
          'greeting': DraftEntry(value: 'Hallo', source: 'Hello'),
        },
        template: const {'greeting': 'Hello'},
      );

      expect(removeDraft(out: root.path, locale: 'de'), isTrue);
      expect(File(path).existsSync(), isFalse);
      expect(removeDraft(out: root.path, locale: 'de'), isFalse);
    });
  });

  group('shippedLocales', () {
    test('names every locale beside English', () {
      expect(shippedLocales(), contains('de'));
      expect(shippedLocales(), isNot(contains('en')));
    });
  });
}
