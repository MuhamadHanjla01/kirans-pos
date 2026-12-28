import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/pos_models.dart';
import '../core/state/pos_controller.dart';
import '../core/theme/pos_theme.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/shell/presentation/pos_shell.dart';

/// Main Store POS application (Super Admin runs as a separate website).
class KiranPosApp extends StatefulWidget {
  const KiranPosApp({
    super.key,
    this.initialRole,
    this.autoLoadPersistence = true,
  });

  final UserRole? initialRole;
  final bool autoLoadPersistence;

  @override
  State<KiranPosApp> createState() => _KiranPosAppState();
}

class _KiranPosAppState extends State<KiranPosApp> {
  late final PosController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PosController(
      initialRole: widget.initialRole,
      autoLoadPersistence: widget.autoLoadPersistence,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final palette = _controller.theme;
        final overlayStyle = palette.isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: palette.canvas,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: palette.canvas,
              );

        final Widget homeScreen;
        if (widget.autoLoadPersistence &&
            !_controller.isHydrated &&
            _controller.currentRole == null) {
          homeScreen = Scaffold(
            backgroundColor: palette.canvas,
            body: Center(
              child: CircularProgressIndicator(color: palette.primary),
            ),
          );
        } else if (_controller.currentRole == UserRole.storeOwner) {
          homeScreen = PosShell(controller: _controller);
        } else {
          homeScreen = LoginScreen(controller: _controller);
        }

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: MaterialApp(
            title: "Kiran's POS",
            debugShowCheckedModeBanner: false,
            theme: buildPosThemeData(palette),
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              return LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth <= 500) {
                    return child;
                  }
                  return ColoredBox(
                    color: palette.frameBackdrop,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: palette.isDark ? 0.45 : 0.14,
                                ),
                                blurRadius: 36,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRect(child: child),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
            home: homeScreen,
          ),
        );
      },
    );
  }
}
