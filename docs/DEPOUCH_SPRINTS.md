# DePouch — Production Sprints

**Repository:** `AustinTO/DePouch`  
**Application identifier:** `com.puphr.depouch` (verify existing registrations before changing anything)  
**Objective:** Ship a reliable, competitively differentiated nicotine pouch reduction and cessation app, with working purchases, approved store listings, and a measurable customer acquisition funnel.

## 1. Agent operating instructions

This document is the execution backlog, not a request for another specification. Start with the first incomplete sprint and implement it. Inspect the current repository before assuming any item is missing. The prior audit was based on commit `3f67efd54725d5a0da4f3c7c9c467cf6ac3690c4`; newer work takes precedence.

- Reuse existing Puphr Flutter, RevenueCat, Codemagic, Cloudflare, store tooling and authenticated sessions when applicable. Verify app-specific identifiers, permissions and configuration. Never copy another app's credentials or product IDs.
- Keep changes incremental and reviewable. Coordinate parallel agents through separate branches/worktrees and explicit file ownership. Do not overwrite another agent's work or force-push shared branches.
- Keep `docs/IMPLEMENTATION_STATUS.md` as a concise ledger: sprint/item status, owner, branch, commit, evidence, tests, unresolved blockers and next action. Use `Not started`, `In progress`, `Blocked`, or `Verified`.
- Before marking an item verified, implement it, run appropriate tests, and inspect the resulting workflow. A screenshot, mock, compile success or TODO is not proof of completed functionality.
- Run `dart format`, `flutter analyze`, and relevant `flutter test` suites before integrating changes. Maintain deterministic fixtures and tests for all business rules. Record actual commands and results, including failures.
- Resolve critical regressions before proceeding. Continue independent tasks when an external blocker exists; record its exact cause and required intervention.
- No unnecessary architecture rewrites, accounts, social feeds, LLM inference, wearable integrations or new paid infrastructure. Keep sensitive behavioral information local by default.
- **Rive, Freedom Worlds and elaborate motion design are entirely out of scope for these sprints.** Do not add the Rive dependency, build animation infrastructure or spend time designing those features. Use polished native Flutter components and ordinary lightweight transitions where useful. Revisit Rive only after all sprints below are completed and the core product is submitted.
- Do not make spending commitments, alter commercial agreements or publish advertising campaigns without authorization. Use existing authorized release workflows for submission.

## 2. Sprint overview

| Sprint | Outcome | Dependencies | Priority |
|---|---|---|---|
| S00 | Audit, build and release infrastructure | None | P0 |
| S01 | Reliable tracking and accurate calculations | S00 | P0 |
| S02 | Competitive core experience and onboarding | S01 | P0 |
| S03 | Working subscriptions and real premium gates | S00; integrate with S02–S05 | P0 |
| S04 | Adaptive reduction planning | S01–S02 | P0 |
| S05 | Habit Atlas and Freedom Rehearsals | S01–S02, S04 interfaces | P0 |
| S06 | Craving intelligence, radar and setback support | S01–S02, S05 | P0 |
| S07 | Product polish, convenience and privacy | S02–S06 | P0/P1 |
| S08 | Release candidate QA | S01–S07 | P0 |
| S09 | Store assets, ASO and website | Start after S00; finalize after S08 | P0 |
| S10 | Store submission and release verification | S03, S08, S09 | P0 |
| S11 | First paying customers and measurement | Prepare during S09; activate after availability | P0 |

P0 = required for release or commercial readiness. P1 = valuable but deferrable only if the remaining release is competitive and truthful. A deferred item must have a recorded reason and must not be advertised.

Recommended parallel lanes: foundation/core (S01–S02), payments (S03), behavioral system (S04–S06), and store/web research (early S09). Integrate against agreed interfaces rather than creating competing implementations. Each sprint may span more than one agent session; do not treat estimated work as a reason to skip verification.

---

## S00 — Baseline audit and release infrastructure

