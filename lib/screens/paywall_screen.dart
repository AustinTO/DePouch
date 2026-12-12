import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../services/purchase_service.dart';
import '../theme/app_theme.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({
    super.key,
    required this.purchaseService,
    required this.yearlySpendUsd,
    required this.onContinueFree,
  });

  final PurchaseService purchaseService;
  final double yearlySpendUsd;
  final VoidCallback onContinueFree;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  String _selectedId = PurchaseService.annualProductId;

  @override
  Widget build(BuildContext context) {
    final yearly = widget.yearlySpendUsd.round();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                'Reclaim \$$yearly/yr &\nProtect Your Gums',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                  letterSpacing: -0.6,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Your personalized nicotine-pouch quit & taper system is ready.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              _BenefitRow(
                icon: Icons.trending_down_rounded,
                title: 'Adaptive Smart Taper Plan',
                subtitle: 'Step down daily mg automatically with zero guesswork',
              ),
              const SizedBox(height: 12),
              _BenefitRow(
                icon: Icons.favorite_rounded,
                title: '6-Stage Biological Recovery',
                subtitle: 'Track gum blood flow, heart rate & dopamine rebound',
              ),
              const SizedBox(height: 12),
              _BenefitRow(
                icon: Icons.bolt_rounded,
                title: 'Unlimited Craving SOS & Triggers',
                subtitle: '60-second physiological sigh rescue + trigger analytics',
              ),
              const Spacer(),
              ValueListenableBuilder<List<ProductDetails>>(
                valueListenable: widget.purchaseService.products,
                builder: (context, products, _) {
                  final annual = products.where(
                    (p) => p.id == PurchaseService.annualProductId,
                  );
                  final weekly = products.where(
                    (p) => p.id == PurchaseService.weeklyProductId,
                  );

                  final annualPrice =
                      annual.isNotEmpty ? annual.first.price : '\$29.99 / yr';
                  final weeklyPrice =
                      weekly.isNotEmpty ? weekly.first.price : '\$4.99 / wk';

                  return Column(
                    children: [
                      _PlanTile(
                        title: 'Annual Plan',
                        subtitle: '3-day free trial • Save 88%',
                        price: annualPrice,
                        badge: 'BEST VALUE',
                        selected:
                            _selectedId == PurchaseService.annualProductId,
                        onTap: () => setState(() {
                          _selectedId = PurchaseService.annualProductId;
                        }),
                      ),
                      const SizedBox(height: 10),
                      _PlanTile(
                        title: 'Weekly Plan',
                        subtitle: 'Flexible week-to-week access',
                        price: weeklyPrice,
                        selected:
                            _selectedId == PurchaseService.weeklyProductId,
                        onTap: () => setState(() {
                          _selectedId = PurchaseService.weeklyProductId;
                        }),
                      ),
                      const SizedBox(height: 16),
                      ValueListenableBuilder<bool>(
                        valueListenable: widget.purchaseService.isBusy,
                        builder: (context, busy, _) {
                          return ElevatedButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    final match = products
                                        .where((p) => p.id == _selectedId)
                                        .toList();
                                    if (match.isNotEmpty) {
                                      await widget.purchaseService
                                          .buyProduct(match.first);
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'StoreKit products are loading. You can continue free or try again.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            child: busy
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Text('Start My Recovery Plan'),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: widget.purchaseService.restorePurchases,
                    child: const Text(
                      'Restore Purchases',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const Text(
                    '•',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  TextButton(
                    onPressed: widget.onContinueFree,
                    child: const Text(
                      'Use Free Basic',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppTheme.mintDim,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppTheme.mint, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13,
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

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.title,
    required this.subtitle,
    required this.price,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final String price;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppTheme.surfaceElevated : AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.mint : AppTheme.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? AppTheme.mint : AppTheme.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.mint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              price,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
