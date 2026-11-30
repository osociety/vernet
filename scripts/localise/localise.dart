// Generates per-locale translation drafts for the app's ARB strings.
//
//     dart run scripts/localise/localise.dart [--since <git-ref>] [--out <dir>]
//
// Adding an English string already blocks CI: `test/l10n/arb_parity_test.dart`
// fails until every locale carries the key, and the label gates
// (`german_label_test.dart`, `hindi_label_test.dart`, `spanish_label_test.dart`)
// fail a value copied from English. This script makes the translation
// that follows a fill-in-the-blanks job instead of a hunt through that diff.
//
// It diffs `lib/l10n/app_en.arb` against the template at a git ref — the latest
// release tag unless `--since` names another — and writes, for every locale
// besides English, a draft holding only the added or changed keys. Each entry
// carries the English it was translated from and a `needsReview` marker while
// its value is still that English placeholder. A draft is only the current
// delta: a translation typed into an existing draft survives a rerun as long as
// its English source did not move, and everything else is regenerated or
// removed. Translations are merged into the locale ARB, not left in the draft.
//
// Drafts are scratch files under `lib/l10n/drafts/`. gen-l10n and the parity
// tests read only the ARB files beside them, and the directory is gitignored, so
// a draft can never ship. The decision and the locale policy they serve live in
// `docs/adr/0001-translation-generation-workflow.md`, and
// `.github/workflows/localise.yml` runs this script on demand and attaches the
// drafts as a workflow artifact.

import 'dart:convert';
import 'dart:io';

/// The template every shipped locale is measured against.
const String templatePath = 'lib/l10n/app_en.arb';

/// Directory holding `app_<locale>.arb`; English is the template there.
const String localeDirectory = 'lib/l10n';

/// Where drafts are written unless `--out` says otherwise.
const String draftDirectory = 'lib/l10n/drafts';

/// The locale code in `app_<code>.arb`, matched on the file name alone so the
/// platform's path separator does not matter.
final RegExp _localeArbName = RegExp(r'^app_([a-zA-Z-]+)\.arb$');

/// A failure the user can fix, reported without a stack trace.
class LocaliseError implements Exception {
  LocaliseError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One reviewable translation in a draft. [value] is what the translator sees:
/// English while [needsReview] is set, then their translation. [source] is the
/// English the value was translated from, so a template edit invalidates a
/// translation made against the previous wording.
class DraftEntry {
  const DraftEntry(
      {required this.value, this.source, this.needsReview = false});

  final String value;
  final String? source;
  final bool needsReview;
}

/// Parses an ARB file, treating unreadable JSON as a user-fixable error.
Map<String, dynamic> readArbFile(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw LocaliseError('missing $path');
  }
  try {
    return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  } on FormatException catch (error) {
    throw LocaliseError('$path is not valid JSON: ${error.message}');
  }
}

/// The message entries of [arb], with `@`-prefixed metadata left out.
Map<String, String> messagesOf(Map<String, dynamic> arb) => {
      for (final entry in arb.entries)
        if (!entry.key.startsWith('@')) entry.key: entry.value as String,
    };

/// The template keys whose English is new or edited between [baseline] and
/// [current], in the template's order. Removed keys are not reported: parity
/// already fails on them in every locale.
List<String> changedKeys(
        Map<String, String> baseline, Map<String, String> current) =>
    [
      for (final entry in current.entries)
        if (baseline[entry.key] != entry.value) entry.key,
    ];

/// Locale codes with a shipped ARB file, English excluded and sorted.
List<String> shippedLocales() {
  final locales = <String>[];
  for (final entity in Directory(localeDirectory).listSync()) {
    if (entity is! File) continue;
    final locale =
        _localeArbName.firstMatch(entity.uri.pathSegments.last)?.group(1);
    if (locale != null && locale != 'en') locales.add(locale);
  }
  locales.sort();
  return locales;
}

/// Builds one locale's draft from the keys that need work, keeping a value that
/// was already translated when its English source has not moved. A translation
/// whose source English changed is reset to the new English, because it cannot
/// be trusted for wording it was never checked against.
Map<String, DraftEntry> buildDraftEntries({
  required Map<String, String> english,
  required List<String> changed,
  required Map<String, DraftEntry> existing,
}) {
  final changedSet = changed.toSet();
  final drafts = <String, DraftEntry>{};
  for (final entry in english.entries) {
    if (!changedSet.contains(entry.key)) continue;
    final text = entry.value;
    final previous = existing[entry.key];
    if (previous == null || previous.source != text) {
      drafts[entry.key] =
          DraftEntry(value: text, source: text, needsReview: true);
      continue;
    }
    drafts[entry.key] = DraftEntry(
      value: previous.value,
      source: text,
      needsReview: previous.value == text,
    );
  }
  return drafts;
}