**Goal:** Establish a reproducible baseline and eliminate release infrastructure surprises early.

- [ ] S00.1 — Inspect branches, recent commits, source, tests, dependency constraints and existing documentation. Verify which prior findings remain valid. Record the audited commit.
- [ ] S00.2 — Run dependency resolution, analysis, tests and a development build. Record failures and correct foundational build issues. Verify toolchain/SDK compatibility.
- [ ] S00.3 — Inspect existing Codemagic workflow, signing groups, certificates/profiles, build numbering and App Store Connect integration. Check actual build history where access exists.
- [ ] S00.4 — Verify ASC and Play app registrations, `com.puphr.depouch`, current submission status, existing subscription products, and the website's currently referenced Apple ID `6846341479`. Do not create duplicate registrations.
- [ ] S00.5 — Correct Android release debug signing using the established Puphr production signing workflow. Verify signed artifact identity without exposing secrets. Check applicable Play testing requirements early.
- [ ] S00.6 — Verify Cloudflare Worker deployment, custom domain, privacy/support URLs and public availability. Inspect `site/`.
- [ ] S00.7 — Inspect reusable Puphr components for storage, notifications, purchase handling and CI. Reuse only compatible pieces.
- [ ] S00.8 — Compare current competitor listings, pricing, features and recurring reviews: Pouch Buddy, Pouched, Pouch Taper, UNDONE, Unpouched, ZeroPouch, Lowdown and relevant cessation apps. Verify that products still exist. Record links and dates in `docs/COMPETITIVE_MATRIX.md`; distinguish advertised features from hands-on verification.

**Acceptance:** Reproducible development build; baseline test results; verified identifiers or explicit access blockers; known signing and store requirements; concise competitive matrix; initialized implementation ledger. External store access blockers must not halt unrelated implementation.

## S01 — Data foundation and correctness

**Goal:** Make all tracking, plans and progress trustworthy before building intelligence.

### Event storage and migration

- [ ] S01.1 — Replace aggregate-only logging with transactional, versioned local persistence (SQLite or an equivalent proven local database). Define stable IDs and schemas for pouch events, product profiles, craving/coping sessions, daily confirmations, habit contexts, routine experiences, plans/revisions, daily targets and rehearsals. Avoid overengineering unused fields.
- [ ] S01.2 — Store timestamps, local calendar context, labeled nicotine strength (fractional/custom), optional product, estimated cost and optional trigger/context. Support multiple strengths and products per day. Snapshot relevant product attributes so later edits do not rewrite history.
- [ ] S01.3 — Migrate existing `PouchProfile` and `DailyLog` data non-destructively. Preserve legacy daily aggregates without inventing precise timestamps; prevent double counting. Make migration idempotent and recoverable after interruption.
- [ ] S01.4 — Implement atomic logging, editing, deletion, undo and retrospective entries. Ensure rapid taps and app restarts do not lose or duplicate writes.
- [ ] S01.5 — Represent complete tracked days, partially tracked days, confirmed zero-use days and untracked days explicitly. Allow corrections to confirmations; never infer abstinence from missing data.

### Calculations and health information

- [ ] S01.6 — Correct `taper_engine.dart` and dependent metrics: count and labeled mg separately, use valid baseline periods, distinguish estimated savings from actual spending, exclude untracked days from confirmed achievements and avoid full-day savings before day completion. Preserve historical baseline/target versions.
- [ ] S01.7 — Separate time on plan, time since last reported pouch, within-target streaks and confirmed nicotine-free streaks. Handle unknown last use, previous quitting, other nicotine use if reported, local midnight, time zones and DST consistently.
- [ ] S01.8 — Correct the day-zero taper discontinuity and invalid inputs; ensure deterministic targets do not unexpectedly rise. Support zero baseline and tracking-only mode.
- [ ] S01.9 — Remove arbitrary clinical dependence scores and biological healing percentages driven by onboarding date. Replace with descriptive habit assessments, behavioral milestones, sourced educational information and optional self-reported sleep, mood, oral comfort and concentration. Clearly differentiate smoking research from pouch-specific evidence. Never equate labeled nicotine content with absorbed dose or promise recovery timelines.
- [ ] S01.10 — Implement versioned export/import, confirmed reset/deletion and data integrity handling. Validate imports before committing; preserve original data if import fails. Document storage and backup behavior.

