# DePouch — Remaining Production Sprints

**Repository:** `AustinTO/DePouch`  
**Application identifier:** `com.puphr.depouch` (App Store ID `6846341479`, Play App ID `4974631265424926476`)  
**Objective:** Complete release candidate builds, physical-device QA (with Rive + S07.8–S07.16 polish), store submissions with verified purchases, and post-launch acquisition.

> **Completed Sprints:** Sprints **S00–S07** (including **S07.8–S07.16** iPad WDA polish and the **UNBOUND Rive Motion System** integration across 5 `.riv` bundles / 12 artboard contracts), automated QA (**S08.1–S08.2, S08.6–S08.7**), ASO/website (**S09.1–S09.2, S09.4–S09.7**), and App Review notes (**S10.3**) are verified and archived in [`docs/IMPLEMENTATION_STATUS.md`](IMPLEMENTATION_STATUS.md). Only remaining, blocked, or deferred items are tracked below.

---

## 1. Agent operating instructions

- Treat this document as the active execution backlog. Inspect the current repository and [`docs/IMPLEMENTATION_STATUS.md`](IMPLEMENTATION_STATUS.md) before starting work.
- Reuse existing Puphr Flutter, RevenueCat, Codemagic, Cloudflare, and store tooling. Never copy another app's credentials or product IDs.
- Keep `docs/IMPLEMENTATION_STATUS.md` updated with sprint/item status (`Not started`, `In progress`, `Blocked`, `Verified`), commit SHAs, test results, and unresolved blockers.
- Before marking any item verified, implement it, run `dart format`, `flutter analyze`, and `flutter test`, and inspect the resulting behavior on-device where applicable.
- Maintain the **UNBOUND Rive Motion System** (`lib/motion/`, `assets/rive/`, `Factory.rive.isSupported` gating + native Flutter fallbacks, SwiftPM + `nm -gU` symbol verification in `codemagic.yaml`).
- Do not make spending commitments, alter live pricing, or activate paid ad campaigns without explicit operator authorization.

---

## 2. Active Sprint Overview

| Sprint | Outcome | Dependencies | Priority |
|---|---|---|---|
| S03 (Remaining) | Sandbox / real-device purchase, restore, and entitlement lifecycle QA | S08.4 build | P0 |
| S08 (Remaining) | Signed CI release candidate builds and physical-device revalidation (Rive + S07.8–S07.16) | Commit/push + CI trigger | P0 |
| S09 (Remaining) | Final iPhone/iPad/Android screenshots from verified release candidate | S08 | P0 |
| S10 (Remaining) | App Store & Google Play final asset upload, submission, and review triage | S03, S08, S09 | P0 |
| S11 | First paying customers and privacy-safe funnel activation | S10 approval + auth | P0 |
| S07 (Deferred P1) | Home-screen widget & optional biometric lock (deferred to v1.1) | Post-v1.0 | P1 |

---

## S03 — Production monetization (Remaining)

- [ ] S03.7 — Test real sandbox purchases/restoration, cancellation, pending transactions, errors, expiry, refund/revocation scenarios, reinstallation, offline launch, and returning from store subscription management on physical iOS and Android devices. Distinguish mock tests from sandbox/device results in `docs/IMPLEMENTATION_STATUS.md`.

---

## S08 — Release candidate QA (Remaining)

- [ ] S08.3 — Re-run physical-device QA via WebDriverAgent on the attached iPad (`iPad11,3`, iPadOS `26.7.3`) and Android once the post-S07/Rive release candidate is installed: verify S07.8–S07.16 fixes, live Rive `.riv` rendering across all 12 artboards (`TodayTab`, `SosSheet`, `HabitAtlasCanvas`, `HabitsTab`, `ProgressTab`, `OnboardingScreen`, `PlanTab`), offline use, notifications, storage, and purchase/restore. Record device, OS, build number, and results.
- [ ] S08.4 — Build signed iOS IPA via Codemagic (`codemagic.yaml`, SwiftPM + `rive_native` `_loadRiveFile`/`_makeFlutterFactory` symbol check) and signed Android AAB. Verify version/build number, app identifiers, production config, and upload to TestFlight / Play Internal Testing.
- [ ] S08.5 — Revalidate S03 entitlement gating on the release candidate across all premium entry points and expired/unknown/offline states.

