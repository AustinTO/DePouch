# DePouch — Remaining Production Sprints

**Repository:** `AustinTO/DePouch`  
**Application identifier:** `com.puphr.depouch` (App Store ID `6846341479`, Play App ID `4974631265424926476`)  
**Objective:** Complete v1.0 release candidate builds, physical-device QA (with Rive + S07.8–S07.16 polish), and store submissions, then deliver v1.1 Habit Association visualizations and Quick-Logging / Apple Watch companion features.

> **Completed Sprints:** Sprints **S00–S07** (including **S07.8–S07.16** iPad WDA polish and the **UNBOUND Rive Motion System** integration across 5 `.riv` bundles / 12 artboard contracts), automated QA (**S08.1–S08.2, S08.6–S08.7**), ASO/website (**S09.1–S09.2, S09.4–S09.7**), and App Review notes (**S10.3**) are verified and archived in [`docs/IMPLEMENTATION_STATUS.md`](IMPLEMENTATION_STATUS.md). Only remaining, blocked, or post-v1.0 feature sprints are tracked below.

---

## 1. Agent operating instructions

- Treat this document as the active execution backlog. Inspect the current repository and [`docs/IMPLEMENTATION_STATUS.md`](IMPLEMENTATION_STATUS.md) before starting work.
- Reuse existing Puphr Flutter, RevenueCat, Codemagic, Cloudflare, and store tooling. Never copy another app's credentials or product IDs.
- Keep `docs/IMPLEMENTATION_STATUS.md` updated with sprint/item status (`Not started`, `In progress`, `Blocked`, `Verified`), commit SHAs, test results, and unresolved blockers.
- Before marking any item verified, implement it, run `dart format`, `flutter analyze`, and `flutter test`, and inspect the resulting behavior on-device where applicable.
- Maintain the **UNBOUND Rive Motion System** (`lib/motion/`, `assets/rive/`, `Factory.rive.isSupported` gating + native Flutter fallbacks, SwiftPM + `nm -gU` symbol verification in `codemagic.yaml`).
- **Rebuild Hold:** Do not trigger Codemagic or store rebuilds until agents have verified everything live on a connected physical device.
- Do not make spending commitments, alter live pricing, or activate paid ad campaigns without explicit operator authorization.

---

## 2. Active & Planned Sprint Overview

| Sprint | Outcome | Dependencies | Priority |
|---|---|---|---|
| S03 (Remaining) | Sandbox / real-device purchase, restore, and entitlement lifecycle QA | S08.4 build | P0 (v1.0) |
| S08 (Remaining) | Signed CI release candidate builds and physical-device revalidation (Rive + S07.8–S07.16) | CI trigger | P0 (v1.0) |
| S09 (Remaining) | Final iPhone/iPad/Android screenshots from verified release candidate | S08 | P0 (v1.0) |
| S10 (Remaining) | App Store & Google Play final asset upload, submission, and review triage | S03, S08, S09 | P0 (v1.0) |
| S11 | First paying customers and privacy-safe funnel activation | S10 approval + auth | P0 (Launch) |
| S12 | Habit Association visualizations & routine image assets | v1.0 baseline | **Verified** (v1.1) |
| S13 | Quick logging, ease of use, widgets & Wearable / Apple Watch companion | S12 | P1 (v1.1) |
| S14 | UNBOUND Light Mode & adaptive system theme support | v1.0 baseline | P1 (v1.1) |

---

## S03 — Production monetization (Remaining)

- [ ] S03.7 — Test real sandbox purchases/restoration, cancellation, pending transactions, errors, expiry, refund/revocation scenarios, reinstallation, offline launch, and returning from store subscription management on physical iOS and Android devices. Distinguish mock tests from sandbox/device results in `docs/IMPLEMENTATION_STATUS.md`.

---

## S08 — Release candidate QA (Remaining)

- [x] S08A — **Motion, Habit Atlas & Lifecycle Fixes**: Fixed `RiveNative.init()` (`RiveNativeReady`) + `Factory.rive.isSupported`, removed duplicate `advanceAndApply` in `DepouchMotionView`, distinguished `attemptedFrames` vs `advanceFrames`, gated tickers on `reducedMotion`/`TickerMode`/`AppLifecycleState`, aligned `HabitAtlasCanvas` to 8 nodes, added interactive `TactileCopingFallback`, reduced splash ceiling, and enforced exact `pro` entitlement + foreground/expiration refresh. *(Verified via `flutter analyze` and 38/38 `flutter test`; physical iOS/Android device verification pending device connection.)*
- [ ] S08.3 — Re-run physical-device QA via WebDriverAgent on the attached iPad (`iPad11,3`, iPadOS `26.7.3`) and Android: verify live Rive `.riv` rendering across all 12 artboards, 4 tactile coping modes, offline use, notifications, storage, and purchase/restore. Record device, OS, build number, and results **before** triggering any new release build.
- [ ] S08.4 — *(Held until S08.3 live device verification completes)* Build signed iOS IPA via Codemagic (`ios-release`, `codemagic.yaml`, SwiftPM + `rive_native` `_loadRiveFile`/`_makeFlutterFactory` symbol check) and signed Android AAB. Verify version/build number, app identifiers, production config, and upload to TestFlight / Play Internal Testing.
- [ ] S08.5 — Revalidate S03 entitlement gating on the release candidate across all premium entry points and expired/unknown/offline states.