**Acceptance tests:** Legacy migration twice produces identical results; no fabricated timestamps; missing days do not inflate savings or streaks; confirmed zero-use days are recognized; mixed-strength records calculate correctly; rapid logging survives restart; edits recalculate dependent metrics; midnight/DST and plan revisions are tested; malformed data fails safely.

## S02 — Competitive core experience

**Goal:** Deliver a complete, easy-to-use tracker that stands on its own.

- [ ] S02.1 — Establish four primary tabs: **Today**, **Plan**, **Habits**, **Progress**. Settings must be accessible; every screen has a clear return path. Avoid dead-end routes.
- [ ] S02.2 — Today: one-tap default pouch logging, quick strength/product switching, immediate undo, last-pouch timer, count/mg targets, over-target handling, a compact progress summary and prominent Craving SOS. Optional insertion/removal tracking must not complicate logging.
- [ ] S02.3 — History: daily event list, retrospective entries, editing/deletion, customizable product profiles, pricing and currency. Context tagging is optional, never a mandatory interruption.
- [ ] S02.4 — Progress: daily/weekly/monthly charts, actual versus target, pouch count, labeled mg, intervals between recorded uses, estimated savings, confirmed streaks and trigger frequency. Calendar clearly differentiates missing, partial, confirmed zero, within-target and over-target days. Charts handle sparse data without inventing values.
- [ ] S02.5 — Basic Plan: initial strategy selection, manual targets, schedule preview and editing. Build against the interfaces needed for S04; do not implement a second competing planning engine.
- [ ] S02.6 — Basic Habits: routine selection, recorded context history and accessible entry points for S05/S06.
- [ ] S02.7 — Improve SOS: gentle breathing, adjustable delay timer, urge surfing, grounding, brief movement, replacement rituals, personal reminders and short distraction exercises. Record optional intensity/outcome. Immediate support is free. Offer non-distracting guidance for situations requiring attention; do not encourage interactive exercises while driving.
- [ ] S02.8 — Onboarding: support tracking-first, gradual reduction, immediate cessation and already-quit users. Collect baseline, strength, price, goal, routine associations, motivation, pace and optional reminders progressively. Back navigation, editable answers, validation and useful defaults are mandatory. Show personalized value before payment; reach an actionable Today screen quickly.
- [ ] S02.9 — Local reminders: daily/evening check-in, user-selected targets, weekly review and selected routine reminders. Include opt-in permission requests, quiet hours, frequency limits and discreet wording. Schedule correctly after time-zone changes and cancellation.

**Acceptance:** Fresh install through onboarding, logging, undo, editing, viewing history, creating a basic plan and using SOS works without an account or network. Logging takes one tap with a configured default. Core navigation and accessibility tests pass. No fabricated progress on empty profiles.

## S03 — Production monetization

**Goal:** Fix subscription lifecycle and ensure customers have a real reason to pay. Start in parallel with S02 where possible; finalize feature gates as S04–S06 land.

