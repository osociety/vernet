---
name: translate-vernet-copy
description: "Translate and maintain Vernet's localized copy: draft and merge app ARB strings with scripts/localise, fix arb_parity_test or a per-locale label-gate failure, add a UI locale, and review or update localized store listing text under android/fastlane/metadata and msstore. Use when adding or changing English user-facing copy, when a locale value is missing or still English, when a language picker entry is needed, or when localized store text changes."
argument-hint: "New or changed English string, target locale, or failing localization test"
---

# Translate Vernet Copy

Use this for any work on localized text: app strings in `lib/l10n/`, Google Play
listing text, or Microsoft Store listing text. It covers drafting, translating,
merging, verifying and reviewing. It does not decide what the English should
say; write or change the English source first.

The decision behind this workflow and the locale policy are recorded in
`docs/adr/0001-translation-generation-workflow.md`.

## Ground rules

- English is the only authored language. Every locale ARB mirrors the template's
  key set exactly; `test/l10n/arb_parity_test.dart` fails otherwise.
- Never ship English as a translation. A value identical to English fails that
  locale's label gate (`test/l10n/<language>_label_test.dart`) unless listed in
  its allowlist (`kGermanKeepsTheEnglish`, `kHindiKeepsTheEnglish`, …), and
  adding to one is a copy decision, not a test fix.
- `lib/l10n/drafts/` holds scratch drafts only. It is gitignored, gen-l10n never
  reads it, and nothing in it can ship.

## Procedure — new or changed English string

1. Add or edit the key in `lib/l10n/app_en.arb` with its `@<key>` metadata
   (`description`, `placeholders`). Read it in code with `context.l10n` or, where
   there is no `BuildContext`, `appStrings()` from `lib/utils/app_strings.dart`.
   Any copy literal left in `lib/` fails `test/l10n/hardcoded_string_test.dart`.
2. Generate drafts:
   `dart run scripts/localise/localise.dart`
   (`--since <git-ref>` to compare against another baseline, `--out <dir>` to
   write elsewhere). This writes `lib/l10n/drafts/app_<locale>.arb` with only the
   added or changed keys; `@@needsReview` names the values still in English.
3. Translate each draft entry into the matching `lib/l10n/app_<locale>.arb`.
   Keep `{placeholder}` tokens verbatim and keep `@`-prefixed metadata in the
   template only; locale files carry messages. Values translated in a draft
   survive a rerun as long as the English `source` did not change; when it did,
   the entry resets to English for a fresh translation.
4. Merge reviewed values into the locale ARB, then delete the draft (or leave
   it: an empty delta removes it on the next run). Locale ARBs, not drafts, are
   what the PR shows.
5. Verify with `flutter test test/l10n/` and `flutter analyze`. Adjust layout
   checks in `test/l10n/locale_render_test.dart` if the new text changes widget
   fits.

## German copy conventions

Match the neighboring strings rather than inventing a register: the shipped
German uses the informal `du` form ("Wähle die erste Nummer …") and writes
descriptions as sentences. Protocol, unit and product tokens stay as English
uses them (SSH, HTTP, HTTPS, VLAN, ms, Wi-Fi); when such a value is correctly
identical to English, add it to `kGermanKeepsTheEnglish` with a reason and
remove it again if the entry is later translated. Do not copy the whole English
value to avoid a translation — the test exists to stop exactly that.

## Hindi copy conventions

Use the neutral imperative (`चुनें`, `दर्ज करें`, `जाँचें`) rather than a
pronoun-bearing register, and end sentences with the Devanagari danda `।`. Keep
protocol, unit and product tokens in Latin script (SSH, ICMP, mDNS, VLAN, dBm,
ms, Mbps, Wi-Fi, M-Lab) and keep the app name as `Vernet`; a value that is
nothing but such tokens stays identical to English and belongs in
`kHindiKeepsTheEnglish` with a reason. Devanagari month abbreviations are used
for the `monthShort*` keys.

## Spanish copy conventions

Stay in the informal `tú` register the shipped Play listing already uses
("Conoce tu red", "Consulta todos los dispositivos") and write commands as
sentences in the imperative. Prefer neutral international vocabulary over any
regional term — "dispositivo", "red", "router", "puerta de enlace", "subred",
"máscara de subred" — so both `es-ES` and `es-419` readers understand it. Keep
protocol, unit and product tokens as English writes them (SSH, HTTP, HTTPS,
ICMP, mDNS, VLAN, RTSP, dBm, ms, Mbps, Wi-Fi, M-Lab, Vernet); a value that is
nothing but such tokens stays identical to English and belongs in
`kSpanishKeepsTheEnglish` with a reason. Month abbreviations are lowercase and
unpunctuated (`ene`, `feb`, `mar` …). Numbers keep the locale decimal mark via
`formatDecimal`; never hardcode separators.

## Conventions for the wider locale set

Beyond German, Hindi and Spanish the app carries twenty-seven more locales
across two tranches. Each has its own gate file and allowlist constant; the
shared rules are the ones above —
keep protocol, unit, vendor and product tokens in Latin script, keep
`{placeholder}` tokens verbatim, and allow only values that are *correctly*
identical to English into the allowlist.

