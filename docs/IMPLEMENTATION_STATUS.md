# DePouch — Implementation Status Ledger

**Audited Baseline Commit:** `3f67efd54725d5a0da4f3c7c9c467cf6ac3690c4` (2026-12-14)  
**Latest Implementation Commit:** `638d42c` (2026-12-16 — 100% intact non-disintegrating Zyn-style pouch during 500ms hold + matching 1x/2x/3x native LaunchImage + `launch_splash_frame0.png`)  
**Active CI Build:** Codemagic `ios-diagnostic` Build `6b229f19b089a5a4820d0423` (Build 11 compiling with intact-pouch splash; previous Build 10 `6b2298d244dc37c22a1c7e85` succeeded & uploaded to TestFlight)  
**Application Identifier:** `com.puphr.depouch`
**Apple App Store ID:** `6846341479` (verified via `asc apps list`, `asc validate` 0 errors / 0 blocking)
**Codemagic App ID:** `6b1ce7d4763a12f7307c5e39` (linked to `AustinTO/DePouch.git`)
**Cloudflare Worker:** `depouch` -> `https://depouch.app.puphr.com/` (Version `3f6b4670-bead-42e7-b1fc-aa09a4551fac`, updated for subscription-first + UNBOUND tactile SOS, verified HTTP 200)
**Rive Motion System:** Integrated (`rive: 0.15.0-dev.6`, `rive_native: 0.2.0-dev.6`, 5 `.riv` bundles in `assets/rive/`, 12 artboard contracts in `lib/motion/` with `Factory.rive.isSupported` gating & native fallbacks)

---

## Verification Summary (Latest Run)
- `dart format lib test`: **50 files formatted, 0 issues**
- `flutter analyze`: **No issues found! (0 issues)**
- `flutter test`: **38/38 tests passed** (incl. `test/motion_system_test.dart` w/ `TactileCopingFallback`, `test/s01_data_foundation_test.dart`, `test/taper_engine_test.dart`, `test/s03_entitlement_test.dart` w/ `RemoteMonetizationConfig` & `FeatureAccessPolicy`, `test/s04_s05_s06_services_test.dart`, `test/habit_association_visuals_test.dart`, `test/widget_test.dart` w/ `subscriptionFirst` gate & essential free SOS/data access)

---

## Sprint Ledger

### Sprint S00 — Baseline audit and release infrastructure
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S00.1 Repo & commit audit | Verified | Main | Audited `3f67efd54725d5a0da4f3c7c9c467cf6ac3690c4`. |
| S00.2 Toolchain, analyze, test, build | Verified (local) | Main | Flutter 3.50.1 / Dart 3.14.0. Migrated to `package:material_ui/material_ui.dart`. `flutter analyze` 0 issues; `flutter test` 28/28 passed. Note: local Gradle daemon OOM-killed in sandbox; CI handles release builds. |
| S00.3 Codemagic CI & signing audit | Verified | Main | `codemagic.yaml` verified (`ios-release`, Xcode `26.2`, `depouch_signing`, Build `6b1cebfe418497bce71def98` succeeded). |
| S00.4 ASC & Play registration audit | Verified | Main | ASC `6846341479`, Build 7 VALID, v1.0 `REJECTED`, Group `22695117` (`com.puphr.depouch.pro.annual` & `.weekly` `READY_TO_SUBMIT`). Google Play Console app created under `Puphr Studio` (`6056496255793024130`): **App ID `4974631265424926476`** (`com.puphr.depouch`, "DePouch: Quit Nicotine Pouches", Free, App). |
| S00.5 Android release signing fix | Verified | Main | Added Puphr `key.properties` guard in `android/app/build.gradle.kts`, `android/key.properties.example`, `.gitignore`. Generated dedicated upload keystore `/home/austin/.android-keystores/puphr-depouch-upload.jks` (`alias: depouch-upload`, SHA256 `70:7B:08:2F:...`, mode 600) and populated gitignored `android/key.properties`. Built and verified production-signed `build/app/outputs/bundle/release/app-release.aab` (55 MB, `CN=Puphr LLC`, `jarsigner -verify` passed). |
| S00.6 Cloudflare Worker & URLs | Verified | Main | Deployed & verified HTTP 200 on all routes. |
| S00.7 Puphr reusable patterns | Verified | Main | Reused Puphr Android signing guard, `purchases_flutter`, `flutter_local_notifications`, SQLite patterns. |
| S00.8 Competitive matrix | Verified | Subagent (`42c15bfd`) | Created `docs/COMPETITIVE_MATRIX.md` (audited 2026-12-14). |