- [ ] S03.1 — Inspect existing store products, including prior code IDs `com.puphr.depouch.pro.weekly` and `com.puphr.depouch.pro.annual`. Verify what is actually registered or sold. Preserve existing purchased entitlements; do not silently replace products.
- [ ] S03.2 — Replace persisted local `isPro` as the authority with verified entitlements, preferably RevenueCat using established Puphr patterns. Configure app-specific public SDK keys, offering, product mapping and entitlement. Do not expose server secrets or introduce unnecessary user accounts.
- [ ] S03.3 — Implement a centralized access policy, observable entitlement states and bounded offline handling. Distinguish loading, active, inactive, pending and unknown states. Handle expiry, refunds, revocation, grace periods and billing retries according to store/RevenueCat status. Never turn a restored or purchased event alone into permanent access.
- [ ] S03.4 — Propose launch pricing of $4.99/month and $24.99/year with a seven-day eligible annual trial; verify against actual product setup and competitor evidence. Treat these as proposed commercial settings, not existing prices. Do not change live pricing or retire sold products without authorization.
- [ ] S03.5 — Build a truthful, contextual paywall after showing personalized value. Retrieve localized prices, billing period and actual offer eligibility; remove hardcoded trial promises and discounts. Clearly disclose renewal, trial conversion, restore and subscription management, Terms and Privacy. Handle unavailable products with retry and an accessible free path. Close the paywall correctly upon verified purchase.
- [ ] S03.6 — Free: basic logging/editing, history/savings, manual targets, basic Habit Atlas, immediate SOS, essential cessation resources, export and deletion. Pro: adaptive plans, personalized rehearsals, advanced atlas/radar, coping insights/experiments, advanced reports and intelligent reminders. Gate actual functionality consistently; never charge for placeholders or remove access to a user's historical data.
- [ ] S03.7 — Test real sandbox purchases/restoration, cancellation, pending transactions, errors, expiry, refund/revocation scenarios, reinstallation, offline launch and returning to the app from store management. Verify both stores where available; distinguish mock tests from sandbox/device results.
- [ ] S03.8 — Review privacy disclosures and SDK data collection. Ensure sensitive habit data is not passed to RevenueCat or advertising SDKs.

**Acceptance:** Store products load with correct localized pricing, a verified test purchase unlocks real Pro functionality, restore succeeds, expired/revoked access is reconciled, free workflows remain usable, and no local boolean grants indefinite premium access. Record verified product IDs and test evidence. Recheck all gates during S08.

## S04 — Adaptive reduction planning

**Goal:** Replace the fixed linear schedule with transparent, user-controlled adaptation.

- [ ] S04.1 — Support tracking-only, gradual pouch-count reduction, strength-aware tracking/reduction, optional spacing goals, target-date quitting, immediate cessation and post-quit maintenance. Permit appropriate combinations without an overwhelming setup.
- [ ] S04.2 — Implement a deterministic recommendation service using confirmed baseline, recent recorded behavior, adherence, craving intensity, difficulty, chosen pace, routine evidence and plan history. Use explicit missing-data rules and minimum evidence thresholds.
- [ ] S04.3 — Generate explainable proposals: maintain a target longer, extend goal date, review strategy, practice an easier routine or transition to maintenance. Require user approval for material changes. Do not automatically prescribe strengths, raise exposure targets or claim clinical validation. Offer appropriate professional support resources for users who need help.
- [ ] S04.4 — Implement editable schedules, actual versus target charts, goal date, estimated projections, weekly check-in and plan revision history. Preserve past targets and achievements when revising future targets.
- [ ] S04.5 — Integrate recommendations with Today, Plan and Pro access. Save accepted/rejected decisions and reasons. Provide a manual alternative when evidence is insufficient.

**Acceptance:** Tested profiles with different histories yield appropriately different recommendations; insufficient data does not trigger aggressive changes; rejected proposals do not mutate the plan; accepted revisions preserve historical metrics; target scheduling is deterministic and explainable. Users can change strategy without resetting data.

## S05 — Habit Atlas and Freedom Rehearsals

**Goal:** Implement the main product differentiator: reclaiming specific recurring situations, not just counting nicotine-free days.

### Habit Atlas