**Release gate:** No known critical crash, data loss, inaccurate progress, broken purchase flow, Rive native symbol failure, or UI clipping/contrast defect. Automated tests (`dart format`, `flutter analyze`, `flutter test`) and physical-device smoke tests pass on the release candidate.

---

## S09 — Marketing assets & screenshots (Remaining)

- [ ] S09.3 — Capture final functional device screenshots using `DemoFixtures` from the verified post-S07/Rive release candidate across required iPhone, iPad, and Android dimensions. Ensure screenshots reflect the shipped UI with zero unimplemented or deferred features.

---

## S10 — Store submission and release verification (Remaining)

- [ ] S10.1 — ASC: verify agreements, tax/banking status, age rating, privacy declarations, encryption answers, and review screenshots on `6846341479`.
- [ ] S10.2 — Select the verified post-S08A/S03 TestFlight build in ASC and attach `com.puphr.depouch.pro.weekly`, `com.puphr.depouch.pro.monthly`, and `com.puphr.depouch.pro.annual` (with 7-day introductory free trial) to the version submission.
- [ ] S10.4 — Prepare a physical-device screen recording of the release candidate if helpful for App Review.
- [ ] S10.5 — Play: upload Play Service Account JSON to RevenueCat (`app910e90f496`), upload required Play visual assets (`screenshots/play/icon_512.png`, `screenshots/play/feature_graphic_1024x500.png`, release screenshots), and promote/submit `4974631265424926476` to the appropriate track.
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

## S12 — Habit Association Visualizations & Image Assets (Verified)

**Goal:** Transform the Habit Association / Habit Atlas section (`lib/screens/habits_tab.dart`, `lib/widgets/habit_atlas_canvas.dart`) from text-heavy cards into clear, high-signal visual breakdowns backed by custom routine image assets.

- [x] S12.1 — **Routine Context Image Assets (`assets/habits/`)**: Generated and bundled 13 UNBOUND PNG assets (`routine_morning_coffee.png` .. `routine_bedtime_wind_down.png` + `routine_custom.png`) in `assets/habits/` and registered in `pubspec.yaml`.
- [x] S12.2 — **Association Strength & Trigger Breakdown Visualizations**: Built `HabitAssociationBreakdownCard`, `ExperienceRatioBar`, and craving intensity pills in `lib/widgets/habit_association_visuals.dart` & integrated into `HabitsTab` (honest cold-start state without fabricated insights).
- [x] S12.3 — **Visual Atlas & Progression Polish**: Integrated `RoutineAvatar` and `RoutineProgressionStepper` (`Discovering` → `Maintaining`) into `HabitsTab` Accessible List View and Selected Routine Detail Card.
- [x] S12.4 — **Verification**: Added `test/habit_association_visuals_test.dart` covering asset resolution, cold-start vs populated association breakdown, and phone (`360×680`) / iPad (`840×1100`) layouts.

---

## S13 — Quick Logging, Ease of Use & Wearable Companion (v1.1)

**Goal:** Make pouch logging and craving support effortless in 1 tap from anywhere — home screen, Siri/OS shortcuts, and the wrist — with Apple Watch (`watchOS`) as the primary wearable companion. *(Do not advertise in v1.0 store/web copy until shipped.)*

### Quick Logging & Ease of Use
- [ ] S13.1 (`S07.4`) — **Home-Screen Widgets (iOS WidgetKit + Android Glance)**: Add 1-tap quick-log and remaining-target glanceable widgets using app-specific extension identifiers and App Group / shared-storage security, keeping widget state consistent with the SQLite ledger and discreet by default.
- [ ] S13.2 — **OS Shortcuts, App Intents & 1-Tap Switching**: Add iOS App Intents / Siri Shortcuts ("Log pouch in DePouch", "Start Craving SOS"), Android App Shortcuts / Quick Settings tile, and faster inline strength/product switching on `TodayTab` without modal friction.
- [ ] S13.3 (`S07.5`) — **Optional Biometric App Lock**: Add optional `local_auth` (Face ID / Touch ID / Android Biometric) privacy lock in Settings with discreet app-switcher masking.