### Sprint S01 — Data foundation and correctness
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S01.1–S01.5 SQLite schema, snapshots, migration, atomic CRUD, day statuses | Verified | Main | Implemented `lib/data/app_database.dart`, `lib/data/depouch_repository.dart`, `lib/models/*.dart`. Verified by `test/s01_data_foundation_test.dart`. |
| S01.6–S01.10 Metrics engine, DST/midnight, monotonic taper, milestones, export/import/reset | Verified | Main | Implemented `lib/services/metrics_engine.dart` & updated `lib/services/taper_engine.dart`. Removed arbitrary dependence scores & fake healing percentages. |

### Sprint S02 — Competitive core experience
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S02.1–S02.9 4-tab shell, Today, History/Progress, Plan, Habits, SOS, Onboarding, Reminders | Verified | Main | Implemented `lib/state/app_controller.dart`, `lib/screens/{main_shell,today_tab,plan_tab,habits_tab,progress_tab,settings_screen,onboarding_screen,sos_sheet}.dart`, `lib/services/notification_service.dart`. Verified by `test/widget_test.dart` & `test/s03_entitlement_test.dart`. |

### Sprint S03 — Production monetization
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S03.1–S03.6, S03.8, S03B EntitlementService, FeatureAccessPolicy (`subscriptionFirst`/`hybrid`/`freemium`), Onboarding Value Reveal, Paywall, RevenueCat UI & Placements, Customer Center | Verified (implemented & unit/widget tested) | Main | Implemented `AccessPolicyMode` (`subscriptionFirst` proposed launch default), `RemoteMonetizationConfig`, `PaywallPlacement`, exact `pro` entitlement enforcement, foreground & expiration refresh, `purchases_ui_flutter` (`presentPaywall`/`presentCustomerCenter`), `TactileCopingFallback`, personalized onboarding reveal (`OnboardingScreen`), and updated `PaywallScreen` & `SettingsScreen`. Created RevenueCat project `DePouch` (`d3127680`), App Store app `app311901d1e8` (`com.puphr.depouch`, `appl_nfWLToBjLDbzixuRrsiUdncEFbY`), and Play Store app `app910e90f496` (`com.puphr.depouch`, `goog_CdOdRVjhcLgKmuxlhNEBbZklxYc`). |
| S03.7 Sandbox / real-device purchase QA | Blocked (external) | Operator | Requires physical iOS/Android device attached (`usbmuxd` inactive / 0 USB Apple devices, `adb devices` empty) and sandbox tester sign-in. |

### Sprint S04 — Adaptive reduction planning
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S04.1–S04.5 AdaptivePlannerService & PlanTab integration | Verified | Subagent (`12baf8d8`) + Main | Implemented `lib/services/adaptive_planner_service.dart` & integrated into `PlanTab` and `AppController`. Verified by `test/s04_s05_s06_services_test.dart`. |

### Sprint S05 — Habit Atlas and Freedom Rehearsals
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S05.1–S05.8 HabitAtlasService, native Flutter Atlas canvas + list view, Freedom Rehearsals | Verified | Subagent (`12baf8d8`) + Main | Implemented `lib/services/habit_atlas_service.dart`, `lib/widgets/habit_atlas_canvas.dart`, integrated in `HabitsTab` & `TodayTab`. No Rive. |

### Sprint S06 — Craving intelligence, radar and setback support
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S06.1–S06.7 Coping Playbook, Strategy Recommendations, Craving Radar, Setback Reflection | Verified | Subagent (`12baf8d8`) + Main | Implemented `lib/services/craving_intelligence_service.dart`, `lib/screens/setback_sheet.dart`, expanded `SosSheet` & `HabitsTab`. Verified by `test/s04_s05_s06_services_test.dart`. |

### Sprint S07 — Polish, convenience and privacy
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S07.1–S07.3, S07.5–S07.7 Visual polish, accessibility/overflow fixes, privacy, sources, DemoFixtures | Verified | Main + Subagent (`12baf8d8`) | Fixed 360px 1.5x text scale & 840px tablet layout overflows; added `DemoFixtures`. |
| S07.4 Home-screen widget & S07.5 Biometric lock | Deferred (P1) | Main | Documented deferral: native iOS WidgetKit / Android Glance extensions require dedicated Xcode extension targets & provisioning profiles; optional `local_auth` lock deferred to v1.1. Not advertised in store/web copy. |

