import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import 'admin_dialogs.dart';

enum _AdminSection { dashboard, stores, support, alerts, themes }

enum _StoreFilter { all, active, expiring, suspended }

enum _RevPeriod { monthly, yearly }

/// Standalone full-width Super Admin Website Dashboard (`http://localhost:8095`).
class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key, required this.controller});

  final PosController controller;

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  _AdminSection _section = _AdminSection.dashboard;
  _StoreFilter _filter = _StoreFilter.all;
  _RevPeriod _revPeriod = _RevPeriod.monthly;
  String _query = '';
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        if (mounted) {
          unawaited(widget.controller.refreshStoresFromServer());
        }
      },
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  List<KiranaStore> _filteredStores() {
    return widget.controller.stores.where((store) {
      final matchesFilter = switch (_filter) {
        _StoreFilter.all => true,
        _StoreFilter.active => store.isActive && !store.isExpired,
        _StoreFilter.expiring => store.isExpiringSoon || store.isExpired,
        _StoreFilter.suspended => !store.isActive,
      };
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          store.storeName.toLowerCase().contains(q) ||
          store.ownerName.toLowerCase().contains(q) ||
          store.email.toLowerCase().contains(q) ||
          store.phone.toLowerCase().contains(q);
      return matchesFilter && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.posTheme;
        final isWide = MediaQuery.of(context).size.width >= 900;
        final alertStores = widget.controller.stores
            .where((s) => s.isExpiringSoon || s.isExpired)
            .toList()
          ..sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
        final unresolvedTickets = widget.controller.unresolvedTicketsCount;

        final sidebar = _AdminSidebar(
          controller: widget.controller,
          activeSection: _section,
          alertCount: alertStores.length,
          unreadSupportCount: unresolvedTickets,
          onSelect: (section) {
            setState(() => _section = section);
            if (!isWide) Navigator.of(context).maybePop();
          },
        );

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: p.canvas,
          drawer: isWide ? null : Drawer(child: sidebar),
          body: Row(
            children: [
              if (isWide) SizedBox(width: 256, child: sidebar),
              Expanded(
                child: Column(
                  children: [
                    _buildTopHeader(
                      context,
                      isWide: isWide,
                      unreadSupportCount: unresolvedTickets,
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              isWide ? 24 : 16,
                              24,
                              isWide ? 24 : 16,
                              0,
                            ),
                            child: switch (_section) {
                              _AdminSection.dashboard =>
                                _buildDashboardView(context, alertStores),
                              _AdminSection.stores => _buildStoresView(context),
                              _AdminSection.support =>
                                _buildSupportView(context),
                              _AdminSection.alerts =>
                                _buildAlertsView(context, alertStores),
                              _AdminSection.themes => _buildThemesView(context),
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopHeader(
    BuildContext context, {
    required bool isWide,
    required int unreadSupportCount,
  }) {
    final p = context.posTheme;
    final title = switch (_section) {
      _AdminSection.dashboard => 'Super Admin Panel',
      _AdminSection.stores => 'Customer Stores',
      _AdminSection.support => 'Help & Support Inbox',
      _AdminSection.alerts => 'Expiry Alerts',
      _AdminSection.themes => 'Themes (${kPosThemes.length})',
    };
    final subtitle = switch (_section) {
      _AdminSection.dashboard =>
        'Monitor stores, plans, products, and customer support messages',
      _AdminSection.stores => 'Click any store card to inspect products & plan',
      _AdminSection.support => 'Click any customer card to open chat box',
      _AdminSection.alerts =>
        'Stores expiring within 7 days or already expired',
      _AdminSection.themes =>
        'All ${kPosThemes.length} themes synced with the POS app',
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 14, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.divider)),
      ),
      child: Row(
        children: [
          if (!isWide) ...[
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu_rounded),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosTypography.title(context, size: isWide ? 23 : 18),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 40,
            height: 40,
            child: OutlinedButton(
              onPressed: widget.controller.refreshStoresFromServer,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                side: BorderSide(color: p.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Icon(
                Icons.refresh_rounded,
                size: 19,
                color: p.textSecondary,
              ),
            ),
          ),
          if (isWide) ...[
            const SizedBox(width: 8),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                onPressed: () =>
                    setState(() => _section = _AdminSection.support),
                icon: Icon(
                  unreadSupportCount > 0
                      ? Icons.mark_chat_unread_rounded
                      : Icons.support_agent_rounded,
                  size: 18,
                  color: unreadSupportCount > 0
                      ? const Color(0xFF2563EB)
                      : p.textSecondary,
                ),
                label: Text(
                  unreadSupportCount > 0
                      ? '$unreadSupportCount New'
                      : 'Support',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: p.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 40,
              child: FilledButton.icon(
                onPressed: () => showAddStoreDialog(context, widget.controller),
                icon: const Icon(Icons.add_business_outlined, size: 18),
                label: const Text(
                  'Add Store',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.activePillTextColor,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ] else
            IconButton(
              tooltip: 'Add Store',
              onPressed: () => showAddStoreDialog(context, widget.controller),
              icon: Icon(Icons.add_business_outlined, color: p.primary),
            ),
        ],
      ),
    );
  }

  Widget _buildDashboardView(
    BuildContext context,
    List<KiranaStore> alertStores,
  ) {
    final p = context.posTheme;
    final filtered = _filteredStores();
    final tickets = widget.controller.supportTickets;
    final openTickets = widget.controller.unresolvedTicketsCount;
    final suspendedCount =
        widget.controller.stores.where((s) => !s.isActive).length;

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        // 1. 4-Column Equal-Height KPI Grid
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 520
                    ? 2
                    : 1;
            const gap = 16.0;
            final cardW = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: cardW,
                  height: 158,
                  child: _KpiHeroTile(
                    label: 'Monthly Revenue (MRR)',
                    value: CurrencyFormatter.inr(widget.controller.platformMrr),
                    footer:
                        '${widget.controller.activeStoresCount} active plans',
                    icon: Icons.trending_up_rounded,
                  ),
                ),
                SizedBox(
                  width: cardW,
                  height: 158,
                  child: _KpiTile(
                    label: 'Customer Stores',
                    value: '${widget.controller.totalStoresCount}',
                    footer:
                        '${widget.controller.activeStoresCount} active · $suspendedCount suspended',
                    footerDotColor: const Color(0xFF10B981),
                    icon: Icons.storefront_outlined,
                    tintBg: p.slateSoft,
                    tintFg: p.slateIcon,
                    onTap: () => setState(() => _section = _AdminSection.stores),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  height: 158,
                  child: _KpiTile(
                    label: 'Expiring Soon',
                    value: '${alertStores.length}',
                    footer: alertStores.isEmpty
                        ? 'All plans healthy'
                        : 'Action needed within 7d',
                    footerColor: alertStores.isEmpty
                        ? const Color(0xFF047857)
                        : p.amberIcon,
                    icon: Icons.warning_amber_rounded,
                    tintBg: p.amberSoft,
                    tintFg: p.amberIcon,
                    onTap: () => setState(() => _section = _AdminSection.alerts),
                  ),
                ),
                SizedBox(
                  width: cardW,
                  height: 158,
                  child: _KpiTile(
                    label: 'Support Messages',
                    value: '${tickets.length}',
                    footer: openTickets > 0
                        ? '$openTickets unread / open'
                        : 'All resolved',
                    footerIcon: openTickets > 0
                        ? Icons.mark_chat_unread_rounded
                        : Icons.check_circle_outline_rounded,
                    footerColor: openTickets > 0
                        ? const Color(0xFF2563EB)
                        : const Color(0xFF047857),
                    icon: Icons.support_agent_rounded,
                    tintBg: p.blueSoft,
                    tintFg: p.blueIcon,
                    onTap: () =>
                        setState(() => _section = _AdminSection.support),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),

        // 2. Expiry Alert Banner
        if (alertStores.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: p.amberSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.amberIcon.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: p.amberIcon.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: p.amberIcon,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text:
                              'Expiry Alert (${alertStores.length} store${alertStores.length == 1 ? '' : 's'})',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' — ${alertStores.first.storeName} ${alertStores.first.isExpired ? "has expired" : "expires in ${alertStores.first.daysRemaining}d"}',
                          style: TextStyle(color: p.textPrimary),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _section = _AdminSection.alerts),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: p.surface,
                    foregroundColor: p.amberIcon,
                    side: BorderSide(color: p.amberIcon.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'View Alerts',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],

        // 3. 50/50 Split: Help & Support Messages + Revenue Overview Graph
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 820;
            final supportPanel = _buildDashboardSupportPanel(context, tickets);
            final revenuePanel = _RevenueOverviewCard(
              period: _revPeriod,
              platformMrr: widget.controller.platformMrr,
              onPeriodChanged: (v) => setState(() => _revPeriod = v),
            );
            if (!twoCol) {
              return Column(
                children: [
                  supportPanel,
                  const SizedBox(height: 16),
                  revenuePanel,
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: supportPanel),
                  const SizedBox(width: 16),
                  Expanded(child: revenuePanel),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 26),

        // 4. Customer Store Cards Section
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'Customer Store Cards',
                      overflow: TextOverflow.ellipsis,
                      style: PosTypography.title(context, size: 19),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      '${filtered.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                        fontFeatures: PosTypography.tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _section = _AdminSection.stores),
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text(
                'Manage All',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildStoreSearchAndFilters(context),
        const SizedBox(height: 16),
        _buildStoresGrid(context, filtered),
      ],
    );
  }

  Widget _buildDashboardSupportPanel(
    BuildContext context,
    List<SupportTicket> tickets,
  ) {
    final p = context.posTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Help & Support Messages',
                        overflow: TextOverflow.ellipsis,
                        style: PosTypography.title(context, size: 16),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        '${tickets.length}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                          fontFeatures: PosTypography.tabular,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Live feed',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (tickets.isEmpty)
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 156),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.border),
                      ),
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: p.textTertiary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No customer support messages yet',
                      textAlign: TextAlign.center,
                      style: PosTypography.title(context, size: 14.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Messages sent from the app login page appear here live.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.2, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < tickets.take(3).length; i++) ...[
                  _CompactSupportRow(
                    ticket: tickets[i],
                    onTap: () => showSupportChatDialog(
                      context,
                      controller: widget.controller,
                      ticketId: tickets[i].id,
                    ),
                  ),
                  if (i < tickets.take(3).length - 1) const SizedBox(height: 8),
                ],
                if (tickets.length > 3) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _section = _AdminSection.support),
                      child: Text('View all (${tickets.length}) →'),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStoresView(BuildContext context) {
    final filtered = _filteredStores();
    return ListView(
      padding: const EdgeInsets.only(bottom: 36),
      children: [
        _buildStoreSearchAndFilters(context),
        const SizedBox(height: 16),
        _buildStoresGrid(context, filtered),
      ],
    );
  }

  Widget _buildStoreSearchAndFilters(BuildContext context) {
    final p = context.posTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 680;
        final searchField = SizedBox(
          width: wide ? 360 : double.infinity,
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search store, owner, email...',
              isDense: true,
              prefixIcon: Icon(
                Icons.search_rounded,
                color: p.textSecondary,
                size: 19,
              ),
            ),
          ),
        );

        final segmentedTabs = Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.pillTrack,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.border),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in const [
                  (_StoreFilter.all, 'All'),
                  (_StoreFilter.active, 'Active'),
                  (_StoreFilter.expiring, 'Expiring'),
                  (_StoreFilter.suspended, 'Suspended'),
                ])
                  _SegmentedTab(
                    label: item.$2,
                    selected: _filter == item.$1,
                    onTap: () => setState(() => _filter = item.$1),
                  ),
              ],
            ),
          ),
        );

        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              searchField,
              const SizedBox(height: 10),
              segmentedTabs,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            searchField,
            const SizedBox(width: 12),
            segmentedTabs,
          ],
        );
      },
    );
  }

  Widget _buildStoresGrid(BuildContext context, List<KiranaStore> stores) {
    final p = context.posTheme;
    if (stores.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        child: Center(
          child: Text(
            'No stores match this filter.',
            style: TextStyle(color: p.textSecondary),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 560
                ? 2
                : 1;
        const gap = 16.0;
        final cardW = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final store in stores)
              SizedBox(
                width: cardW,
                child: _CustomerStoreCard(
                  controller: widget.controller,
                  store: store,
                  onOpenDetails: (tab) => showStoreDetailDialog(
                    context,
                    controller: widget.controller,
                    store: store,
                    initialTab: tab,
                  ),
                  onExtend: () =>
                      showExtendPlanDialog(context, widget.controller, store),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSupportView(BuildContext context) {
    final p = context.posTheme;
    final tickets = widget.controller.supportTickets;
    return ListView(
      padding: const EdgeInsets.only(bottom: 36),
      children: [
        if (tickets.isEmpty)
          Container(
            padding: const EdgeInsets.all(36),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Center(
              child: Text(
                'No customer support messages yet.',
                style: TextStyle(color: p.textSecondary),
              ),
            ),
          )
        else
          _buildSupportCardsGrid(context, tickets),
      ],
    );
  }

  Widget _buildSupportCardsGrid(
    BuildContext context,
    List<SupportTicket> tickets,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 960
            ? 3
            : constraints.maxWidth >= 600
                ? 2
                : 1;
        const gap = 14.0;
        final cardW = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tickets)
              SizedBox(
                width: cardW,
                child: _SupportMessageCard(
                  ticket: t,
                  onTap: () => showSupportChatDialog(
                    context,
                    controller: widget.controller,
                    ticketId: t.id,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAlertsView(BuildContext context, List<KiranaStore> alertStores) {
    final p = context.posTheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 36),
      children: [
        if (alertStores.isEmpty)
          Container(
            padding: const EdgeInsets.all(36),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Center(
              child: Text(
                'All customer store plans are healthy!',
                style: TextStyle(color: p.textSecondary),
              ),
            ),
          )
        else
          _buildStoresGrid(context, alertStores),
      ],
    );
  }

  Widget _buildThemesView(BuildContext context) {
    return AdminThemesGrid(controller: widget.controller);
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.controller,
    required this.activeSection,
    required this.alertCount,
    required this.unreadSupportCount,
    required this.onSelect,
  });

  final PosController controller;
  final _AdminSection activeSection;
  final int alertCount;
  final int unreadSupportCount;
  final ValueChanged<_AdminSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.divider)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Brand Header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Kiran's POS",
                          style: PosTypography.title(context, size: 15.5),
                        ),
                        Text(
                          'Super Admin Web',
                          style: TextStyle(
                            fontSize: 11.4,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                    child: Text(
                      'OVERVIEW',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: p.textTertiary,
                      ),
                    ),
                  ),
                  _SidebarNavItem(
                    icon: Icons.grid_view_rounded,
                    label: 'Dashboard',
                    selected: activeSection == _AdminSection.dashboard,
                    onTap: () => onSelect(_AdminSection.dashboard),
                  ),
                  _SidebarNavItem(
                    icon: Icons.storefront_outlined,
                    label: 'Stores',
                    badge: '${controller.totalStoresCount}',
                    selected: activeSection == _AdminSection.stores,
                    onTap: () => onSelect(_AdminSection.stores),
                  ),
                  _SidebarNavItem(
                    icon: Icons.support_agent_rounded,
                    label: 'Support Chat',
                    badge: unreadSupportCount > 0
                        ? '$unreadSupportCount'
                        : null,
                    badgeColor: const Color(0xFF2563EB),
                    selected: activeSection == _AdminSection.support,
                    onTap: () => onSelect(_AdminSection.support),
                  ),
                  _SidebarNavItem(
                    icon: Icons.warning_amber_rounded,
                    label: 'Expiry Alerts',
                    badge: alertCount > 0 ? '$alertCount' : null,
                    badgeColor: const Color(0xFFE11D48),
                    selected: activeSection == _AdminSection.alerts,
                    onTap: () => onSelect(_AdminSection.alerts),
                  ),
                  _SidebarNavItem(
                    icon: Icons.palette_outlined,
                    label: 'Themes (${kPosThemes.length})',
                    selected: activeSection == _AdminSection.themes,
                    onTap: () => onSelect(_AdminSection.themes),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: p.divider),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: Color(0xFF047857),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                PosController.superAdminEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.8,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                'Super Admin',
                                style: TextStyle(
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: controller.logout,
                    icon: const Icon(Icons.logout_rounded, size: 17),
                    label: const Text('Logout'),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: p.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
    this.badgeColor,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? p.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: selected ? p.activePillTextColor : p.textSecondary,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? p.activePillTextColor : p.textPrimary,
                    ),
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? p.activePillTextColor.withValues(alpha: 0.2)
                          : (badgeColor ?? p.surfaceSubtle),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                        fontFeatures: PosTypography.tabular,
                        color: selected
                            ? p.activePillTextColor
                            : (badgeColor != null
                                ? Colors.white
                                : p.textSecondary),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedTab extends StatelessWidget {
  const _SegmentedTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? p.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? p.activePillTextColor : p.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _KpiHeroTile extends StatelessWidget {
  const _KpiHeroTile({
    required this.label,
    required this.value,
    required this.footer,
    required this.icon,
  });

  final String label;
  final String value;
  final String footer;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: p.heroGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: p.heroShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.heroMutedForeground,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: p.heroOverlay,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: p.heroForeground, size: 17),
              ),
            ],
          ),
          Text(
            value,
            style: PosTypography.number(
              context,
              size: 30,
              color: p.heroForeground,
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.heroOverlay)),
            ),
            width: double.infinity,
            child: Text(
              footer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w600,
                color: p.heroMutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.footer,
    required this.icon,
    required this.tintBg,
    required this.tintFg,
    this.footerDotColor,
    this.footerIcon,
    this.footerColor,
    this.onTap,
  });

  final String label;
  final String value;
  final String footer;
  final IconData icon;
  final Color tintBg;
  final Color tintFg;
  final Color? footerDotColor;
  final IconData? footerIcon;
  final Color? footerColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
            boxShadow: p.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tintBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 16, color: tintFg),
                  ),
                ],
              ),
              Text(
                value,
                style: PosTypography.number(context, size: 30),
              ),
              Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.divider)),
                ),
                child: Row(
                  children: [
                    if (footerDotColor != null) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: footerDotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ] else if (footerIcon != null) ...[
                      Icon(
                        footerIcon,
                        size: 14,
                        color: footerColor ?? p.textSecondary,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        footer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w500,
                          color: footerColor ?? p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RevenueOverviewCard extends StatelessWidget {
  const _RevenueOverviewCard({
    required this.period,
    required this.platformMrr,
    required this.onPeriodChanged,
  });

  final _RevPeriod period;
  final double platformMrr;
  final ValueChanged<_RevPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final mrr = platformMrr > 0 ? platformMrr : 1897.0;
    final isMonthly = period == _RevPeriod.monthly;

    final values = isMonthly
        ? [mrr * 0.52, mrr * 0.71, mrr * 0.85, mrr]
        : [mrr * 6.5, mrr * 8.9, mrr * 10.6, mrr * 12];
    final maxVal = isMonthly ? (mrr * 1.26) : (mrr * 14.5);
    final xLabels = isMonthly
        ? const ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4']
        : const ['Q1', 'Q2', 'Q3', 'Q4'];
    final growthText = isMonthly ? '+17.1%' : '+28.4%';

    String fmtShort(double v) {
      if (v >= 1000) return '₹${(v / 1000).toStringAsFixed(1)}k';
      return '₹${v.toInt()}';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Revenue Overview',
                        overflow: TextOverflow.ellipsis,
                        style: PosTypography.title(context, size: 16),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        growthText,
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: p.accentSoftText,
                          fontFeatures: PosTypography.tabular,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: p.pillTrack,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SegmentedTab(
                      label: 'Monthly',
                      selected: isMonthly,
                      onTap: () => onPeriodChanged(_RevPeriod.monthly),
                    ),
                    _SegmentedTab(
                      label: 'Yearly',
                      selected: !isMonthly,
                      onTap: () => onPeriodChanged(_RevPeriod.yearly),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 158,
            child: Row(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      fmtShort(maxVal),
                      style: TextStyle(fontSize: 11, color: p.textSecondary),
                    ),
                    Text(
                      fmtShort(maxVal / 2),
                      style: TextStyle(fontSize: 11, color: p.textSecondary),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 22),
                      child: Text(
                        '₹0',
                        style: TextStyle(fontSize: 11, color: p.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _RevenueAreaPainter(
                            values: values,
                            maxValue: maxVal,
                            lineStart: p.chartLineStart,
                            lineMid: p.chartLine,
                            lineEnd: p.chartLineEnd,
                            gridColor: p.divider,
                            labelColor: p.textPrimary,
                            surfaceColor: p.surface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final lbl in xLabels)
                            Text(
                              lbl,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RevenueAreaPainter extends CustomPainter {
  _RevenueAreaPainter({
    required this.values,
    required this.maxValue,
    required this.lineStart,
    required this.lineMid,
    required this.lineEnd,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
  });

  final List<double> values;
  final double maxValue;
  final Color lineStart;
  final Color lineMid;
  final Color lineEnd;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || maxValue <= 0) return;

    const topPad = 20.0;
    const bottomPad = 6.0;
    final h = size.height - topPad - bottomPad;
    final baseY = size.height - bottomPad;

    // Horizontal dashed gridlines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final frac in [0.0, 0.5]) {
      final y = topPad + h * frac;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, y), Offset((x + 4).clamp(0, size.width), y), gridPaint);
        x += 8;
      }
    }
    canvas.drawLine(Offset(0, baseY), Offset(size.width, baseY), gridPaint);

    final stepX = size.width / (values.length - 1);
    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = i * stepX;
      final y = topPad + h * (1 - (values[i] / maxValue).clamp(0.0, 1.0));
      pts.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final midX = (pts[i].dx + pts[i + 1].dx) / 2;
      linePath.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(pts.last.dx, baseY)
      ..lineTo(pts.first.dx, baseY)
      ..close();

    final areaPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, topPad),
        Offset(0, baseY),
        [
          lineEnd.withValues(alpha: 0.24),
          lineMid.withValues(alpha: 0.06),
          lineMid.withValues(alpha: 0.0),
        ],
        const [0.0, 0.65, 1.0],
      );
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..shader = ui.Gradient.linear(
        Offset(0, 0),
        Offset(size.width, 0),
        [lineStart, lineMid, lineEnd],
        const [0.0, 0.55, 1.0],
      );
    canvas.drawPath(linePath, linePaint);

    // Peak halo
    canvas.drawCircle(
      pts.last,
      9,
      Paint()..color = lineEnd.withValues(alpha: 0.2),
    );

    for (var i = 0; i < pts.length; i++) {
      final strokeColor = i == 0 ? lineStart : (i == pts.length - 1 ? lineEnd : lineMid);
      canvas.drawCircle(pts[i], 4.5, Paint()..color = surfaceColor);
      canvas.drawCircle(
        pts[i],
        4.5,
        Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );

      final v = values[i];
      final lbl = v >= 10000
          ? '₹${(v / 1000).toStringAsFixed(1)}k'
          : CurrencyFormatter.inr(v, decimals: 0);
      final tp = TextPainter(
        text: TextSpan(
          text: lbl,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: i == pts.length - 1 ? lineEnd : labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final tx = (pts[i].dx - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(tx, (pts[i].dy - 17).clamp(0.0, size.height)));
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueAreaPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.lineEnd != lineEnd;
  }
}

class _CompactSupportRow extends StatelessWidget {
  const _CompactSupportRow({
    required this.ticket,
    required this.onTap,
  });

  final SupportTicket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final isOpen = !ticket.isResolved;
    return Material(
      color: isOpen ? p.blueSoft.withValues(alpha: p.isDark ? 0.35 : 0.6) : p.surfaceSubtle,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isOpen ? const Color(0xFF2563EB).withValues(alpha: 0.35) : p.border,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: isOpen ? const Color(0xFF2563EB) : p.accentSoft,
                child: Text(
                  ticket.senderName.isNotEmpty
                      ? ticket.senderName.substring(0, 1).toUpperCase()
                      : 'C',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: isOpen ? Colors.white : p.accentSoftText,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      ticket.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.8, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isOpen)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'New',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.check_circle_rounded,
                  size: 17,
                  color: Color(0xFF16A34A),
                ),
              const SizedBox(width: 6),
              Text(
                'Open Chat →',
                style: TextStyle(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w700,
                  color: isOpen ? const Color(0xFF2563EB) : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerStoreCard extends StatelessWidget {
  const _CustomerStoreCard({
    required this.controller,
    required this.store,
    required this.onOpenDetails,
    required this.onExtend,
  });

  final PosController controller;
  final KiranaStore store;
  final void Function(int initialTab) onOpenDetails;
  final VoidCallback onExtend;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final storeTickets = controller.ticketsForStore(store);
    final openMsgs = storeTickets.where((t) => !t.isResolved).length;
    final hasResolvedOnly = storeTickets.isNotEmpty && openMsgs == 0;
    final isExpiring = store.isExpiringSoon || store.isExpired;

    final statusColor = !store.isActive || store.isExpired
        ? const Color(0xFFDC2626)
        : store.isExpiringSoon
            ? p.amberIcon
            : const Color(0xFF047857);
    final statusLabel = !store.isActive
        ? 'Suspended'
        : store.isExpired
            ? 'Expired'
            : '${store.daysRemaining}d left';
    final subLabel = !store.isActive
        ? 'Store suspended'
        : store.isExpired
            ? 'Renewal overdue'
            : store.isExpiringSoon
                ? 'Renewal due soon'
                : 'Subscription active';

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onOpenDetails(0),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: openMsgs > 0
                  ? const Color(0xFF2563EB).withValues(alpha: 0.55)
                  : isExpiring
                      ? p.amberIcon.withValues(alpha: 0.55)
                      : p.border,
              width: (openMsgs > 0 || isExpiring) ? 1.4 : 1,
            ),
            boxShadow: p.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: avatar + store name + days pill (+ unread msg badge)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isExpiring ? p.amberSoft : p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isExpiring
                            ? p.amberIcon.withValues(alpha: 0.3)
                            : p.border,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        store.storeName.isNotEmpty
                            ? store.storeName.substring(0, 1).toUpperCase()
                            : 'S',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: isExpiring ? p.amberIcon : p.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.storeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosTypography.title(context, size: 15),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          store.ownerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                            fontFeatures: PosTypography.tabular,
                          ),
                        ),
                      ),
                      if (openMsgs > 0) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => onOpenDetails(2),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.chat_bubble_rounded,
                                  size: 10,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '$openMsgs msg',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ] else if (hasResolvedOnly) ...[
                        const SizedBox(height: 4),
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: Color(0xFF16A34A),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      store.plan.label,
                      style: TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      subLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.8,
                        color: isExpiring ? p.amberIcon : p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.divider)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.mail_outline_rounded,
                          size: 15,
                          color: p.textTertiary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.2,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.call_outlined,
                          size: 15,
                          color: p.textTertiary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.2,
                              color: p.textSecondary,
                              fontFeatures: PosTypography.tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.divider)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onOpenDetails(1),
                        icon: Icon(
                          Icons.inventory_2_outlined,
                          size: 15,
                          color: p.textSecondary,
                        ),
                        label: Text(
                          'Products (${store.productCount})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 8,
                          ),
                          side: BorderSide(color: p.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onExtend,
                        icon: const Icon(Icons.event_repeat_rounded, size: 15),
                        label: const Text('Extend'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.primary,
                          foregroundColor: p.activePillTextColor,
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupportMessageCard extends StatelessWidget {
  const _SupportMessageCard({
    required this.ticket,
    required this.onTap,
  });

  final SupportTicket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final isOpen = !ticket.isResolved;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOpen
                  ? const Color(0xFF2563EB).withValues(alpha: 0.5)
                  : p.border,
              width: isOpen ? 1.4 : 1,
            ),
            boxShadow: p.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor:
                        isOpen ? const Color(0xFFDBEAFE) : p.accentSoft,
                    child: Text(
                      ticket.senderName.isNotEmpty
                          ? ticket.senderName.substring(0, 1).toUpperCase()
                          : 'C',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isOpen
                            ? const Color(0xFF1D4ED8)
                            : p.accentSoftText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ticket.senderName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosTypography.title(context, size: 14.2),
                        ),
                        Text(
                          ticket.contact,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.4,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isOpen)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 6, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'New',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 19,
                      color: Color(0xFF16A34A),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                ticket.message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.8,
                  color: p.textPrimary,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatShortDateTime(ticket.createdAt),
                      style: TextStyle(fontSize: 11, color: p.textTertiary),
                    ),
                  ),
                  Text(
                    'Open Chat →',
                    style: TextStyle(
                      fontSize: 11.6,
                      fontWeight: FontWeight.w700,
                      color: isOpen
                          ? const Color(0xFF2563EB)
                          : (p.isDark ? p.primaryBright : p.primary),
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
