import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../billing/presentation/pos_billing_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../khata/presentation/khata_screen.dart';
import '../../products/presentation/products_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../sales_history/presentation/all_sales_screen.dart';
import '../../themes/presentation/theme_gallery_screen.dart';

class PosShell extends StatefulWidget {
  const PosShell({super.key, required this.controller});

  final PosController controller;

  @override
  State<PosShell> createState() => _PosShellState();
}

class _PosShellState extends State<PosShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _openDrawer() {
    widget.controller.refreshStoresFromServer();
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openNewBill() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PosBillingScreen(controller: widget.controller),
      ),
    );
  }

  void _openAllSales() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AllSalesScreen(controller: widget.controller),
      ),
    );
  }

  void _openThemeGallery() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ThemeGalleryScreen(controller: widget.controller),
      ),
    );
  }

  void _openNotifications() {
    widget.controller.markAllNotificationsRead();
    final p = context.posTheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final items = widget.controller.notifications;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Notifications',
                  style: PosTypography.title(context, size: 17),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < items.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.isDark
                                ? items[i].iconColor.withValues(alpha: 0.18)
                                : items[i].badgeColor,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            items[i].icon,
                            size: 20,
                            color: items[i].iconColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      items[i].title,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    items[i].timeAgo,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: p.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                items[i].body,
                                style: TextStyle(
                                  fontSize: 12.6,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < items.length - 1) const Divider(height: 1),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final tabIndex = widget.controller.selectedTabIndex;
        final p = context.posTheme;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: p.canvas,
          drawer: _PosDrawer(
            controller: widget.controller,
            onNavigate: (index) {
              Navigator.pop(context);
              widget.controller.setTab(index);
            },
            onOpenAllSales: () {
              Navigator.pop(context);
              _openAllSales();
            },
            onOpenThemeGallery: () {
              Navigator.pop(context);
              _openThemeGallery();
            },
          ),
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                IndexedStack(
                  index: tabIndex,
                  children: [
                    HomeScreen(
                      controller: widget.controller,
                      onOpenDrawer: _openDrawer,
                      onOpenNotifications: _openNotifications,
                      onViewAllSales: _openAllSales,
                      onOpenNewBill: _openNewBill,
                    ),
                    ProductsScreen(
                      controller: widget.controller,
                      onOpenDrawer: _openDrawer,
                      onOpenNotifications: _openNotifications,
                    ),
                    KhataScreen(
                      controller: widget.controller,
                      onOpenDrawer: _openDrawer,
                      onOpenNotifications: _openNotifications,
                    ),
                    ProfileScreen(
                      controller: widget.controller,
                      onOpenDrawer: _openDrawer,
                      onOpenNotifications: _openNotifications,
                      onOpenThemes: _openThemeGallery,
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _ThemedNotchedBottomBar(
                    selectedIndex: tabIndex,
                    onSelectTab: widget.controller.setTab,
                    onFabTap: _openNewBill,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ThemedNotchedBottomBar extends StatelessWidget {
  const _ThemedNotchedBottomBar({
    required this.selectedIndex,
    required this.onSelectTab,
    required this.onFabTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onFabTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    const barHeight = 70.0;
    const bumpHeight = 16.0;
    const fabSize = 54.0;

    return Container(
      margin: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        bottomPadding > 0 ? bottomPadding : 10,
      ),
      height: barHeight + bumpHeight,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RaisedCenterNavPainter(
                bumpHeight: bumpHeight,
                fillColor: p.surface,
                borderColor: p.navOutline,
                shadowColor: p.navShadow,
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 0,
            height: barHeight,
            child: Row(
              children: [
                Expanded(
                  child: _BottomNavItem(
                    label: 'Home',
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    isActive: selectedIndex == 0,
                    onTap: () => onSelectTab(0),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    label: 'Products',
                    icon: Icons.inventory_2_outlined,
                    activeIcon: Icons.inventory_2_rounded,
                    isActive: selectedIndex == 1,
                    onTap: () => onSelectTab(1),
                  ),
                ),
                const SizedBox(width: 72),
                Expanded(
                  child: _BottomNavItem(
                    label: 'Khata',
                    icon: Icons.menu_book_outlined,
                    activeIcon: Icons.menu_book_rounded,
                    isActive: selectedIndex == 2,
                    onTap: () => onSelectTab(2),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    label: 'Profile',
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    isActive: selectedIndex == 3,
                    onTap: () => onSelectTab(3),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: bumpHeight - 10,
            child: Container(
              width: fabSize,
              height: fabSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.primaryBright, p.primaryDeep],
                ),
                boxShadow: p.fabShadow,
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onFabTap,
                  child: Tooltip(
                    message: 'New Bill',
                    child: Icon(
                      Icons.add_rounded,
                      color: p.fabIconColor,
                      size: 30,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RaisedCenterNavPainter extends CustomPainter {
  _RaisedCenterNavPainter({
    required this.bumpHeight,
    required this.fillColor,
    required this.borderColor,
    required this.shadowColor,
  });

  final double bumpHeight;
  final Color fillColor;
  final Color borderColor;
  final Color shadowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final topY = bumpHeight;
    final bottomY = size.height;
    final centerX = size.width / 2;
    const cornerRadius = 26.0;
    const bumpHalfSpan = 64.0;
    const archPeakY = 2.0;

    final path = Path()
      ..moveTo(0, topY + cornerRadius)
      ..quadraticBezierTo(0, topY, cornerRadius, topY)
      ..lineTo(centerX - bumpHalfSpan, topY)
      ..cubicTo(
        centerX - bumpHalfSpan * 0.56,
        topY,
        centerX - 38,
        archPeakY,
        centerX,
        archPeakY,
      )
      ..cubicTo(
        centerX + 38,
        archPeakY,
        centerX + bumpHalfSpan * 0.56,
        topY,
        centerX + bumpHalfSpan,
        topY,
      )
      ..lineTo(size.width - cornerRadius, topY)
      ..quadraticBezierTo(size.width, topY, size.width, topY + cornerRadius)
      ..lineTo(size.width, bottomY - cornerRadius)
      ..quadraticBezierTo(
        size.width,
        bottomY,
        size.width - cornerRadius,
        bottomY,
      )
      ..lineTo(cornerRadius, bottomY)
      ..quadraticBezierTo(0, bottomY, 0, bottomY - cornerRadius)
      ..close();

    canvas.drawShadow(
      path.shift(const Offset(0, -1)),
      shadowColor,
      10,
      false,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _RaisedCenterNavPainter oldDelegate) {
    return oldDelegate.bumpHeight != bumpHeight ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.shadowColor != shadowColor;
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final color = isActive ? (p.isDark ? p.primaryBright : p.primary) : p.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(isActive ? activeIcon : icon, color: color, size: 23),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.4,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: color,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PosDrawer extends StatelessWidget {
  const _PosDrawer({
    required this.controller,
    required this.onNavigate,
    required this.onOpenAllSales,
    required this.onOpenThemeGallery,
  });

  final PosController controller;
  final ValueChanged<int> onNavigate;
  final VoidCallback onOpenAllSales;
  final VoidCallback onOpenThemeGallery;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;

    return Drawer(
      backgroundColor: p.canvas,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: p.heroGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: p.heroShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    controller.storeName,
                    style: TextStyle(
                      color: p.heroForeground,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${controller.ownerName} · ${p.name}',
                    style: TextStyle(
                      color: p.heroMutedForeground,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (controller.activeStore != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: _SubscriptionCountdownCard(
                  store: controller.activeStore!,
                ),
              ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: const Text('Dashboard'),
                    onTap: () => onNavigate(0),
                  ),
                  ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: const Text('Products & Inventory'),
                    onTap: () => onNavigate(1),
                  ),
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('Khata Ledger'),
                    onTap: () => onNavigate(2),
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: const Text('Sales History'),
                    onTap: onOpenAllSales,
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: const Text('Store Profile'),
                    onTap: () => onNavigate(3),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Divider(height: 1),
                  ),
                  // Dedicated Themes section right inside the sidebar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.palette_outlined,
                          size: 18,
                          color: p.isDark ? p.primaryBright : p.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Themes',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: onOpenThemeGallery,
                          style: TextButton.styleFrom(
                            foregroundColor:
                                p.isDark ? p.primaryBright : p.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'See all (${kPosThemes.length})',
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 86,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: kPosThemes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final theme = kPosThemes[index];
                        final isSelected = theme.id == controller.theme.id;
                        return _DrawerThemeSwatch(
                          palette: theme,
                          isSelected: isSelected,
                          onTap: () => controller.setTheme(theme.id),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onOpenThemeGallery,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                gradient: p.heroGradient,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Active: ${p.name}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.8,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Tap to browse ${kPosThemes.length} light & dark themes',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: p.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: p.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(height: 1),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded),
                    title: const Text('Logout'),
                    onTap: () {
                      Navigator.pop(context);
                      controller.logout();
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerThemeSwatch extends StatelessWidget {
  const _DrawerThemeSwatch({
    required this.palette,
    required this.isSelected,
    required this.onTap,
  });

  final PosThemePalette palette;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = context.posTheme.isDark
        ? palette.primaryBright
        : palette.primary;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 58,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: palette.canvas,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? activeColor : context.posTheme.border,
                  width: isSelected ? 2.4 : 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: palette.primary.withValues(alpha: 0.30),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                children: [
                  Expanded(
                    flex: 3,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: palette.heroGradient,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: isSelected
                          ? Center(
                              child: Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: palette.heroForeground,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    flex: 2,
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(
                                color: palette.border,
                                width: 0.6,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Container(
                          width: 10,
                          decoration: BoxDecoration(
                            color: palette.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              palette.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.2,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? context.posTheme.textPrimary
                    : context.posTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live second-by-second subscription expiry countdown shown inside the sidebar.
class _SubscriptionCountdownCard extends StatefulWidget {
  const _SubscriptionCountdownCard({required this.store});

  final KiranaStore store;

  @override
  State<_SubscriptionCountdownCard> createState() =>
      _SubscriptionCountdownCardState();
}

class _SubscriptionCountdownCardState
    extends State<_SubscriptionCountdownCard> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _recompute();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_recompute);
    });
  }

  @override
  void didUpdateWidget(covariant _SubscriptionCountdownCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store.expiresAt != widget.store.expiresAt) {
      _recompute();
    }
  }

  void _recompute() {
    final diff = widget.store.expiresAt.difference(DateTime.now());
    _remaining = diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final isExpired = _remaining == Duration.zero;
    final isWarning = !isExpired && _remaining.inDays <= 7;

    final days = _remaining.inDays;
    final hours = _remaining.inHours.remainder(24);
    final minutes = _remaining.inMinutes.remainder(60);
    final seconds = _remaining.inSeconds.remainder(60);

    final bgColor = isExpired
        ? (p.isDark ? const Color(0xFF3A1A1A) : const Color(0xFFFEE2E2))
        : isWarning
            ? p.amberSoft
            : p.surface;

    final accentColor = isExpired
        ? (p.isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))
        : isWarning
            ? p.amberIcon
            : (p.isDark ? p.primaryBright : p.primary);

    final progress = (days / 30.0).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (isExpired || isWarning)
              ? accentColor.withValues(alpha: 0.45)
              : p.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isExpired
                    ? Icons.error_outline_rounded
                    : Icons.timer_outlined,
                size: 16,
                color: accentColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isExpired
                      ? 'Plan Expired'
                      : '${widget.store.plan.label} Plan Expires In',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.4,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isExpired
                ? '00d : 00h : 00m : 00s'
                : '${days}d : ${hours.toString().padLeft(2, '0')}h : ${minutes.toString().padLeft(2, '0')}m : ${seconds.toString().padLeft(2, '0')}s',
            style: PosTypography.number(
              context,
              size: 14.5,
              weight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: p.divider,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
          if (isWarning || isExpired) ...[
            const SizedBox(height: 5),
            Text(
              isExpired
                  ? 'Contact admin to renew immediately.'
                  : 'Expiring soon! Alert sent to Admin.',
              style: TextStyle(
                fontSize: 10.6,
                fontWeight: FontWeight.w600,
                color: accentColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