| Locale | ARB / gate | Allowlist | Script notes |
| --- | --- | --- | --- |
| Brazilian Portuguese | `app_pt.arb` / `portuguese_label_test.dart` | `kPortugueseKeepsTheEnglish` | Ships as `pt`, not `pt-BR`, so the ARB name matches `@@locale`. |
| Chinese Simplified | `app_zh.arb` / `chinese_label_test.dart` | `kChineseKeepsTheEnglish` | No spaces between CJK characters; keep the source's spacing around Latin tokens. |
| French | `app_fr.arb` / `french_label_test.dart` | `kFrenchKeepsTheEnglish` | Latin script. |
| Arabic | `app_ar.arb` / `arabic_label_test.dart` | `kArabicKeepsTheEnglish` | Right to left; Arabic punctuation `،` and `؟`; never insert U+200E/U+200F marks. |
| Bengali | `app_bn.arb` / `bengali_label_test.dart` | `kBengaliKeepsTheEnglish` | Bengali script; sentences end with the danda `।`. |
| Russian | `app_ru.arb` / `russian_label_test.dart` | `kRussianKeepsTheEnglish` | Cyrillic; Latin protocol tokens stay Latin. |
| Urdu | `app_ur.arb` / `urdu_label_test.dart` | `kUrduKeepsTheEnglish` | Right to left; Urdu punctuation; CLI hints keep the command tokens literally. |
| Indonesian | `app_id.arb` / `indonesian_label_test.dart` | `kIndonesianKeepsTheEnglish` | Latin script; established networking loanwords may stay English. |
| Japanese | `app_ja.arb` / `japanese_label_test.dart` | `kJapaneseKeepsTheEnglish` | No spaces between Japanese characters; keep the source's spacing around Latin tokens. |
| Marathi | `app_mr.arb` / `marathi_label_test.dart` | `kMarathiKeepsTheEnglish` | Devanagari; sentences end with the danda `।`. |
| Italian | `app_it.arb` / `italian_label_test.dart` | `kItalianKeepsTheEnglish` | Latin script; "Dashboard" is "Panoramica", "Uptime" is "Disponibilità". |
| Dutch | `app_nl.arb` / `dutch_label_test.dart` | `kDutchKeepsTheEnglish` | Latin script; established loanwords such as gateway and dashboard may stay English. |
| Polish | `app_pl.arb` / `polish_label_test.dart` | `kPolishKeepsTheEnglish` | Latin script; count-bearing plurals use the colon form (`Urządzenia: {count}`) rather than inflecting after a number. |
| Turkish | `app_tr.arb` / `turkish_label_test.dart` | `kTurkishKeepsTheEnglish` | Latin script; "port" is "bağlantı noktası", "subnet" is "alt ağ", and the percent sign leads (`%50`). |
| Vietnamese | `app_vi.arb` / `vietnamese_label_test.dart` | `kVietnameseKeepsTheEnglish` | Latin script with diacritics. |
| Korean | `app_ko.arb` / `korean_label_test.dart` | `kKoreanKeepsTheEnglish` | Hangul with spaces between eojeol; Latin protocol tokens stay Latin. |
| Thai | `app_th.arb` / `thai_label_test.dart` | `kThaiKeepsTheEnglish` | Thai script; no spaces between words beyond clause breaks. |
| Ukrainian | `app_uk.arb` / `ukrainian_label_test.dart` | `kUkrainianKeepsTheEnglish` | Cyrillic; Latin protocol tokens stay Latin. |
| Czech | `app_cs.arb` / `czech_label_test.dart` | `kCzechKeepsTheEnglish` | Latin script with ě/š/č/ř/ž/ý/á/í/é/ú/ů. |
| Danish | `app_da.arb` / `danish_label_test.dart` | `kDanishKeepsTheEnglish` | Latin script with æ/ø/å. |
| Finnish | `app_fi.arb` / `finnish_label_test.dart` | `kFinnishKeepsTheEnglish` | Latin script; compounds are written together. |
| Hebrew | `app_he.arb` / `hebrew_label_test.dart` | `kHebrewKeepsTheEnglish` | Right to left; ships as `he` although the Play listing directory is `iw-IL`. |
| Hungarian | `app_hu.arb` / `hungarian_label_test.dart` | `kHungarianKeepsTheEnglish` | Latin script with ő/ű. |
| Norwegian | `app_no.arb` / `norwegian_label_test.dart` | `kNorwegianKeepsTheEnglish` | Latin script, Bokmål; ships as `no`, the code the store uses. |
| Romanian | `app_ro.arb` / `romanian_label_test.dart` | `kRomanianKeepsTheEnglish` | Latin script; ș/ț use the comma below, not the cedilla. |
| Slovak | `app_sk.arb` / `slovak_label_test.dart` | `kSlovakKeepsTheEnglish` | Latin script with ľ/ĺ/ŕ/ä/ô. |
| Swedish | `app_sv.arb` / `swedish_label_test.dart` | `kSwedishKeepsTheEnglish` | Latin script with å/ä/ö. |