- [ ] S05.1 — Seed editable routine templates (coffee, commute, work, studying, gaming, meals, socializing, stress, boredom, waking, breaks, bedtime) and support custom contexts. Populate from onboarding, optional logging tags and check-ins. Distinguish actual routine exposures from mere nicotine events.
- [ ] S05.2 — Track routine experiences: occurrence, nicotine use/no use/unknown, optional craving intensity, difficulty, coping strategy, importance and practice objective. Missing reports are not successful exposures.
- [ ] S05.3 — Implement evidence-based progression states: discovering, identified, practicing, building confidence, reclaimed, maintaining. Make thresholds configurable and testable. For an initial product rule, require multiple explicitly confirmed nicotine-free experiences across separate days before marking a routine reclaimed; expose the basis of the status. Do not claim clinical extinction of a habit. Preserve historical achievements while allowing current confidence to reflect recent experiences.
- [ ] S05.4 — Build a distinctive interactive native Flutter atlas (network/constellation or similar), backed by real routine data. Use standard Flutter drawing/layout and lightweight transitions, not Rive. Provide an accessible list alternative. Selecting a node reveals recent history, evidence, successful strategies, next objective and edit controls. Handle many custom routines gracefully.

### Freedom Rehearsals

- [ ] S05.5 — Create versioned rehearsal templates for practical nicotine-free routine experiences and replacement rituals. Select achievable challenges from current routines, difficulty, previous outcomes, personal preferences and plan context. Avoid repeatedly recommending the hardest trigger.
- [ ] S05.6 — Allow accept, modify, postpone, skip, replace and complete. No punitive streak loss for skipping. Optional reminders must respect S02 preferences.
- [ ] S05.7 — Collect brief optional completion feedback: outcome, nicotine use, craving intensity, difficulty and what helped. Feed results into routine state and the planning service. A skipped/unanswered rehearsal remains unknown, not a failure or success.
- [ ] S05.8 — Show an actionable current rehearsal on Today, plus history and routine-specific objectives in Habits. Make the premium difference tangible without disabling basic Atlas functionality.

**Acceptance:** A user can create a routine, accept a relevant rehearsal, record an outcome and observe a real update to the Atlas and future recommendations. Repeated confirmed experiences advance appropriate state; missing data does not; setbacks retain historical achievement. Complete workflow works offline and has unit/widget coverage.

## S06 — Craving intelligence, Craving Radar and setback recovery

**Goal:** Learn from individual coping experiences and proactively support difficult routines without cloud inference.

- [ ] S06.1 — Expand `CopingSession` capture: optional context, before/after craving intensity, strategy, completion, helpfulness, subsequent reported nicotine use and follow-up. Preserve unknown answers; allow custom strategies. Keep questionnaires optional and fast.
- [ ] S06.2 — Build a personal coping playbook grouped by context and strategy. Show sample size, observed outcomes, recent experience and limitations. Apply minimum evidence thresholds and a conservative ranking method (e.g., smoothed success rates); do not represent observational comparisons as clinical effectiveness. Do not silently interpret nonresponse as failure.
- [ ] S06.3 — Recommend coping strategies using context, past outcomes, user preference and availability. Explain recommendations. Allow override and voluntary experiments comparing different strategies; collect feedback for later recommendations. New users get sensible non-personalized options until evidence accumulates.
- [ ] S06.4 — Implement Craving Radar using local time/day-of-week patterns, recorded use and cravings, routine definitions and recent changes. Show recurring reported high-risk windows and evidence level, not medically calibrated probabilities. Separate nicotine-use patterns from directly reported cravings. Test sparse data, changing routines and weekday/weekend differences.
- [ ] S06.5 — Optional anticipatory notifications ahead of recurring situations; frequency limits, quiet hours, sensitivity and individual routine opt-outs. No background location or invasive permissions. No interactive prompts requiring attention while driving.
- [ ] S06.6 — Implement optional setback reflection: context, what happened, intensity, attempted coping, what might help and plan manageability. Feed evidence back into rehearsals, playbook and plan proposals. Keep abstinence timers honest but preserve cumulative achievements and earlier nicotine-free periods.
- [ ] S06.7 — Integrate playbook, radar, setback workflow and advanced reports across Habits, Today and Plan. Pro features must use actual data, including clear cold-start states rather than demo insights.

