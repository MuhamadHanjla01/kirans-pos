import 'package:flutter/material.dart';

import '../core/models/pos_models.dart';
import '../core/state/pos_controller.dart';
import '../core/theme/pos_theme.dart';
import '../features/admin/presentation/admin_login_screen.dart';
import '../features/admin/presentation/super_admin_screen.dart';

/// Standalone separate Super Admin Portal website (`http://localhost:8095`).
class KiranAdminApp extends StatefulWidget {
  const KiranAdminApp({
    super.key,
    this.initialRole,
    this.autoLoadPersistence = true,
  });

  final UserRole? initialRole;
  final bool autoLoadPersistence;

  @override
  State<KiranAdminApp> createState() => _KiranAdminAppState();
}

class _KiranAdminAppState extends State<KiranAdminApp> {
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
        final Widget home;
        if (widget.autoLoadPersistence &&
            !_controller.isHydrated &&
            _controller.currentRole == null) {
          home = Scaffold(
            backgroundColor: palette.canvas,
            body: Center(
              child: CircularProgressIndicator(color: palette.primary),
            ),
          );
        } else if (_controller.currentRole == UserRole.superAdmin) {
          home = SuperAdminScreen(controller: _controller);
        } else {
          home = AdminLoginScreen(controller: _controller);
        }

        return MaterialApp(
          title: "Kiran's POS — Super Admin Portal",
          debugShowCheckedModeBanner: false,
          theme: buildPosThemeData(palette),
          home: home,
        );
      },
    );
  }
}
