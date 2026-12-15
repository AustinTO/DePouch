# DePouch — First Paying Customers & Measurement Plan (S11)

**Objective:** Establish a disciplined, privacy-preserving path to the first 100 qualified installs and first 10 paying customers without wasting budget or leaking sensitive behavioral data.  
**Authorization Gate:** No paid ad campaigns or spending commitments are activated without explicit operator approval.

---

## 1. Pre-Approval Organic Acquisition Readiness (S11.1)
- **App Store Optimization (`docs/ASO_METADATA.md`):** High-intent title (`DePouch: Quit Nicotine Pouches`), subtitle (`Taper, Track & Beat Cravings`), and truthful 8-frame screenshot sequence showcasing real app workflows.
- **Indexed Web Funnel (`https://depouch.app.puphr.com/`):**
  - Customizable Savings & Labeled-Nicotine Calculator (supports 15/20/24/custom cans, fractional mg, 7 currencies).
  - Interactive Reduction-Plan Preview & free on-page Craving Timer.
  - Three high-intent educational guides (`how-to-quit-nicotine-pouches`, `nicotine-pouch-withdrawal-and-tapering`, `manage-triggers-and-cravings`) with `sitemap.xml`, `robots.txt`, and `FAQPage` JSON-LD.
- **Short-Form Product Demos:** 20–35s vertical screen recordings of real workflows (1-tap log + undo, Habit Atlas node reclamation, 60s Craving SOS) — no fabricated testimonials or tobacco brand promotion.

## 2. Proposed Paid Search Test (Requires Authorization — S11.2)
- **Policy check:** Cessation / self-help wellness apps must avoid tobacco/nicotine sales claims and medical cure claims; Apple Ads (App Store Search Ads) allows health/habit cessation apps when store metadata is compliant.
- **Proposed Capped Test (NOT ACTIVE):**
  - Channel: Apple Ads Exact Match (US/CA/UK/SE).
  - Budget: **\$5/day**, hard cap **\$100 total** (20 days max).
  - Exact-match high-intent keywords: `[quit nicotine pouches]`, `[nicotine pouch tracker]`, `[pouch taper app]`, `[stop nicotine pouches]`, `[quit snus app]`.
  - Negative keywords: `buy`, `shop`, `coupon`, `flavors`, `wholesale`, `review`, `free sample`, `near me`.
  - Stop rules: Pause any keyword with > \$20 spend and 0 installs, or > 30 installs and 0 trial/paid starts.

## 3. Privacy-Preserving Funnel Instrumentation (S11.3)
- **Zero behavioral data to ad networks:** Individual pouch counts, mg, cravings, triggers, and routine labels stay strictly on-device in SQLite and are NEVER sent to RevenueCat or ad platforms.
- **Aggregate measurement sources:**
  - Store impressions, product page views, and installs: App Store Connect Analytics & Google Play Console.
  - Trial starts, paid conversions, refunds, and renewals: RevenueCat dashboard & StoreKit/Play reports.
  - Web calculator & CTA clicks: Privacy-respecting aggregate Cloudflare Web Analytics (no personal tracking cookies).

## 4. Initial Funnel Targets & Unit Economics Formula (S11.4–S11.5)
- **Initial goals (not projections):** 100 qualified installs -> first 10 paying customers.
- **Net revenue calculation (verified post-launch only):**
  - `Net Proceeds = Gross Store Revenue × (1 - Store Fee [15% Small Business Program]) - Refunds`
  - `Effective CAC = Total Ad Spend / Verified Paying Customers`
  - Do NOT assume annual renewal or LTV until real 30-day refund and renewal cohorts exist.

## 5. RevenueCat Pricing & Experiment Readiness (S03B — Inactive Until Traffic Supports)
| Configuration | Weekly | Monthly | Annual |
|---|---:|---:|---:|
| Value | \$2.99 | \$4.99 | \$24.99 |
| **Baseline (Proposed Launch)** | **\$3.99** | **\$7.99** | **\$29.99** (7-day trial) |
| Premium | \$4.99 | \$9.99 | \$39.99 |

- **Planned Controlled Experiments (one at a time, post-launch):**
  1. Subscription-first versus freemium access (`access_policy` remote metadata), holding prices constant.
  2. Annual \$29.99 versus \$39.99, holding access model and other prices constant.
  3. Lower-price configurations (Value tier) where justified.
  4. Three subscription options versus two (`show_three_plans` remote metadata).
  5. Seven-day versus fourteen-day annual trials.
  6. Personalized savings versus behavioral transformation messaging (`headline_variant` remote metadata).
- Optimize for net revenue per install, paid conversion, trial-to-paid conversion, retention, refunds, and user experience. Never transmit sensitive nicotine/craving data to monetization or ad services.

## 6. Post-Launch Iteration Backlog (S11.6)
1. Measure onboarding drop-off vs first 1-tap log completion.
2. Compare paywall conversion after onboarding vs contextual feature gates (Adaptive Plan / Habit Atlas / Craving Radar).
3. Implement home-screen quick-log widget (deferred P1 from S07.4 once native extension targets & provisioning profiles are configured in Xcode/Codemagic).
4. Add optional biometric lock (`local_auth`, deferred P1 from S07.5).
