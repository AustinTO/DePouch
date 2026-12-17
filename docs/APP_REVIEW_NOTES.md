# DePouch — App Store & Google Play Review Notes (S10.3)

**App Name:** DePouch: Quit Nicotine Pouches  
**Bundle / Application ID:** `com.puphr.depouch`  
**Apple App ID:** `6846341479`  
**Support URL:** `https://depouch.app.puphr.com/support/`  
**Privacy Policy:** `https://depouch.app.puphr.com/privacy/`  
**Terms of Use:** `https://depouch.app.puphr.com/terms/`  
**Contact:** `contact@puphr.com`

---

## Purpose & Content Policy
- **Adult nicotine cessation & reduction utility:** DePouch helps adult users track, reduce, or stop nicotine pouch usage through structured behavioral tools (daily targets, Habit Atlas routine reclamation, Freedom Rehearsals, and Craving SOS).
- **No tobacco or nicotine product promotion:** DePouch does not sell, advertise, or encourage nicotine or tobacco products. All product labels are user-entered for personal reduction tracking.
- **Non-medical disclaimer:** DePouch is a personal habit-tracking and behavioral wellness tool. It does not provide medical advice, clinical diagnosis, or guaranteed recovery timelines, and explicitly distinguishes labeled nicotine content from absorbed dose. Educational links cite CDC and NIH/NCI Smokefree.gov resources.

## Account-Free & Privacy-First Operation
- **No login required:** All user logs, routines, plans, coping sessions, and reflections are stored locally on the device in SQLite.
- **No sensitive behavioral telemetry:** Individual consumption logs, cravings, and routine labels are never transmitted to advertising networks or RevenueCat.
- **Data ownership:** Free JSON export, validated JSON import, and one-tap confirmed local data deletion are available in `Settings -> Data & Privacy`.

## How to Test Core & Pro Features
1. **Onboarding & Personalized Plan Reveal:** Complete the 4-step setup (select any strategy such as *Gradual Reduction* or *Tracking Only*, baseline, routines, and pace) to see estimated annual nicotine spend, potential savings, Habit Atlas preview, and matched coping strategies.
2. **Subscription-First Access & Essential Free Support:**
   - **DePouch Pro** unlocks the full daily tracking, Adaptive Reduction Planning, Habit Atlas, Freedom Rehearsals, Craving Radar, and Anticipatory Reminders.
   - **Always-Free Essential Access (Never Gated):** **Craving SOS** (breathing, delay timer, urge surfing, 4 tactile coping modes, and Driving-safe mode), **Restore Purchases**, **My Data & Privacy** (JSON export/import & one-tap deletion), and **Educational Resources** remain accessible without a subscription.
3. **Today Tab:** Tap the primary **Log** button for 1-tap logging, test **Undo**, test **Confirm Zero-Use / Day Complete**, and open **Craving SOS**.
4. **Plan Tab:** Adjust strategy or today's manual target, and review **Adaptive Proposals** (explainable adjustments requiring explicit user approval once ≥ 4 confirmed tracked days are recorded).
5. **Habits Tab:** Explore the interactive **Habit Atlas** (unified 12-node Rive constellation with integrated routine motifs + accessible List View toggle), tap any routine to inspect evidence or log a routine experience, try **Freedom Rehearsals**, **Personal Coping Playbook**, and **Craving Radar**.
6. **Progress Tab:** View Actual vs Target charts (Count / Labeled mg), status calendar, daily event history (add retrospective entries or delete entries), self-reported wellness ratings, and sourced educational milestones.
7. **Subscriptions (DePouch Pro):**
   - Registered ASC Subscription Group `22695117` ("DePouch Pro"):
     - `com.puphr.depouch.pro.weekly` (`6846341670`) — Proposed US \$3.99/week
     - `com.puphr.depouch.pro.monthly` (to be added) — Proposed US \$7.99/month
     - `com.puphr.depouch.pro.annual` (`6846341669`) — Proposed US \$29.99/year (7-day introductory free trial for eligible customers)
   - Paywall displays live localized StoreKit pricing, renewal terms, verified intro eligibility, Restore Purchases, Terms of Use, Privacy Policy, and Customer Center management in `Settings -> Manage Subscription`.

## Guideline 2.1 Response & Physical-Device Demonstration Checklist
- **Recording Start:** Launch DePouch from the iOS home screen (`LaunchSplash`), complete onboarding, demonstrate personalized plan reveal, open **Craving SOS** (including a tactile coping mode), show the subscription offer with live StoreKit pricing/trial terms, complete a sandbox purchase or restore, and demonstrate 1-tap pouch logging, Undo, Habit Atlas, and Settings -> Manage Subscription.
- **Response Summary:** DePouch is a complete, locally persisted nicotine pouch reduction and cessation companion built with native Rive GPU Canvas animations and StoreKit 2 / RevenueCat subscriptions. No account is required, and all personal logs remain on-device.