**Acceptance:** Distinct synthetic histories generate distinct contextual recommendations; small samples display limitations; no missing response is fabricated; radar identifies documented recurring windows; reminders honor preferences; setbacks modify suggestions without erasing cumulative progress. Immediate SOS remains free and functional offline.

## S07 — Polish, native convenience and privacy

**Goal:** Make the implemented app feel finished and effortless in daily use. No Rive or Freedom Worlds.

- [ ] S07.1 — Refine the existing visual identity: consistent typography, color, spacing, accessible contrast, meaningful data visualization and clear primary actions. Maintain cohesive dark/light behavior as appropriate. Use purposeful Flutter-native transitions and haptics only; respect reduced motion.
- [ ] S07.2 — Audit every screen for clipping, keyboard handling, safe areas, navigation, loading/error/empty states, large text, screen readers, touch targets and tablet layouts. Fix usability problems, not just screenshots.
- [ ] S07.3 — Simplify Today: logging and SOS remain immediately visible; surface one or two relevant personalized insights rather than all available metrics. Ensure Atlas and charts remain usable with sparse data and large histories.
- [ ] S07.4 — Implement at least a useful home-screen widget/quick action for logging or glanceable progress where practical. Use app-specific native extension identifiers and shared-storage security. Widget data must agree with app data and respect privacy. Lock-screen variants and additional shortcuts are P1 if they threaten submission.
- [ ] S07.5 — Audit local storage protection, backup exclusions where appropriate, import/export warnings, deletion completeness and sensitive notification previews. Optional biometric locking is P1. Ensure analytics, SDK metadata and crash logs contain no individual consumption, craving details, sensitive notes or routine labels.
- [ ] S07.6 — Review educational content and cessation support links. Include credible sources and appropriate disclaimers; no guarantee of quitting, unsupported medical diagnosis or tobacco promotion.
- [ ] S07.7 — Create deterministic demo fixtures for marketing and QA, segregated from production user data. No hidden premium bypass in release builds.

**Acceptance:** Real app screens look coherent and work at representative device sizes and accessibility settings. No obvious overflow or dead-end navigation. Native features shipped are functional; deferred P1 items are documented and absent from marketing claims. Privacy disclosures match implementation.

## S08 — Release candidate QA and competitive verification

**Goal:** Produce a release candidate backed by reproducible evidence rather than assertions.

- [ ] S08.1 — Run the full formatting, analysis and test suite. Cover migration, rapid writes, mixed strengths, historical edits, midnight/DST, missing days, baseline/target revisions, plan adaptation, Atlas states, rehearsals, coping comparisons, radar confidence, notifications, setback handling and entitlement gating.
- [ ] S08.2 — Add integration tests for fresh install, onboarding, logging/edit/undo, plan changes, Atlas/rehearsal completion, SOS, personalized insights, paywall, export/delete and offline restart. Test large text, small screens and tablet layouts.
- [ ] S08.3 — Test production-equivalent builds on physical iOS and Android devices where available. Include clean install, upgrade from existing data, offline use, foreground/background, notifications, widgets, storage, and purchase/restore. Record device, OS, build number and result. If access is missing, document the precise physical QA blocker rather than claiming success.
- [ ] S08.4 — Build signed IPA/AAB using established CI. Verify version/build number, app identifiers, production config, included features and actual CI results. Upload to TestFlight/internal testing as appropriate. Install the resulting release candidate and repeat smoke tests.
- [ ] S08.5 — Revalidate S03 against actual products and sandbox results; check gating for every premium entry point and expired/unknown/offline entitlement states.
- [ ] S08.6 — Update competitive matrix against implemented features, not planned features. Classify remaining gaps as release blocker, near-term or optional. Resolve material weaknesses in daily usability and core differentiation.
- [ ] S08.7 — Verify health claims, privacy, purchase terms, support URLs and no sensitive analytics leaks. Re-run tests after fixes.

**Release gate:** No known critical crash, data loss, inaccurate progress, broken purchase flow, misleading health claim or incomplete core differentiator. Required tests pass; physical QA and signed release are verified. Do not submit a known-broken build. Document unresolved external blockers and do not mislabel them as completed.