No custom fonts are bundled: Chinese, Japanese, Arabic, Urdu, Hebrew, Hangul,
Thai, Bengali and Devanagari render with the platform's system fonts, so a
device that lacks a script's system font shows tofu boxes — a device policy
issue, not an ARB one.

## Fixing the gates

- `arb_parity_test` — the locale is missing a template key or carries an extra
  one. Add or remove it in the locale file; a removed English key must go from
  every locale.
- every other per-locale gate under `test/l10n/` (German, Hindi, Spanish and
  the two tranches) — a value equals its English source and is not
  allowlisted. Translate it, or justify an allowlist
  entry as above. The failure prints both the actual and allowlisted key sets.
- `hardcoded_string_test` — copy renders from `lib/` instead of the ARBs. Move
  it into `app_en.arb` and every shipped locale ARB, and read it through `l10n`.

## Adding a UI locale

1. Create `lib/l10n/app_<code>.arb` with every template key translated and
   reviewed; the parity test rejects a partial file, and gen-l10n picks the file
   up with no other wiring. The filename must equal the file's `@@locale`
   (`app_pt.arb` carries `"pt"`); use the base language rather than a hyphenated
   region, and run `flutter gen-l10n` afterwards.
2. Add the language's display name, written in that language, to
   `kLanguageNames` in `lib/utils/localization.dart`; otherwise the picker shows
   the raw tag.
3. Add the label gate: mirror `test/l10n/german_label_test.dart` as
   `test/l10n/<language>_label_test.dart` with its own allowlist, so an
   untranslated value cannot ship in that locale. Take the initial allowlist
   from the keys that are legitimately identical to English, not from a test
   failure you patched until green.
4. Add a render case to `test/l10n/locale_render_test.dart` asserting one known
   string reaches the widget tree, and for a right-to-left locale assert
   `TextDirection.rtl` as the Arabic case does.
5. `resolveSystemLocale` matches by `languageCode`, so a base ARB such as
   `app_pt.arb` serves `pt-BR` and `pt-PT` devices. Check the picker on the
   settings page and the first-run language page.
6. A language the maintainer does not speak needs a native speaker's review in
   the PR before merge. Do not add a locale to meet a checklist; the policy in
   the ADR lists the target order.

## Store listing text

- Google Play: `android/fastlane/metadata/android/<locale>/` — `title.txt`,
  `short_description.txt`, `full_description.txt`, and
  `changelogs/<build>.txt` for the current build.
- Microsoft Store: `msstore/<locale>/` — `title.txt`, `short_description.txt`,
  `description.txt`, `features.txt` (one per line), `keywords.txt`,
  `release_notes.txt`.
- After editing either tree run the same checks CI runs:
  `dart run scripts/play_store_listing.dart --check`,
  `dart run scripts/ms_store_listing.dart --check`, and
  `dart run scripts/check_store_claims.dart --check`. A privacy or advertising
  claim must name the build it is true of (the Play build carries ads).
- Never create `metadata/<locale>/` at the repository root: fdroidserver scans
  that path and would overwrite the F-Droid listing.
- Keyword budget is 21 words total and `msstore/keyword_locales.txt` currently
  spends it on `en-us` alone.
- Release-note translation is a different task; use the
  `play-store-release-notes` skill.

## Snap desktop entry

`snap/gui/vernet.desktop` is the only per-locale text Linux shows: the Snap
Store keeps one metadata set per snap, so the shell-rendered launcher is the
whole surface. Every shipped UI locale carries `GenericName[<code>]` and
`Comment[<code>]` beside the base English keys, and `Name` stays `Vernet`
with no locale suffix — it is a proper noun.

- `Comment[<code>]` is that language's Play `short_description.txt`, keyed by
  the base UI code: `he` for `iw-IL`, `no` for `no-NO`, `pt` for `pt-BR`, `zh`
  for `zh-CN`. Bengali, Marathi and Urdu have no Play listing, so their
  comment is translated here; keep it in step with `app_bn.arb`, `app_mr.arb`
  and `app_ur.arb`.
- `GenericName[<code>]` translates "Network Diagnostics" using the network and
  diagnostics nouns already in that locale's ARB.
- Edit the source file, never the rendered one: snapd expands `${SNAP}` in
  `Icon` at install time.
- `test/scripts/snap_desktop_entry_test.dart` fails a missing locale, a comment
  that drifted from the Play copy, or a key for a language the app no longer
  ships. The Ubuntu unit leg runs `desktop-file-validate` on the rendered file.
- Changes reach users only with the next snap publish, not the next store
  listing update.

## On-demand drafts in CI

Actions → **Localisation drafts** → *Run workflow*, optionally naming a `since`
ref. Drafts appear in the step summary and as the `localisation-drafts`
artifact. The job is `workflow_dispatch` only; nothing runs on push.

## Verify before reporting

- `flutter test test/l10n/` (parity, every locale's label gate, hardcoded copy,
  render)
- `flutter analyze`
- `dart format --set-exit-if-changed` on the touched Dart files
- A German render pass at phone and desktop widths when the text length changes
  a layout
- For store text: the three `--check` commands above
