# 0001 — Translation is scripted, then reviewed by hand

- Status: accepted
- Date: 2026-11-30
- Issue: #618, part of the localization epic #612
- Deciders: the Vernet maintainer

## Context

Vernet is maintained by one person and ships from one Flutter codebase to every
platform. English is the only language anyone authors: in-app copy lives in
`lib/l10n/app_en.arb`, store metadata in `android/fastlane/metadata/android/`
and `msstore/`, and both store lanes publish exactly what is committed.

Localization is now mechanical everywhere but the translation itself. gen-l10n
reads the ARB files, `scripts/play_store_listing.dart` and
`scripts/ms_store_listing.dart` publish the store trees, and the release
pipeline runs both. What remains is keeping every locale current as English
changes, and doing it without a service the solo maintainer has to keep alive.

Three shapes were considered:

- **A hosted translation platform** — Weblate, Crowdin, Localise or Transifex.
  Each handles `.arb` and fastlane `.txt`, and each adds a service to operate,
  credentials to keep, and a review queue nobody may empty. The free tiers do
  not change the queue problem.
- **Machine translation in the build** — cheapest to start, but the vocabulary
  this app is made of ("port scan", "subnet", "latency", "Wake-on-LAN") is
  exactly what machine translation gets wrong, and a translation service in the
  delivery path also conflicts with the F-Droid build staying self-contained.
- **Scripted assisted translation** — generate the per-locale skeleton on
  demand, translate and review by hand, merge into the ARB or store tree.

## Decision

Translation is scripted and reviewed by a human; no hosted service, no
machine-translation API, no new dependency in the build path.

1. English is the only authored language: `lib/l10n/app_en.arb` for the app and
   the English files under the store trees for the listings.
2. `dart run scripts/localise/localise.dart` diffs the template against the
   latest release tag (`--since <git-ref>` names another) and writes one draft
   per locale besides English to `lib/l10n/drafts/`. A draft holds only the
   added or changed keys, each message with the English it was translated from
   and a `needsReview` marker while the value is still that placeholder. A
   translation typed into an existing draft survives a rerun unless its English
   source changed.
3. Drafts are gitignored scratch files. gen-l10n does not read the directory,
   the parity tests do not see it, and a draft therefore cannot ship. The
   translator merges reviewed values into `app_<locale>.arb` and deletes the
   draft; `test/l10n/arb_parity_test.dart` and the per-locale label gates
   (`test/l10n/<language>_label_test.dart`, one per shipped locale) are the
   gates that keep an untranslated value out of the app.
4. `.github/workflows/localise.yml` runs the same script on demand
   (`workflow_dispatch`) and puts the drafts in the step summary and a workflow
   artifact. Nothing runs on push: the tests already fail a lagging locale, so a
   draft nobody downloads would only age.
5. Store copy stays wider than the UI copy. A store listing is indexed per
   language, it is static, and a bad listing line is far cheaper to fix than a
   bad settings screen. Store text is translated by hand in the same PR that
   commits it, and CI checks its limits, locale parity and claims before the
   release publishes the merged text.

## Locale policy

**App (UI).** English, German, Hindi and Spanish are established. The first
tranche added Brazilian Portuguese (`pt`), Chinese Simplified (`zh`), French
(`fr`), Arabic (`ar`), Bengali (`bn`), Russian (`ru`), Urdu (`ur`), Indonesian
(`id`), Japanese (`ja`) and Marathi (`mr`), in that order of speaker count. The
second tranche closes the gap to the store listings: Italian (`it`), Dutch
(`nl`), Polish (`pl`), Turkish (`tr`), Vietnamese (`vi`), Korean (`ko`), Thai
(`th`), Ukrainian (`uk`), Czech (`cs`), Danish (`da`), Finnish (`fi`), Hebrew
(`he`), Hungarian (`hu`), Norwegian (`no`), Romanian (`ro`), Slovak (`sk`) and
Swedish (`sv`) — every remaining language both stores publish. A locale joins
the app only when every template key has a reviewed translation and its label
gate is in place; adding the ARB file alone is not enough. A tranche merges
only after a native speaker has reviewed each locale's copy, per `§ Review`;
until then the batch stays a draft PR.

Arabic, Urdu and Hebrew render right to left. Neither the ARB files nor the
widget tree need mirroring — Flutter derives text direction from
`GlobalWidgetsLocalizations` — and `locale_render_test.dart` pins the Arabic
and Hebrew directions. No custom fonts are bundled: CJK, Arabic, Hebrew,
Hangul, Thai, Bengali and Devanagari copy renders with the platform's system
fonts.

**Store listings.** Wider coverage is intended, not the short UI list. Google
Play publishes the 29 locales in `android/fastlane/metadata/android/`, and the
Microsoft Store publishes the same 29 languages from `msstore/`.

**Snap desktop entry.** The Snap Store keeps one metadata set per snap, so on
Linux the only per-locale text is the launcher entry the shell renders.
`snap/gui/vernet.desktop` carries `GenericName[locale]` and `Comment[locale]`
for every UI locale; the comment copies that language's Play short description
where a listing exists, so the tagline stays one sentence across surfaces.
`test/scripts/snap_desktop_entry_test.dart` fails a missing locale, a stale
tagline or a key for a language the app no longer ships, and the Ubuntu unit
leg runs `desktop-file-validate` over the rendered file. A changed comment
only reaches users with the next snap publish.

**Review.** The maintainer reviews every locale. A language the maintainer does
not speak is reviewed by a native speaker arranged in the issue or PR before it
merges, as #619 did for Arabic and Turkish.

**Not in scope.** Per-locale Snap Store metadata and a localized Windows tile
`DisplayName` are not feasible with the current packaging tooling; #612 records
why, so neither gets filed as work.

## Consequences

- Adding an English string touches the template and every shipped locale. CI
  fails until both sides agree, and each locale's label gate fails a value that
  is still its English source; the script turns the locale files into a
  fill-in job instead of a key hunt.
- A release can lag the newest English by one string set. The drafts state
  exactly which keys are behind and which of them are still placeholders.
- There is no translation memory and no editor. Re-translating a revert repeats
  work the draft can only partially seed.
- The maintainer owns translation timing; no third party can block a release.

## Operation

```sh
# Draft everything changed since the latest release tag
dart run scripts/localise/localise.dart

# Draft against another baseline
dart run scripts/localise/localise.dart --since v1.8.0+90

# Write somewhere else, e.g. outside the tree
dart run scripts/localise/localise.dart --out /tmp/vernet-drafts
```

CI: Actions → **Localisation drafts** → *Run workflow*, optionally naming a
`since` ref. Drafts appear in the run summary and as the `localisation-drafts`
artifact.

## Revisit when

- the UI locale list grows past roughly five actively maintained languages,
- outside translators join and need a shared editor, translation memory or a
  queue rather than a draft file, or
- first-pass machine translation becomes acceptable for strings outside the
  networking vocabulary.