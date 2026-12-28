import 'package:flutter/material.dart';

import 'support_chat_sheet.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';

/// Full-height balanced store-only login screen adapting across all 20 themes.
/// Super Admin lives strictly on its own separate portal website.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final PosController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _errorText;

  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitLogin() {
    FocusScope.of(context).unfocus();
    final err = widget.controller.loginStore(
      emailOrPhone: _emailController.text,
      password: _passwordController.text,
    );
    if (err != null && mounted) {
      setState(() => _errorText = err);
    }
  }

  void _openSupportSheet() {
    showSupportChatSheet(context, controller: widget.controller);
  }

  void _unusedOldSupportSheet() {
    final p = context.posTheme;
    final nameCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    String? modalError;
    bool sending = false;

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
            final inset = MediaQuery.of(context).viewInsets.bottom;
            final accentText = p.isDark ? p.primaryBright : p.primary;
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + inset),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: p.accentSoft,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.support_agent_rounded,
                            color: accentText,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Help & Support',
                                style: PosTypography.title(context, size: 17.5),
                              ),
                              Text(
                                'Send your issue directly to Admin',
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
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Store Name / Your Name *',
                        prefixIcon: Icon(Icons.storefront_outlined, size: 19),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: contactCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Phone or Email *',
                        hintText: '+91 98XXXXXXXX',
                        prefixIcon: Icon(Icons.phone_outlined, size: 19),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: messageCtrl,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Describe your issue *',
                        hintText: 'Login issue, plan renewal, billing help...',
                        alignLabelWithHint: true,
                      ),
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        modalError!,
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: sending
                            ? null
                            : () async {
                                if (nameCtrl.text.trim().isEmpty ||
                                    contactCtrl.text.trim().isEmpty ||
                                    messageCtrl.text.trim().isEmpty) {
                                  setModalState(
                                    () =>
                                        modalError = 'Please fill all fields.',
                                  );
                                  return;
                                }
                                setModalState(() {
                                  sending = true;
                                  modalError = null;
                                });
                                await widget.controller.submitSupportTicket(
                                  senderName: nameCtrl.text,
                                  contact: contactCtrl.text,
                                  message: messageCtrl.text,
                                );
                                if (!sheetContext.mounted) return;
                                Navigator.pop(sheetContext);
                                if (!mounted) return;
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Message sent to Admin! We will contact you shortly.',
                                    ),
                                  ),
                                );
                              },
                        icon: sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 18),
                        label: const Text(
                          'Send to Support',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.primary,
                          foregroundColor: p.activePillTextColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;

    return Scaffold(
      backgroundColor: p.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    // Full-bleed curved gradient hero header
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: p.heroGradient,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(36),
                        ),
                        boxShadow: p.heroShadow,
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(36),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              right: -46,
                              top: -52,
                              child: Container(
                                width: 210,
                                height: 210,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: p.heroArcOverlay,
                                ),
                              ),
                            ),
                            Positioned(
                              left: -34,
                              bottom: -48,
                              child: Container(
                                width: 155,
                                height: 155,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: p.heroForeground.withValues(alpha: 0.05),
                                ),
                              ),
                            ),
                            SafeArea(
                              bottom: false,
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 34, 24, 72),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(17),
                                            border: Border.all(
                                              color: p.heroForeground
                                                  .withValues(alpha: 0.25),
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Image.asset(
                                            'assets/images/app_logo.png',
                                            width: 56,
                                            height: 56,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.heroOverlay,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: p.heroForeground
                                                  .withValues(alpha: 0.16),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.verified_rounded,
                                                size: 13,
                                                color: p.heroForeground,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'POS Suite',
                                                style: TextStyle(
                                                  fontSize: 11.4,
                                                  fontWeight: FontWeight.w700,
                                                  color: p.heroForeground,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 24),
                                    Text(
                                      "Kiran's POS",
                                      style: TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        color: p.heroForeground,
                                        letterSpacing: -0.6,
                                        height: 1.15,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      'Fast billing, barcode scanning, inventory & khata in one place.',
                                      style: TextStyle(
                                        fontSize: 13.8,
                                        color: p.heroMutedForeground,
                                        height: 1.38,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        _HeroFeaturePill(
                                          icon: Icons.bolt_rounded,
                                          label: 'Fast Billing',
                                          fg: p.heroForeground,
                                          bg: p.heroOverlay,
                                        ),
                                        _HeroFeaturePill(
                                          icon: Icons.qr_code_scanner_rounded,
                                          label: 'Barcode Scan',
                                          fg: p.heroForeground,
                                          bg: p.heroOverlay,
                                        ),
                                        _HeroFeaturePill(
                                          icon: Icons.menu_book_outlined,
                                          label: 'Khata',
                                          fg: p.heroForeground,
                                          bg: p.heroOverlay,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Overlapping Login Card + Feature Highlights + Support Footer
                    Expanded(
                      child: Transform.translate(
                        offset: const Offset(0, -38),
                        child: FadeTransition(
                          opacity: _fadeAnim,
                          child: SlideTransition(
                            position: _slideAnim,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      24,
                                      20,
                                      24,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.surface,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(color: p.border),
                                      boxShadow: p.cardShadow,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: p.accentSoft,
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                              ),
                                              child: Icon(
                                                Icons.lock_open_rounded,
                                                size: 19,
                                                color: accentText,
                                              ),
                                            ),
                                            const SizedBox(width: 11),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Store Login',
                                                    style: PosTypography.title(
                                                      context,
                                                      size: 18.5,
                                                    ),
                                                  ),
                                                  Text(
                                                    'Welcome back! Sign in to continue',
                                                    style: TextStyle(
                                                      fontSize: 12.2,
                                                      color: p.textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 22),

                                        Text(
                                          'Email or Phone',
                                          style: TextStyle(
                                            fontSize: 12.4,
                                            fontWeight: FontWeight.w600,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        TextField(
                                          controller: _emailController,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          onChanged: (_) {
                                            if (_errorText != null) {
                                              setState(() => _errorText = null);
                                            }
                                          },
                                          decoration: InputDecoration(
                                            hintText: 'you@store.in',
                                            filled: true,
                                            fillColor: p.surfaceSubtle,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 15,
                                            ),
                                            prefixIcon: Icon(
                                              Icons.person_outline_rounded,
                                              color: accentText,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 15),

                                        Text(
                                          'Password',
                                          style: TextStyle(
                                            fontSize: 12.4,
                                            fontWeight: FontWeight.w600,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        TextField(
                                          controller: _passwordController,
                                          obscureText: _obscurePassword,
                                          textInputAction: TextInputAction.done,
                                          onSubmitted: (_) => _submitLogin(),
                                          onChanged: (_) {
                                            if (_errorText != null) {
                                              setState(() => _errorText = null);
                                            }
                                          },
                                          decoration: InputDecoration(
                                            hintText: 'Enter password',
                                            filled: true,
                                            fillColor: p.surfaceSubtle,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 15,
                                            ),
                                            prefixIcon: Icon(
                                              Icons.lock_outline_rounded,
                                              color: accentText,
                                              size: 20,
                                            ),
                                            suffixIcon: IconButton(
                                              onPressed: () => setState(
                                                () => _obscurePassword =
                                                    !_obscurePassword,
                                              ),
                                              icon: Icon(
                                                _obscurePassword
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                        .visibility_off_outlined,
                                                size: 20,
                                                color: p.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ),

                                        if (_errorText != null) ...[
                                          const SizedBox(height: 12),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 9,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.isDark
                                                  ? const Color(0xFF3A1A1A)
                                                  : const Color(0xFFFEE2E2),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.error_outline_rounded,
                                                  size: 17,
                                                  color: p.isDark
                                                      ? const Color(0xFFFCA5A5)
                                                      : const Color(0xFFB91C1C),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _errorText!,
                                                    style: TextStyle(
                                                      fontSize: 12.2,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: p.isDark
                                                          ? const Color(
                                                              0xFFFCA5A5,
                                                            )
                                                          : const Color(
                                                              0xFFB91C1C,
                                                            ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],

                                        const SizedBox(height: 22),

                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.centerLeft,
                                              end: Alignment.centerRight,
                                              colors: [
                                                p.primary,
                                                p.primaryBright,
                                              ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(15),
                                            boxShadow: p.fabShadow,
                                          ),
                                          child: Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              onTap: _submitLogin,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  vertical: 16,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      'Login to Store',
                                                      style: TextStyle(
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: p
                                                            .activePillTextColor,
                                                        letterSpacing: 0.1,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Icon(
                                                      Icons
                                                          .arrow_forward_rounded,
                                                      size: 19,
                                                      color:
                                                          p.activePillTextColor,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(height: 16),

                                  // Balanced 3-tile highlight strip filling the mid space nicely
                                  const Row(
                                    children: [
                                      Expanded(
                                        child: _HighlightTile(
                                          icon: Icons.print_outlined,
                                          title: 'Print & WA',
                                          subtitle: 'Instant bills',
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: _HighlightTile(
                                          icon: Icons.qr_code_scanner_rounded,
                                          title: 'Fast Scan',
                                          subtitle: 'Bars + digits',
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: _HighlightTile(
                                          icon: Icons.inventory_2_outlined,
                                          title: 'Auto Stock',
                                          subtitle: 'Saved offline',
                                        ),
                                      ),
                                    ],
                                  ),

                                  const Spacer(),
                                  const SizedBox(height: 18),

                                  // Full-width Support Card anchored cleanly near bottom
                                  Material(
                                    color: p.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: _openSupportSheet,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 13,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(18),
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
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Icon(
                                                Icons.support_agent_rounded,
                                                color: accentText,
                                                size: 21,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Help & Support',
                                                    style: TextStyle(
                                                      fontSize: 13.8,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: p.textPrimary,
                                                    ),
                                                  ),
                                                  Text(
                                                    'Facing an issue? Message Admin directly',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11.6,
                                                      color: p.textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              color: p.textSecondary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 14),
                                  Text(
                                    'Need a store account? Contact your administrator.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.8,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    "Kiran's POS · v2.0",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 10.8,
                                      color: p.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HighlightTile extends StatelessWidget {
  const _HighlightTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accentText),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.4,
              color: p.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFeaturePill extends StatelessWidget {
  const _HeroFeaturePill({
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
  });

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.2,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