## S09 — Marketing assets, ASO and website

**Goal:** Create a credible store presentation and high-intent acquisition funnel. Start research/website tasks early; finalize screenshots using the verified release candidate.

- [ ] S09.1 — Validate keywords using existing Puphr Signal, Apple Ads and Google Ads data where available. Investigate quit nicotine pouches, pouch tracker, taper, cravings, withdrawal, savings and snus cessation intent. Verify demand and competitor difficulty; do not invent traffic or keyword metrics. Follow trademark and platform policies.
- [ ] S09.2 — Proposed App Store title: `DePouch: Quit Nicotine Pouches` (verify character limit and availability). Subtitle: `Taper, Track & Beat Cravings`. Main positioning: **Quit the habit, not just the pouch.** Emphasize actual adaptive plans, routine reclamation, private tracking and personalized coping support. Write honest descriptions, keywords and release notes for both stores.
- [ ] S09.3 — Capture real functional screenshots using coherent demo data. Compose a strong sequence: take control; personalized plan; instant logging; Habit Atlas; Freedom Rehearsals; coping playbook; Craving Radar and progress; privacy/setback support. Create required iPhone/iPad/Android sets with platform-appropriate dimensions. Use polished typography and consistent composition; never generate fake app screens or advertise deferred features.
- [ ] S09.4 — Improve existing `site/` Cloudflare Worker rather than rebuilding unnecessarily. Add responsive landing page, real screenshots, verified store links and useful calculators (pouches/day, custom labeled strength, price, container size, currency). Correct fixed 15-pouch assumption and misleading absorbed-dose or recovery language.
- [ ] S09.5 — Add useful interactive reduction-plan preview (user-controlled, not medical prescription), free craving timer and a focused set of high-intent educational pages: quitting pouches, withdrawal, tapering, quitting snus, trigger management, replacement strategies and FAQ. Cite credible sources. Avoid thin repetitive SEO pages and unsupported comparisons.
- [ ] S09.6 — Verify support contact, privacy policy, terms, canonical URLs, sitemap, robots, Open Graph, structured data and accessible mobile layout. Confirm actual public Apple/Play links; do not imply availability before release.
- [ ] S09.7 — Deploy through existing Puphr Cloudflare infrastructure, verify live routes and calculator outputs, check indexing setup and implement privacy-respecting aggregate conversion measurement. Do not send health or behavioral records to ads platforms.

**Acceptance:** Real screenshot sets and compliant metadata are ready to upload; website is deployed and verified; calculators are correct; links and policies work; keyword decisions have evidence or explicit uncertainty. No marketing claims for unimplemented functionality.

## S10 — Store submission and release verification

**Goal:** Complete actual review submission, not merely upload a build. Verify current store requirements using official documentation and account interfaces.

- [ ] S10.1 — ASC: verify existing registration, agreements, tax/banking status, app ID, bundle ID, version/build, subscription group/products, introductory offers, review screenshots, metadata, age rating, privacy declarations, encryption answers, support/privacy/terms URLs and availability. Account-owner actions must be documented if needed.
- [ ] S10.2 — Select the tested build. Include required initial subscription products with the version submission. Verify current App Review requirements and record any special review instructions.
- [ ] S10.3 — Prepare concise review notes: adult nicotine cessation/reduction purpose, local/account-free operation, how to access main features and premium, testing instructions and accurate source/health information as applicable. No tobacco product promotion.
- [ ] S10.4 — Prepare a physical-device screen recording if required or helpful: launch, onboarding, logging, plan, Atlas, rehearsal, SOS, insights, premium flow and settings/data deletion. Use the actual build; provide a compatible recording/link through the authorized review workflow.
- [ ] S10.5 — Play: verify production-signed AAB, Billing products/base plans/offers, Data Safety, Health apps declaration, content rating, target SDK, required test tracks, store listing, privacy/support and production eligibility. Submit to the correct track when eligible. If mandatory testing prevents production, start the permitted track and document the exact remaining requirements.
- [ ] S10.6 — Submit via existing authorized tools. Record actual submission status, date, app/version/build identifiers, included products and outstanding reviewer requests. Do not equate TestFlight/internal upload with submission.
- [ ] S10.7 — When review responses are available, triage and fix legitimate blockers, verify the replacement build, update metadata/notes and resubmit appropriately. Verify public availability and purchase products after approval; update website CTA links. Keep pending external review distinct from agent work completion.