/// The draft file body for [locale]. Metadata from the template is copied so
/// the translator keeps the placeholder and context the English carries.
Map<String, dynamic> draftJson({
  required String locale,
  required String since,
  required Map<String, DraftEntry> entries,
  required Map<String, dynamic> template,
}) {
  final json = <String, dynamic>{
    '@@locale': locale,
    '@@since': since,
    '@@needsReview': [
      for (final entry in entries.entries)
        if (entry.value.needsReview) entry.key,
    ],
  };
  for (final entry in entries.entries) {
    json[entry.key] = entry.value.value;
    final metadata = template['@${entry.key}'];
    json['@${entry.key}'] = <String, dynamic>{
      if (metadata is Map<String, dynamic>) ...metadata,
      'source': entry.value.source ?? template[entry.key],
      if (entry.value.needsReview) 'needsReview': true,
    };
  }
  return json;
}

/// Reads a draft this script wrote. A value with no recorded source is treated
/// as untranslated on the next run: there is no English to check it against.
Map<String, DraftEntry> readDraft(Map<String, dynamic> json) {
  final entries = <String, DraftEntry>{};
  for (final entry in json.entries) {
    if (entry.key.startsWith('@')) continue;
    final metadata = json['@${entry.key}'];
    final source = metadata is Map<String, dynamic> ? metadata['source'] : null;
    entries[entry.key] = DraftEntry(
      value: entry.value as String,
      source: source is String ? source : null,
      needsReview:
          metadata is Map<String, dynamic> && metadata['needsReview'] == true,
    );
  }
  return entries;
}

/// Writes one locale's draft and returns its path.
String writeDraft({
  required String out,
  required String locale,
  required String since,
  required Map<String, DraftEntry> entries,
  required Map<String, dynamic> template,
}) {
  Directory(out).createSync(recursive: true);
  final file = File('$out/app_$locale.arb');
  final json = draftJson(
    locale: locale,
    since: since,
    entries: entries,
    template: template,
  );
  file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(json)}\n');
  return file.path;
}

/// Deletes one locale's draft when every entry has been merged. Returns whether
/// a file was there to remove.
bool removeDraft({required String out, required String locale}) {
  final file = File('$out/app_$locale.arb');
  if (!file.existsSync()) return false;
  file.deleteSync();
  return true;
}

/// The latest reachable release tag, or a [LocaliseError] when there is none.
String latestReleaseTag() {
  final result = Process.runSync('git', ['describe', '--tags', '--abbrev=0']);
  final tag = (result.stdout as String).trim();
  if (result.exitCode != 0 || tag.isEmpty) {
    throw LocaliseError(
      'no release tag found; pass --since <git-ref> to name a baseline',
    );
  }
  return tag;
}

/// The template's messages at [ref]. A ref from before the template existed
/// compares as an empty file, so every current key counts as new.
Map<String, String> baselineMessages(String ref) {
  final commit = Process.runSync(
    'git',
    ['rev-parse', '--verify', '--quiet', '$ref^{commit}'],
  );
  if (commit.exitCode != 0) {
    throw LocaliseError('unknown git ref: $ref');
  }
  final show = Process.runSync('git', ['show', '$ref:$templatePath']);
  if (show.exitCode != 0) {
    final stderrText = (show.stderr as String).trim();
    if (stderrText.contains('does not exist')) return {};
    throw LocaliseError('could not read $templatePath at $ref: $stderrText');
  }
  return messagesOf(jsonDecode(show.stdout as String) as Map<String, dynamic>);
}

void main(List<String> args) {
  String? since;
  var out = draftDirectory;
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--since' || arg == '--out') {
      if (i + 1 >= args.length) _usage('$arg needs a value', 64);
      if (arg == '--since') {
        since = args[++i];
      } else {
        out = args[++i];
      }
    } else if (arg == '--help' || arg == '-h') {
      stdout.writeln(
        'usage: dart run scripts/localise/localise.dart '
        '[--since <git-ref>] [--out <dir>]',
      );
      return;
    } else {
      _usage('unknown argument: $arg', 64);
    }
  }

  try {
    final resolvedSince = since ?? latestReleaseTag();
    final template = readArbFile(templatePath);
    final english = messagesOf(template);
    final baseline = baselineMessages(resolvedSince);
    final changed = changedKeys(baseline, english);
    final locales = shippedLocales();

    stdout.writeln(
      '${changed.length} ${changed.length == 1 ? 'key' : 'keys'} added or '
      'changed since $resolvedSince.',
    );

    for (final locale in locales) {
      final draft = File('$out/app_$locale.arb');
      final entries = buildDraftEntries(
        english: english,
        changed: changed,
        existing:
            draft.existsSync() ? readDraft(readArbFile(draft.path)) : const {},
      );
      if (entries.isEmpty) {
        if (removeDraft(out: out, locale: locale)) {
          stdout
              .writeln('removed $out/app_$locale.arb: nothing left to review');
        }
        continue;
      }
      final path = writeDraft(
        out: out,
        locale: locale,
        since: resolvedSince,
        entries: entries,
        template: template,
      );
      final review = entries.values.where((entry) => entry.needsReview).length;
      stdout.writeln(
        'wrote $path: ${entries.length} '
        '${entries.length == 1 ? 'key' : 'keys'}, '
        '$review ${review == 1 ? 'needs' : 'need'} review',
      );
    }
  } on LocaliseError catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  }
}

Never _usage(String message, int code) {
  stderr.writeln(message);
  stderr.writeln(
    'usage: dart run scripts/localise/localise.dart '
    '[--since <git-ref>] [--out <dir>]',
  );
  exit(code);
}