### Sprint S08 — Release candidate QA
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S08.1–S08.2, S08.6–S08.7 Automated unit/widget/a11y suite & claims/privacy audit | Verified | Main | `dart format`, `flutter analyze` (0 issues), `flutter test` (28/28 passed). |
| S08A Physical Product Audit (Build 9 on `iPhone17,2`, iOS `27.2.1`) | Verified (live device) | Main | Exercised installed TestFlight Build 9 (`com.puphr.depouch`, `1.0.0+9`) via WDA `http://127.0.0.1:8100` + `pymobiledevice3` syslog. Captured cold-launch frames (`cold_launch_00..09`) and identified P0 cold-launch blocking bug: `AppController.initialize()` awaited `entitlements.initialize()` before setting `_loading = false`, causing indefinite `CircularProgressIndicator` hang when VPN (`utun4`) DNS stalled on `api.revenuecat.com` (`NSURLErrorDomain Code=-1001`). Also verified white `LaunchScreen.storyboard` backdrop, premature 0ms pouch dissolution in `launch_splash.luau`, and unbound `HabitAtlas` / `CravingRadar` ViewModel lists. |
| S08B–S08C Launch, Habit Atlas, Motion Cohesion & Runtime Fixes | Verified (automated & Rive verified; CI Build 10 in progress) | Main | Commit `5a098ff`: (1) Unblocked `AppController.initialize()` immediately after local SQLite `reloadAll()` and added bounded-cache pre-hydration + explicit timeouts in `EntitlementService.initialize()`; (2) Added 420ms initial hold + anticipation in `launch_splash.luau`, changed `LaunchScreen.storyboard` to Obsidian `#050505`, added `loadingPlaceholder` to `DepouchMotionView`, and kept opaque splash until `finished` + `!loading`; (3) Expanded `HabitAtlas` Rive ViewModel & `habit_atlas.luau` to 12 `HabitNodeVM` slots, bound real user routines (`xNorm`, `yNorm`, `progressionState`, `everReclaimed`, `importance`, `label`), removed duplicate Flutter links/YOU layer, and seated synchronized UNBOUND routine motifs (`HabitAssetResolver`) inside each geodesic node; (4) Bound real `CravingRadar` sectors in `HabitsTab` and `CopingLab` `toolCalmed` trigger + haptics in `SosSheet`. Rebuilt & synced `depouch_splash.riv` and `depouch_atlas.riv` via `rive --verify` & `--publish=local`. `flutter analyze` 0 issues, `flutter test` 38/38 passed. |
| S08D Iterative Physical QA, Signed RC & Sandbox Verification | Ready for TestFlight install (Build 10 succeeded) | Main + Operator | Codemagic `ios-diagnostic` Build 10 (`6b2298d244dc37c22a1c7e85`) succeeded and uploaded to TestFlight (`depouch.ipa`, 38.4 MB, Rive native symbols verified). Ready for operator to unlock `Austin's iPhone`, install Build 10 from TestFlight, and complete live regression + sandbox purchase verification before cutting final `ios-release` RC (`DEPOUCH_DIAGNOSTICS=false`). |

### Sprint S09 — Marketing assets, ASO and website
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S09.1–S09.2 ASO metadata & storyboard | Verified | Subagent (`315cae60`) | Created `docs/ASO_METADATA.md` (verified character limits, compliant copy). |
| S09.4–S09.7 Website upgrade & live Cloudflare deploy | Verified | Subagent (`315cae60`) + Main | Updated `site/index.html` and `docs/ASO_METADATA.md` for subscription-first + 7-day trial disclosure + UNBOUND tactile SOS; deployed Version `3f6b4670-bead-42e7-b1fc-aa09a4551fac` to `https://depouch.app.puphr.com/` (verified HTTP 200). |
| S09.3 Final device screenshots | Blocked (external) | Operator | Requires running verified release candidate on iOS/Android devices/simulators (macOS/physical device). |

