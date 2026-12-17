import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/product_profile.dart';
import '../motion/motion_gallery_screen.dart';
import '../services/entitlement_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

/// Settings screen: subscription status, custom product profiles, reminders &
/// quiet hours, versioned JSON export/import, confirmed reset, and privacy/sources
/// (S01.10, S02.3, S02.9, S03, S07.5, S07.6).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.onOpenPaywall,
  });

  final AppController controller;
  final VoidCallback onOpenPaywall;

  void _showAddProductDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final mgCtrl = TextEditingController(text: '3');
    final canSizeCtrl = TextEditingController(text: '15');
    final priceCtrl = TextEditingController(text: '6.50');
    var makeDefault = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Add Product Profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product name (e.g. Mint 3mg)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: mgCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Labeled mg per pouch (decimals OK)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: canSizeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Pouches per can',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Price per can'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: makeDefault,
                  title: const Text('Set as 1-tap default'),
                  onChanged: (v) => setLocal(() => makeDefault = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final mg = double.tryParse(mgCtrl.text.trim()) ?? 3.0;
                final perCan = int.tryParse(canSizeCtrl.text.trim()) ?? 15;
                final price = double.tryParse(priceCtrl.text.trim()) ?? 6.5;
                final nowUtc = DateTime.now().toUtc();
                final name = nameCtrl.text.trim().isEmpty
                    ? '$mg mg Pouch'
                    : nameCtrl.text.trim();
                await controller.saveProduct(
                  ProductProfile(
                    id: 'prod_${nowUtc.microsecondsSinceEpoch}',
                    name: name,
                    mgPerPouch: mg.clamp(0.1, 50.0),
                    pouchesPerCan: perCan.clamp(1, 100),
                    canPrice: price.clamp(0.0, 500.0),
                    currencyCode: controller.profile?.currencyCode ?? 'USD',
                    isDefault: makeDefault,
                    createdAtUtc: nowUtc,
                    updatedAtUtc: nowUtc,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Product'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      mgCtrl.dispose();
      canSizeCtrl.dispose();
      priceCtrl.dispose();
    });
  }

  Future<void> _exportJson(BuildContext context) async {
    final jsonText = await controller.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonText));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Versioned JSON backup copied to clipboard. Store it privately — it contains your personal logs.',
        ),
      ),
    );
  }

  void _showImportDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Import JSON Backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Importing a valid backup replaces current local data. If validation fails, your existing data is preserved safely.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Paste DePouch backup JSON',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final result = await controller.importBackupJson(ctrl.text);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    result.success
                        ? 'Imported ${result.eventsImported} events and ${result.productsImported} products.'
                        : (result.error ?? 'Import failed.'),
                  ),
                ),
              );
            },
            child: const Text('Validate & Import'),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  void _confirmReset(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Delete All Local Data?'),
        content: const Text(
          'This permanently deletes your local profile, logs, Habit Atlas, rehearsals, and coping history from this device. Export a backup first if you want a copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.coral),
            onPressed: () async {
              await controller.resetAllData();
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
              }
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
  }

  String _formatMinutesOfDay(BuildContext context, int minutesOfDay) {
    final normalized = ((minutesOfDay % 1440) + 1440) % 1440;
    final tod = TimeOfDay(hour: normalized ~/ 60, minute: normalized % 60);
    return tod.format(context);
  }

  Future<void> _pickTime({
    required BuildContext context,
    required int initialMinutes,
    required ValueChanged<int> onPicked,
  }) async {
    final normalized = ((initialMinutes % 1440) + 1440) % 1440;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: normalized ~/ 60, minute: normalized % 60),
    );
    if (picked != null) {
      onPicked(picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, controller.entitlements]),
      builder: (context, _) {
        final profile = controller.profile;
        final ent = controller.entitlements;

        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              // Subscription
              const Text(
                'Subscription',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        ent.isPro
                            ? 'DePouch Pro Active'
                            : (ent.accessMode ==
                                      AccessPolicyMode.subscriptionFirst
                                  ? 'No Active Subscription'
                                  : 'DePouch Free'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        ent.snapshot.billingIssueDetected
                            ? 'Billing issue detected — please update payment method'
                            : (ent.isPro
                                  ? switch (ent.snapshot.activeProductId) {
                                      EntitlementService.annualProductId =>
                                        'Annual subscription',
                                      EntitlementService.monthlyProductId =>
                                        'Monthly subscription',
                                      EntitlementService.weeklyProductId =>
                                        'Weekly subscription',
                                      _ => 'Subscription active',
                                    }
                                  : (ent.accessMode ==
                                            AccessPolicyMode.subscriptionFirst
                                        ? 'Craving SOS & data controls available • Subscribe for full access'
                                        : 'Free plan • Upgrade anytime')),
                        style: TextStyle(
                          fontSize: 12,
                          color: ent.snapshot.billingIssueDetected
                              ? AppTheme.coral
                              : AppTheme.textSecondary,
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: ent.isPro
                            ? () => ent.refreshEntitlement()
                            : onOpenPaywall,
                        child: Text(ent.isPro ? 'Refresh' : 'Upgrade'),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.manage_accounts_outlined,
                        size: 20,
                      ),
                      title: const Text('Manage Subscription'),
                      subtitle: const Text(
                        'Customer Center, plan changes & cancellation',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      onTap: () async {
                        final opened = await ent.presentCustomerCenter();
                        if (!opened && context.mounted) {
                          final url =
                              defaultTargetPlatform == TargetPlatform.iOS ||
                                  defaultTargetPlatform == TargetPlatform.macOS
                              ? 'https://apps.apple.com/account/subscriptions'
                              : 'https://play.google.com/store/account/subscriptions';
                          final uri = Uri.tryParse(url);
                          if (uri != null) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Products
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Product Profiles',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  TextButton(
                    onPressed: () => _showAddProductDialog(context),
                    child: const Text('+ Add Product'),
                  ),
                ],
              ),
              for (final prod in controller.products)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(
                        '${prod.name} (${prod.formattedMg})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${prod.pouchesPerCan}/can • ${prod.currencyCode} ${prod.canPrice.toStringAsFixed(2)}',
                        style: const TextStyle(color: AppTheme.textSecondary),
                      ),
                      trailing: prod.isDefault
                          ? const Chip(label: Text('Default'))
                          : TextButton(
                              onPressed: () => controller.saveProduct(
                                prod.copyWith(
                                  isDefault: true,
                                  updatedAtUtc: DateTime.now().toUtc(),
                                ),
                              ),
                              child: const Text('Make Default'),
                            ),
                    ),
                  ),
                ),

              // Reminders
              if (profile != null) ...[
                const SizedBox(height: 18),
                const Text(
                  'Reminders & Quiet Hours',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Enable local reminders'),
                        subtitle: const Text(
                          'Evening check-in, weekly review & optional routine prep',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        value: profile.notificationsEnabled,
                        activeThumbColor: AppTheme.mint,
                        onChanged: (v) async {
                          if (v) {
                            await controller.notifications.requestPermission();
                          }
                          await controller.updateProfile(
                            profile.copyWith(
                              notificationsEnabled: v,
                              updatedAtUtc: DateTime.now().toUtc(),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Discreet notification wording'),
                        subtitle: const Text(
                          'Hides nicotine/pouch terms on lock screen previews',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        value: profile.discreetNotifications,
                        activeThumbColor: AppTheme.mint,
                        onChanged: (v) => controller.updateProfile(
                          profile.copyWith(
                            discreetNotifications: v,
                            updatedAtUtc: DateTime.now().toUtc(),
                          ),
                        ),
                      ),
                      if (profile.notificationsEnabled) ...[
                        const Divider(height: 1),
                        ListTile(
                          dense: true,
                          title: const Text('Daily check-in time'),
                          trailing: Text(
                            _formatMinutesOfDay(
                              context,
                              profile.dailyCheckinMin ?? 20 * 60,
                            ),
                            style: const TextStyle(
                              color: AppTheme.mint,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onTap: () => _pickTime(
                            context: context,
                            initialMinutes: profile.dailyCheckinMin ?? 20 * 60,
                            onPicked: (mins) => controller.updateProfile(
                              profile.copyWith(
                                dailyCheckinMin: mins,
                                updatedAtUtc: DateTime.now().toUtc(),
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          dense: true,
                          title: const Text('Quiet hours start'),
                          trailing: Text(
                            _formatMinutesOfDay(
                              context,
                              profile.quietHoursStartMin,
                            ),
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () => _pickTime(
                            context: context,
                            initialMinutes: profile.quietHoursStartMin,
                            onPicked: (mins) => controller.updateProfile(
                              profile.copyWith(
                                quietHoursStartMin: mins,
                                updatedAtUtc: DateTime.now().toUtc(),
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          dense: true,
                          title: const Text('Quiet hours end'),
                          trailing: Text(
                            _formatMinutesOfDay(
                              context,
                              profile.quietHoursEndMin,
                            ),
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () => _pickTime(
                            context: context,
                            initialMinutes: profile.quietHoursEndMin,
                            onPicked: (mins) => controller.updateProfile(
                              profile.copyWith(
                                quietHoursEndMin: mins,
                                updatedAtUtc: DateTime.now().toUtc(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // Data ownership
              const SizedBox(height: 18),
              const Text(
                'Data & Privacy',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.download_rounded),
                      title: const Text('Export JSON Backup (Free)'),
                      subtitle: const Text(
                        'Copy full versioned backup of your local SQLite data',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      onTap: () => _exportJson(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.upload_rounded),
                      title: const Text('Import JSON Backup'),
                      onTap: () => _showImportDialog(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_forever_rounded,
                        color: AppTheme.coral,
                      ),
                      title: const Text(
                        'Delete All Local Data',
                        style: TextStyle(color: AppTheme.coral),
                      ),
                      onTap: () => _confirmReset(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Privacy Policy'),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchUrl(
                        Uri.parse('https://depouch.app.puphr.com/privacy/'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Support & Feedback'),
                      subtitle: const Text('contact@puphr.com'),
                      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                      onTap: () => launchUrl(
                        Uri.parse('https://depouch.app.puphr.com/support/'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    if (kDebugMode ||
                        const bool.fromEnvironment('DEPOUCH_DIAGNOSTICS')) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFF00D4ED),
                        ),
                        title: const Text('UNBOUND Motion Gallery (Dev)'),
                        subtitle: const Text(
                          'Inspect Rive assets, bindings, and diagnostics',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MotionGalleryScreen(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
