import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/habit_models.dart';
import '../services/entitlement_service.dart';
import '../theme/app_theme.dart';
import '../widgets/habit_atlas_canvas.dart';

/// Truthful, contextual paywall powered by verified store/RevenueCat offers (S03.5).
/// Zero hardcoded trial promises or fabricated discount percentages.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({
    super.key,
    required this.entitlementService,
    required this.yearlyBaselineSpendText,
    required this.onContinueFree,
    this.highlightedFeature,
    this.placement,
    this.isSubscriptionFirstGate = false,
    this.onOpenSos,
    this.onOpenPrivacyData,
    this.onEditPersonalization,
    this.previewContexts = const [],
    this.strategyLabel,
    this.routineCount,
  });

  final EntitlementService entitlementService;
  final String yearlyBaselineSpendText;
  final VoidCallback onContinueFree;
  final ProFeature? highlightedFeature;
  final PaywallPlacement? placement;
  final bool isSubscriptionFirstGate;
  final VoidCallback? onOpenSos;
  final VoidCallback? onOpenPrivacyData;
  final VoidCallback? onEditPersonalization;
  final List<HabitContext> previewContexts;
  final String? strategyLabel;
  final int? routineCount;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  String? _selectedProductId;
  bool _closedOnSuccess = false;
  String? _previewRoutineId;

  @override
  void initState() {
    super.initState();
    widget.entitlementService.addListener(_onEntitlementChanged);
    if (widget.placement != null) {
      widget.entitlementService.loadOffers(placement: widget.placement);
    }
    _syncDefaultSelection();
  }

  List<SubscriptionOffer> _orderedOffers(
    List<SubscriptionOffer> raw,
    RemoteMonetizationConfig config,
  ) {
    final list = List<SubscriptionOffer>.from(raw);
    int rank(SubscriptionOffer o) {
      if (o.productId == EntitlementService.annualProductId ||
          o.billingPeriodLabel == 'year') {
        return 0;
      }
      if (o.productId == EntitlementService.monthlyProductId ||
          o.billingPeriodLabel == 'month') {
        return 1;
      }
      if (o.productId == EntitlementService.weeklyProductId ||
          o.billingPeriodLabel == 'week') {
        return 2;
      }
      return 3;
    }

    list.sort((a, b) => rank(a).compareTo(rank(b)));
    if (!config.showThreePlans && list.length > 2) {
      return list
          .where(
            (o) =>
                o.productId != EntitlementService.monthlyProductId &&
                o.billingPeriodLabel != 'month',
          )
          .toList();
    }
    return list;
  }

  @override
  void dispose() {
    widget.entitlementService.removeListener(_onEntitlementChanged);
    super.dispose();
  }

  void _syncDefaultSelection() {
    final offers = widget.entitlementService.offers;
    if (offers.isEmpty) return;
    if (_selectedProductId != null &&
        offers.any((o) => o.productId == _selectedProductId)) {
      return;
    }
    final annual = offers.where(
      (o) => o.productId == EntitlementService.annualProductId,
    );
    _selectedProductId = annual.isNotEmpty
        ? annual.first.productId
        : offers.first.productId;
  }

  void _onEntitlementChanged() {
    if (!mounted) return;
    _syncDefaultSelection();
    if (widget.entitlementService.isPro && !_closedOnSuccess) {
      _closedOnSuccess = true;
      widget.onContinueFree();
      return;
    }
    setState(() {});
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ent = widget.entitlementService;
    final offers = _orderedOffers(ent.offers, ent.remoteConfig);
    final selectedOffer = offers.where(
      (o) => o.productId == _selectedProductId,
    );
    final activeOffer = selectedOffer.isNotEmpty
        ? selectedOffer.first
        : (offers.isNotEmpty ? offers.first : null);
    final isTransformationVariant =
        ent.remoteConfig.headlineVariant == 'transformation';

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.mintDim,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'DEPOUCH PRO',
                    style: TextStyle(
                      color: AppTheme.mint,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                if (widget.isSubscriptionFirstGate) ...[
                  if (widget.onOpenSos != null)
                    TextButton.icon(
                      onPressed: widget.onOpenSos,
                      icon: const Icon(
                        Icons.favorite_outline_rounded,
                        size: 16,
                        color: AppTheme.cyan,
                      ),
                      label: const Text(
                        'Craving SOS',
                        style: TextStyle(color: AppTheme.cyan),
                      ),
                    ),
                ] else
                  TextButton(
                    onPressed: widget.onContinueFree,
                    child: const Text(
                      'Continue Free',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              widget.highlightedFeature != null
                  ? 'Unlock ${widget.highlightedFeature!.displayName}'
                  : (isTransformationVariant
                        ? 'Reclaim your routines,\nwithout white-knuckling.'
                        : 'Quit the habit,\nnot just the pouch.'),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.5,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.strategyLabel != null && widget.routineCount != null
                  ? 'Your ${widget.strategyLabel} plan (${widget.routineCount} mapped routines) is ready. '
                        'With ${widget.yearlyBaselineSpendText}/yr at stake, DePouch Pro guides your taper, '
                        'rehearsals, and craving playbook.'
                  : 'Based on your baseline (${widget.yearlyBaselineSpendText}/yr), '
                        'DePouch Pro helps you adapt your taper, rehearse tough routines, '
                        'and learn which coping strategies work for you.',
              style: const TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            if (widget.previewContexts.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'YOUR HABIT ATLAS PREVIEW',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: AppTheme.cyan,
                    ),
                  ),
                  if (widget.onEditPersonalization != null)
                    TextButton.icon(
                      onPressed: widget.onEditPersonalization,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(
                        Icons.tune_rounded,
                        size: 14,
                        color: AppTheme.textSecondary,
                      ),
                      label: const Text(
                        'Adjust Plan',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              HabitAtlasCanvas(
                contexts: widget.previewContexts,
                selectedId:
                    widget.previewContexts.any((c) => c.id == _previewRoutineId)
                    ? _previewRoutineId
                    : widget.previewContexts.first.id,
                onSelect: (ctx) => setState(() => _previewRoutineId = ctx.id),
              ),
              const SizedBox(height: 14),
            ],
            if (widget.isSubscriptionFirstGate && widget.onOpenSos != null) ...[
              InkWell(
                onTap: widget.onOpenSos,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.cyan.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.waves_rounded, color: AppTheme.cyan, size: 24),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Try Interactive Craving SOS (Always Free)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Experience UNRAVEL, DISPERSE, RIPPLE, UNBIND & guided breathing right now.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppTheme.cyan),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            const _BenefitRow(
              icon: Icons.auto_graph_rounded,
              title: 'Adaptive Reduction Planning',
              subtitle: 'Explainable weekly proposals tuned to your actual adherence and cravings',
            ),
            const SizedBox(height: 12),
            const _BenefitRow(
              icon: Icons.hub_rounded,
              title: 'Personalized Freedom Rehearsals',
              subtitle: 'Targeted nicotine-free routine challenges that update your Habit Atlas',
            ),
            const SizedBox(height: 12),
            const _BenefitRow(
              icon: Icons.radar_rounded,
              title: 'Craving Radar & Coping Playbook',
              subtitle: 'Spot recurring high-risk windows and rank strategies by your real outcomes',
            ),
            const SizedBox(height: 12),
            const _BenefitRow(
              icon: Icons.notifications_active_outlined,
              title: 'Anticipatory Routine Reminders',
              subtitle: 'Discreet, quiet-hours-aware heads-up before your toughest daily routines',
            ),
            const SizedBox(height: 20),
            if (offers.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Store subscription details are currently unavailable',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.isSubscriptionFirstGate
                          ? 'Craving SOS and local data export/deletion remain available anytime. Check your connection and retry to load DePouch Pro plans.'
                          : 'Core tracking, manual targets, basic Habit Atlas, Craving SOS, and data export are always free.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: ent.isBusy
                                ? null
                                : () => ent.loadOffers(
                                    placement: widget.placement,
                                  ),
                            child: const Text('Retry Loading Plans'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              Column(
                children: [
                  for (final offer in offers) ...[
                    _OfferTile(
                      offer: offer,
                      selected: activeOffer?.productId == offer.productId,
                      onTap: () =>
                          setState(() => _selectedProductId = offer.productId),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: ent.isBusy || activeOffer == null
                        ? null
                        : () => ent.purchaseOffer(activeOffer),
                    child: ent.isBusy
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.black,
                            ),
                          )
                        : Text(
                            activeOffer != null &&
                                    activeOffer.isEligibleForIntroOffer &&
                                    activeOffer.introductoryOfferLabel != null
                                ? 'Continue (${activeOffer.introductoryOfferLabel})'
                                : 'Continue with ${activeOffer?.localizedPrice ?? 'Pro'}',
                          ),
                  ),
                ],
              ),
            if (ent.lastError != null) ...[
              const SizedBox(height: 10),
              Text(
                ent.lastError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.coral, fontSize: 13),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: ent.isBusy ? null : ent.restorePurchases,
                  child: const Text(
                    'Restore Purchases',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                if (widget.isSubscriptionFirstGate &&
                    widget.onOpenPrivacyData != null) ...[
                  const Text(
                    '•',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  TextButton(
                    onPressed: widget.onOpenPrivacyData,
                    child: const Text(
                      'My Data & Privacy',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ] else if (!widget.isSubscriptionFirstGate) ...[
                  const Text(
                    '•',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  TextButton(
                    onPressed: widget.onContinueFree,
                    child: const Text(
                      'Use Free Version',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              activeOffer != null
                  ? 'Subscription (${activeOffer.localizedPrice}/${activeOffer.billingPeriodLabel}) '
                        'automatically renews unless canceled at least 24 hours before the end of the current period. '
                        '${activeOffer.isEligibleForIntroOffer && activeOffer.introductoryOfferLabel != null ? 'Eligible introductory offer (${activeOffer.introductoryOfferLabel}) converts to ${activeOffer.localizedPrice}/${activeOffer.billingPeriodLabel} unless canceled before it ends. ' : ''}'
                        'Manage or cancel anytime in your ${defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS ? 'App Store' : 'Google Play'} account settings.'
                  : 'Subscriptions automatically renew unless canceled in your store account settings at least 24 hours before renewal.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () =>
                      _openUrl('https://depouch.app.puphr.com/terms/'),
                  child: const Text(
                    'Terms of Use',
                    style: TextStyle(fontSize: 11, color: AppTheme.mint),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      _openUrl('https://depouch.app.puphr.com/privacy/'),
                  child: const Text(
                    'Privacy Policy',
                    style: TextStyle(fontSize: 11, color: AppTheme.mint),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTheme.mintDim,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppTheme.mint, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({
    required this.offer,
    required this.selected,
    required this.onTap,
  });

  final SubscriptionOffer offer;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppTheme.surfaceElevated : AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.mint : AppTheme.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.mint : AppTheme.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    offer.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (offer.isEligibleForIntroOffer &&
                      offer.introductoryOfferLabel != null)
                    Text(
                      offer.introductoryOfferLabel!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.mint,
                      ),
                    )
                  else
                    Text(
                      'Billed per ${offer.billingPeriodLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              '${offer.localizedPrice}/${offer.billingPeriodLabel}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
