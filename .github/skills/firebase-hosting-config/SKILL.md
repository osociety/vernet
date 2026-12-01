---
name: firebase-hosting-config
description: "Troubleshoot Firebase Hosting, Google Cloud project permissions, Firebase app configuration, or consistency between Vernet app messaging, website, and documentation. Also for running the firebase/e2e browser gate locally before a site change is pushed."
argument-hint: "Firebase error, project ID, hosting workflow, or configuration mismatch"
---

# Firebase Hosting and Configuration

Use this when Firebase Hosting, Google Cloud permissions, Firebase project wiring, or related app/site/documentation configuration is failing or inconsistent.

## Procedure

1. Pin down the affected surface: Flutter app, Firebase Hosting site, Google Cloud project/API, CI deployment, or user-facing copy. Start with the exact error or requested change.
2. Inspect the repository's Firebase configuration, relevant workflow, app configuration, and documentation together. Compare project IDs, hosting targets, enabled services, and deployment triggers; do not assume similarly named projects or environments are interchangeable.
3. For a permission error, identify the caller, API, and required permission from the error. Separate local credentials from CI identity and explain the minimum permission needed. Do not grant IAM roles, enable paid services, or change cloud resources without explicit authorization.
4. For text or configuration consistency, identify the source of truth and update only the requested surfaces. Preserve platform-specific guards and existing deployment behavior unless the request explicitly changes them.
5. When auditing hosted copy against the app, treat `lib/` and the release assets as the source of truth and grep them for every named feature before keeping a claim on the page. Search the whole repository before deleting a site asset: SVG sources and same-dimension `.jpg` masters reference files that the HTML does not.
6. Validate local JSON/YAML and run the narrowest available build or configuration check. Do not deploy merely to validate a change; first confirm the target project and get explicit deployment authorization.
7. Verify a deployed page from its served bytes, not its status code. A catch-all rewrite to `/index.html` answers every unmatched path with `200`, so compare `content-type` against the known landing page and count the body with `curl -s … | wc -c` — a chunked response omits `content-length` entirely. An open site pull request is not evidence of a deployment, but a push to `main` that touches `firebase/public/`, `firebase/firebase.json`, `firebase/.firebaserc` or `.github/workflows/firebase_hosting.yml` is: `detect-deployments` sets `firebase_changed` and the approve-then-deploy jobs publish. `.github/workflows/firebase_hosting.yml` never writes the live channel directly — it deploys a preview channel named `ci-<run_id>-<run_attempt>`, waits until that URL serves the landing page, runs the Playwright suite in `firebase/e2e/` against it, and only then clones the verified version onto live with `firebase hosting:clone <project>:<channel> <project>:live`. A green run therefore means the shipped bytes passed the browser suite; a red suite leaves live untouched instead of half-deployed. `firebase-tools` has no `hosting:channel:release`, which is why promotion is a clone, and preview channels need a Blaze plan — on Spark the deploy call is the step that says so.
8. Run the browser suite locally before you push, because no branch push other than `main` runs it: `flutter_pipeline.yml` listens for `push: branches: [main]`, and `deploy-firebase-content` adds `if: github.event_name == 'push'`. Serve the tree and point the suite at it — `python3 -m http.server 8099 --bind 127.0.0.1 --directory firebase/public`, then `cd firebase/e2e && SITE_URL=http://127.0.0.1:8099 npm test`; `SITE_URL` is mandatory and the config throws without it. Two tests skip on a loopback host by design, behind `hostedByFirebase()`: the `SITE_URL` host guard and the `Cache-Control` policy, since both assert `firebase.json` behavior only a real Hosting channel produces. Everything else must pass in both places, so a green local run is the only browser evidence a site branch has before merge. Isolate one test with `-g "<title>"`, and clean `test-results/`, `playwright-report/` and any scratch spec afterwards — they are not ignored artifacts of the suite alone.
9. Report which configuration was inspected, the evidence for the cause, and any manual Cloud Console or CI-secret steps that remain.

## Shipping a major feature to the landing page

`firebase/public/` is what people read before they install, so a release that adds a major user-facing feature (camera detection, a new tool, a new report) is not finished while the site still advertises the old feature set. Update it in the release PR itself, on the same branch as the version bump — the site deploys when that PR merges to `main`, together with the release tag and its announcement. Ship nothing the app does not actually do: `lib/` and the release assets are the source of truth.

- **Hero subtitle** — the `p.sub` inside `<section class="hero">` names the top-level reasons to install. Add the feature there when it is one of them, and keep the sentence readable; it should not turn into a changelog. The suite pins the lead feature together in the hero, the meta description and the first carousel card, so moving the headline means updating all three.
- **Feature carousel** — one `<div class="card">` per capability with an inline SVG icon, an `<h3>` and a one-sentence `<p>`, split across two rows that glide on their own in opposite directions: `#feature-carousel` and `#feature-carousel-2`. Add a card for a new capability, and correct or remove the card a feature made stale; keep enough cards that both rows overflow at phone width. Each row clones its cards at runtime (`data-clone`, `aria-hidden`) to wrap without a seam, so count `.card:not([data-clone])` when auditing; reduced motion parks both rows and shows a scrollbar instead.
- **`llms.txt`** — the summary line and feature bullets feed AI assistants. Add the feature with the same wording claim the page makes. The claims guard does not read this file, so nothing will catch an overclaim here.
- **Showcase sections** — the "How it works" blocks each need a real screenshot of that screen, presented like its neighbours. Never reuse an unrelated image. Every shot renders at one width; the captures that sit in the shared padded card (`.framed-shot`) share one 520:729 canvas, so a new one has to land on that canvas even when the screen itself is shorter, and a phone body drawn into the asset does not replace the frame. The blocks alternate which column leads, so a block inserted mid-section has to keep the zig-zag, and the site suite checks the width, the canvas and the zig-zag. It also pins the block order and the camera block's passive-scan and dismissal copy, so a new block or a move is an edit to the expected story in `firebase/e2e/site.spec.js`, not just markup. A feature with no screenshot can still get a text-led spotlight card between the hero and the feature list; otherwise it lives in the carousel only, as the network score did.
- **Release history** — leave `#release-list` alone. It is fetched from the GitHub API at runtime.

Gate it like any site change, from the repository root:

- `dart run scripts/check_store_claims.dart --check` — it reads `firebase/public/index.html` and refuses an unqualified ad-free, no-tracking or no-telemetry claim.
- `python3 -m http.server 8099 --bind 127.0.0.1 --directory firebase/public`, then `cd firebase/e2e && SITE_URL=http://127.0.0.1:8099 npm test` — no branch push other than `main` runs this suite.

Wording must match each channel: the Play build serves ads, MAC vendor is desktop-only, and iOS is unreleased (step 5 and the Safety rules below).

## Safety

- Never expose Firebase tokens, service-account contents, signing material, or other secrets in output or committed files.
- Do not remove Firebase code or change hosting targets based only on branch names; inspect the active environment and preserve user edits.
- Treat successful local configuration validation separately from successful remote deployment.