**Release gate:** No known critical crash, data loss, inaccurate progress, broken purchase flow, Rive native symbol failure, or UI clipping/contrast defect. Automated tests (`dart format`, `flutter analyze`, `flutter test`) and physical-device smoke tests pass on the release candidate.

---

## S09 — Marketing assets & screenshots (Remaining)

- [ ] S09.3 — Capture final functional device screenshots using `DemoFixtures` from the verified post-S07/Rive release candidate across required iPhone, iPad, and Android dimensions. Ensure screenshots reflect the shipped UI with zero unimplemented or deferred features.

---

## S10 — Store submission and release verification (Remaining)

- [ ] S10.1 — ASC: verify agreements, tax/banking status, age rating, privacy declarations, encryption answers, and review screenshots on `6846341479`.
- [ ] S10.2 — Select the verified post-S07/Rive TestFlight build in ASC and attach `com.puphr.depouch.pro.annual` and `com.puphr.depouch.pro.weekly` to the version submission.
- [ ] S10.4 — Prepare a physical-device screen recording of the release candidate if helpful for App Review.
- [ ] S10.5 — Play: upload Play Service Account JSON to RevenueCat (`app910e90f496`), upload required Play visual assets (512×512 icon, 1024×500 feature graphic, release screenshots), and promote/submit `4974631265424926476` to the appropriate track.
- [ ] S10.6 — Submit both stores via authorized workflows and record actual submission status, date, version/build numbers, and included products.
- [ ] S10.7 — Triage any App Review / Play Review feedback, ship fixes if needed, verify live availability and purchases after approval, and update website CTA links in `site/`.

---

## S11 — First paying customers and conversion optimization

**Goal:** Establish an evidence-driven path to the first 10 paying customers without wasting budget. *(Blocked on store approval and explicit operator authorization for any paid spend.)*

- [ ] S11.1 — Prepare organic launch assets: high-intent store listings, indexed web tools (`https://depouch.app.puphr.com/`), short workflow videos, and compliant community participation.
- [ ] S11.2 — Verify cessation-app ad eligibility and prepare a capped exact-match test proposal (e.g., $5/day) with negative keywords and stop rules. Do not activate without authorization.
- [ ] S11.3 — Instrument store impressions, page views, installs, onboarding completion, paywall exposure, trials, paid conversions, refunds, and renewals using store/RevenueCat reports without leaking individual habit/health data.
- [ ] S11.4 — Track baseline funnel against initial goals (100 qualified installs, first 10 paying customers, primary drop-off points).
- [ ] S11.5 — Calculate net revenue per paying customer and CAC from actual store proceeds before scaling.
- [ ] S11.6 — Maintain a post-launch iteration backlog driven by user feedback and conversion/retention bottlenecks.

---

## S07 — Deferred to v1.1 (P1 — Do Not Advertise in v1.0)

- [ ] S07.4 (P1) — Native home-screen widget / quick-log extension (requires dedicated Xcode WidgetKit / Android Glance targets and provisioning profiles).
- [ ] S07.5 (P1) — Optional biometric app lock (`local_auth`).

---

## 3. Scope and final definition of done

The initial release includes reliable event tracking, honest progress, adaptive planning, Habit Atlas and Freedom Rehearsals, personalized coping recommendations, Craving Radar, setback support, verified subscriptions, local reminders, the UNBOUND Rive motion system, a polished iPhone/iPad/Android interface, and the deployed acquisition website.

For final handoff, record in `docs/IMPLEMENTATION_STATUS.md`: shipped commit SHAs, completed/blocked sprint IDs, tests and physical devices used, verified product IDs/prices, build numbers, signing and submission evidence, live website URL, and any remaining manual actions.

### Continuation prompt for agents

Read this document and `docs/IMPLEMENTATION_STATUS.md`. Commit and push the verified S07.8–S07.16 + Rive changes (with operator authorization for CI/submission), trigger the Codemagic `ios-release` build (`S08.4`), install the TestFlight build on the attached iPad for `S08.3`/`S03.7`/`S09.3` verification, and complete `S10` store submissions. Update `docs/IMPLEMENTATION_STATUS.md` with evidence after each milestone.