### Sprint S10 — Store submission and release verification
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S10.3 App Review notes | Verified | Main | Created `docs/APP_REVIEW_NOTES.md`. |
| S10.1–S10.2 App Store Connect & RevenueCat setup | Verified (metadata & catalog) / Pending pricing & RC sync | Main + Operator | ASC App `6846341479` (`com.puphr.depouch`) localization & subscriptions `com.puphr.depouch.pro.annual` (`6846341669`, `READY_TO_SUBMIT`), `com.puphr.depouch.pro.weekly` (`6846341670`, `READY_TO_SUBMIT`), and newly added `com.puphr.depouch.pro.monthly` (`6848177832`, `ONE_MONTH`, `en-US` localized, awaiting operator pricing approval + review screenshot); RevenueCat `d3127680` (`pro` entitlement, `default` offering) wired with iOS/Android public SDK keys. |
| S10.5 Google Play Console setup & Internal Testing | Verified (config) / Pending assets & SA JSON | Main + Operator | Play App `4974631265424926476` (`com.puphr.depouch`): signed `app-release.aab` released on Internal Testing; `depouch_pro` (`annual` \$24.99/yr, `monthly` \$4.99/mo) active; all 10 App Content declarations (Privacy Policy, Ads, Sign in details, Advertising ID, Government apps, Financial features, Trader status & Terms, Health apps, Target audience 18+, Content ratings IARC, Data safety w/ optional Purchase history) completed; Store settings (`Health & Fitness`, `contact@puphr.com`, `https://depouch.app.puphr.com/`) & Main Store Listing text saved. Remaining: upload Play Service Account JSON to RevenueCat `app910e90f496`, upload Play visual assets (512×512 icon, 1024×500 feature graphic, release screenshots). |

### Sprint S11 — First paying customers and measurement
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S11.1–S11.6 Acquisition plan, capped Apple Ads proposal, privacy-safe funnel | Verified (prepared) / Blocked (activation) | Main | Created `docs/ACQUISITION_PLAN.md`. Paid ads are NOT activated without explicit operator authorization. |

### Sprint S07.8–S07.16 & UNBOUND Rive Motion Sprint
| Item | Status | Owner | Evidence / Notes |
|---|---|---|---|
| S07.8–S07.16 iPad WDA polish, theme contrast, `_DayBar` maxWidth, `ResponsiveCenter`, platform store copy & singularization | Verified (automated) | Main | Updated `app_theme.dart`, `main_shell.dart`, `progress_charts.dart`, `responsive_center.dart`, `habit_atlas_canvas.dart`, `today_tab.dart`, `progress_tab.dart`, `paywall_screen.dart`, `settings_screen.dart`. |
| UNBOUND Motion System (`rive: 0.15.0-dev.6`, `rive_native: 0.2.0-dev.6`) | Verified (runtime, `.riv` assets & tests) / Pending iOS CI | Main + Puphr Motion | Implemented `lib/motion/` (`RiveRuntimeService`, `DepouchMotionView`, `DepouchMotionContracts`, `MotionDiagnostics`, `MotionGalleryScreen`, fallbacks) + integrated all 12 artboard contracts across `TodayTab`, `SosSheet` (incl. `UNRAVEL`/`DISPERSE`/`RIPPLE`/`UNBIND`), `HabitAtlasCanvas`, `HabitsTab`, `ProgressTab`, `OnboardingScreen`, `PlanTab`. Generated all 5 `.riv` bundles in `assets/rive/` (`depouch_atlas.riv`, `depouch_hud.riv`, `depouch_shaders.riv`, `depouch_signatures.riv`, `depouch_splash.riv`, verified `RIVE` headers). `flutter analyze` (0 issues), `flutter test` (32/32 passed). Remaining: commit/push, run Codemagic iOS IPA (`ios-release` w/ SwiftPM + `nm -gU` symbol check) + physical iPad QA. |
| Sprint S12 — Habit Association Visualizations & Image Assets | Verified | Main | Generated 13 UNBOUND PNG assets in `assets/habits/` (12 seeded routines + `routine_custom.png`), registered in `pubspec.yaml`, implemented `lib/widgets/habit_association_visuals.dart` (`HabitAssetResolver`, `RoutineAvatar`, `RoutineProgressionStepper`, `ExperienceRatioBar`, `HabitAssociationBreakdownCard`), integrated into `HabitsTab`, and verified with `test/habit_association_visuals_test.dart` (`flutter analyze` 0 issues, `flutter test` 35/35 passed). |