### Wearable Companion (Apple Watch Primary + Wear OS Parity)
- [ ] S13.4 — **Apple Watch (`watchOS`) Companion Target**: Add `DePouchWatch` Xcode target + provisioning profile using `WatchConnectivity` (`WCSession`) and shared App Group storage for fast **1-tap default pouch logging** from the wrist, Digital Crown strength/product selector, and immediate wrist undo.
- [ ] S13.5 — **Watch Glance & Complications**: Display today's remaining pouch target ring, labeled mg total, and time since last pouch; provide Smart Stack, Circular, and Corner watch-face complications that update promptly.
- [ ] S13.6 — **Wrist Craving SOS**: Provide a minimal wrist delay timer (1m / 3m / 5m) and gentle haptic exhale pacer for discreet craving resets without pulling out the phone.
- [ ] S13.7 — **Atomic Event Sync & Deduplication**: Sync wrist-logged events using stable UUIDs and UTC timestamps so offline Watch taps reconcile cleanly with the iPhone SQLite ledger without duplicate counts or overwritten history.
- [ ] S13.8 — **Wear OS Companion (Follow-On)**: Add a Wear OS Tile + 1-tap quick-log complication synced via the Wearable Data Layer API for Android parity.

---

## S14 — UNBOUND Light Mode & Adaptive Theme Support (v1.1)

**Goal:** Deliver a classy, cohesive Porcelain/Slate light mode that pairs naturally with the UNBOUND icon and Rive assets without losing contrast or visual distinction, while supporting System, Dark, and Light preferences.

- [ ] S14.1 — **Theme-Aware Palette (`AppTheme.light` + `ThemeExtension`)**: Define `AppTheme.light` (Porcelain/off-white scaffold, crisp light surfaces, subtle slate borders, accessible deeper Cyan/Magenta/Violet accent variants for WCAG contrast) and a `ThemeExtension` (or `AppColors.of(context)`) in `lib/theme/app_theme.dart`.
- [ ] S14.2 — **Migrate Hardcoded Dark Color Constants**: Replace direct static `AppTheme.bg`, `surface`, `surfaceElevated`, `border`, `textPrimary`, and `textSecondary` references across `lib/screens/*` and `lib/widgets/*` (`progress_charts.dart`, `habit_atlas_canvas.dart`, `sos_sheet.dart`, etc.) with `AppColors.of(context)` / `Theme.of(context)` lookups.
- [ ] S14.3 — **Rive & Asset Contrast in Light Mode**: Verify all 5 `.riv` bundles (`lib/motion/`) and native fallbacks render cleanly on light surfaces (adjusting container backdrops/scrims where needed so bright cyan/magenta artboards remain crisp).
- [ ] S14.4 — **ThemeMode Setting & Verification**: Wire `theme`, `darkTheme`, and `themeMode` in `lib/main.dart` with an appearance selector (`System`, `Dark`, `Light`) in `SettingsScreen`, and add widget/golden/contrast tests covering both Dark and Light modes across phone and iPad layouts.

---

## 3. Scope and final definition of done

The **v1.0** release includes reliable event tracking, honest progress, adaptive planning, Habit Atlas and Freedom Rehearsals, personalized coping recommendations, Craving Radar, setback support, verified subscriptions, local reminders, the UNBOUND Rive motion system, a polished iPhone/iPad/Android interface, and the deployed acquisition website.

**v1.1** expands on v1.0 with **S12** (Habit Association visualizations & image assets) followed by **S13** (Quick logging, widgets, biometric lock & Apple Watch / wearable companion), and **S14** (UNBOUND Light Mode & adaptive theme support).

For final handoff, record in `docs/IMPLEMENTATION_STATUS.md`: shipped commit SHAs, completed/blocked sprint IDs, tests and physical devices used, verified product IDs/prices, build numbers, signing and submission evidence, live website URL, and any remaining manual actions.

### Continuation prompt for agents

Read this document and `docs/IMPLEMENTATION_STATUS.md`. For **v1.0 release**, trigger Codemagic `ios-release` (`S08.4`), run physical-device QA (`S08.3`/`S03.7`) and final screenshots (`S09.3`), and complete `S10` store submissions. For **v1.1 feature development**, execute **S12** (Habit Association visualizations & image assets) first, then **S13** (Quick logging, widgets & Apple Watch companion), verifying each with `dart format`, `flutter analyze`, `flutter test`, and device QA.
