import 'package:flutter/material.dart';

import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../home/presentation/widgets/top_header_bar.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.controller,
    required this.onOpenDrawer,
    required this.onOpenNotifications,
    required this.onOpenThemes,
  });

  final PosController controller;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenThemes;

  void _showEditUpiSheet(BuildContext context) {
    final p = context.posTheme;
    final upiController = TextEditingController(text: controller.upiId);
    String? errorText;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final inset = MediaQuery.of(sheetContext).viewInsets.bottom;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + inset),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set Your UPI ID',
                      style: PosTypography.title(context, size: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Used to generate a live scannable payment QR during checkout.',
                      style: TextStyle(fontSize: 12.6, color: p.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: upiController,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: 'UPI ID',
                        hintText: 'e.g. myshop@okaxis or 9876543210@ybl',
                        prefixIcon: const Icon(Icons.qr_code_2_rounded, size: 20),
                        errorText: errorText,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          final err =
                              controller.updateStoreUpiId(upiController.text);
                          if (err != null) {
                            setModalState(() => errorText = err);
                            return;
                          }
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  'UPI ID updated to ${controller.upiId}',
                                ),
                              ),
                            );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: p.primary,
                          foregroundColor: p.activePillTextColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Save UPI ID',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final p = context.posTheme;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
          physics: const BouncingScrollPhysics(),
          children: [
            TopHeaderBar(
              title: 'Profile',
              unreadCount: controller.unreadNotificationCount,
              onMenuTap: onOpenDrawer,
              onNotificationTap: onOpenNotifications,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
                boxShadow: p.cardShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: p.heroGradient,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        'KS',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: p.heroForeground,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.storeName,
                          style: PosTypography.title(context, size: 17),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          controller.ownerName,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          controller.storePhone,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
                boxShadow: p.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.qr_code_2_rounded,
                    title: 'UPI ID',
                    subtitle: '${controller.upiId} · Tap to edit',
                    badgeColor: p.accentSoft,
                    iconColor: p.accentSoftText,
                    trailing: Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: p.textSecondary,
                    ),
                    onTap: () => _showEditUpiSheet(context),
                  ),
                  const Divider(height: 1, indent: 14, endIndent: 14),
                  _InfoRow(
                    icon: Icons.storefront_outlined,
                    title: 'Store Address',
                    subtitle: controller.storeAddress,
                    badgeColor: p.slateSoft,
                    iconColor: p.slateIcon,
                  ),
                  const Divider(height: 1, indent: 14, endIndent: 14),
                  _InfoRow(
                    icon: Icons.palette_outlined,
                    title: 'Active Theme',
                    subtitle: p.name,
                    badgeColor: p.accentSoft,
                    iconColor: p.accentSoftText,
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: p.textSecondary,
                    ),
                    onTap: onOpenThemes,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
                boxShadow: p.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    value: controller.gstEnabled,
                    onChanged: controller.toggleGst,
                    activeColor: p.isDark ? p.primaryBright : p.primary,
                    title: const Text(
                      'Include GST on Bills',
                      style: TextStyle(
                        fontSize: 14.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Automatically display tax summary on receipts',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                  ),
                  const Divider(height: 1, indent: 14, endIndent: 14),
                  SwitchListTile(
                    value: controller.autoPrintReceipt,
                    onChanged: controller.toggleAutoPrint,
                    activeColor: p.isDark ? p.primaryBright : p.primary,
                    title: const Text(
                      'Auto-Print Thermal Receipt',
                      style: TextStyle(
                        fontSize: 14.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Send completed bills to paired Bluetooth printer',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            if (controller.activeStore != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.border),
                  boxShadow: p.cardShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.verified_outlined,
                        color: p.accentSoftText,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${controller.activeStore!.plan.label} Plan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            '${controller.activeStore!.daysRemaining} days remaining',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: controller.logout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text(
                  'Logout',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.isDark
                      ? const Color(0xFFFCA5A5)
                      : const Color(0xFFB91C1C),
                  side: BorderSide(color: p.border),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeColor,
    required this.iconColor,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color badgeColor;
  final Color iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: badgeColor,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 20, color: iconColor),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12.5,
          color: p.textSecondary,
        ),
      ),
      trailing: trailing,
    );
  }
}
