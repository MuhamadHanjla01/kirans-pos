import 'package:flutter/material.dart';

import '../../../../core/theme/pos_theme.dart';

class TopHeaderBar extends StatelessWidget {
  const TopHeaderBar({
    super.key,
    required this.title,
    required this.onMenuTap,
    required this.onNotificationTap,
    this.unreadCount = 0,
  });

  final String title;
  final VoidCallback onMenuTap;
  final VoidCallback onNotificationTap;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          _CircleHeaderButton(
            tooltip: 'Menu',
            icon: Icons.menu_rounded,
            onTap: onMenuTap,
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PosTypography.title(context, size: 18, weight: FontWeight.w700),
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _CircleHeaderButton(
                tooltip: 'Notifications',
                icon: Icons.notifications_none_rounded,
                onTap: onNotificationTap,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 9,
                  top: 9,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: p.primaryBright,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.surface, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CircleHeaderButton extends StatelessWidget {
  const _CircleHeaderButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: p.surface,
          shape: BoxShape.circle,
          border: Border.all(color: p.border, width: 1),
          boxShadow: p.circularButtonShadow,
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(
              icon,
              size: 21,
              color: p.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