**Acceptance:** Verified submission on each eligible store, including required purchase products; exact evidence of status and documented account/review/testing blockers. Approval/publication is an external outcome and must not be fabricated or treated as guaranteed.

## S11 — First paying customers and conversion optimization

**Goal:** Establish an evidence-driven path to the first 10 paying customers without wasting the marketing budget.

- [ ] S11.1 — Prepare acquisition before approval: high-intent store metadata, helpful indexed web tools, educational short videos showing actual app workflows, and authentic community participation consistent with community rules. No spam, fabricated testimonials or tobacco promotion.
- [ ] S11.2 — Verify current advertising eligibility for cessation apps. Prepare a small exact-match campaign proposal (e.g., $5/day, capped initial test), high-intent terms, negative keywords, regions, creatives, landing page and stop rules. Do not activate paid ads without authorization.
- [ ] S11.3 — Instrument store impressions, page views, installs, onboarding completion, first useful action, paywall exposure, trials, paid conversions, refunds and renewals using store/RevenueCat reports and minimal privacy-preserving product measurement. Do not send individual habit, craving, routine or health data to advertising systems; review consent/disclosures for any off-device analytics.
- [ ] S11.4 — Establish baseline funnel and initial targets: 100 qualified installs, first 10 paying customers, strongest acquisition channel, primary onboarding and paywall drop-offs. These are goals, not projections or acceptance requirements dependent on external customer behavior.
- [ ] S11.5 — Calculate net revenue per paying customer and acquisition cost using actual store proceeds, trial conversion, refunds and retention when available. Do not assume annual renewal or lifetime value. Avoid scaling campaigns before there is sufficient evidence of viable economics.
- [ ] S11.6 — Prepare an iteration backlog based on actual feedback: fix friction, improve store conversion, adjust paywall/value communication and refine the most-used features. Prioritize fixes affecting paid conversion and retention.

**Acceptance:** Acquisition materials and measured funnel are ready; an authorized test is configured or its activation blocker is documented; live availability and reporting are checked when possible. Actual customers and revenue are recorded only when verified.

---

## 3. Scope and final definition of done

The initial release must include reliable event tracking, honest progress, competitive history/insights, adaptive planning, functional Habit Atlas and Freedom Rehearsals, personalized coping recommendations, Craving Radar, supportive setback handling, working subscriptions, local reminders, a polished interface and a deployed acquisition website.

The release may defer secondary widget variants, optional biometric lock, extensive localization, wearables, sync and additional content. Document all deferrals. **Rive and Freedom Worlds are not part of this backlog at all.** Do not add them back during implementation. Once the above sprints are complete, a separate motion-design sprint can be planned against the stable application.

For final handoff, provide a concise release report: audited and shipped commit SHAs, completed/blocked sprint IDs, tests and physical devices actually used, remaining known issues, competitive matrix, verified product IDs/prices, build numbers, signing and submission evidence, website URL, acquisition experiment and exact manual actions still needed.

### Continuation prompt for agents

Read this document and `docs/IMPLEMENTATION_STATUS.md`. Inspect the current branch and changes from other agents. Resume the first incomplete sprint for your assigned lane, verify dependencies, implement its unchecked tasks, run relevant tests, resolve regressions, commit changes and update the ledger with evidence. Do not repeat verified work or generate another implementation plan. Keep Rive and Freedom Worlds out of scope. Continue to the next eligible sprint when practical.
