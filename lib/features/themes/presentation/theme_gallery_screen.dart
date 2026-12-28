import 'package:flutter/material.dart';

import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';

enum _ThemeFilter { all, light, dark }

class ThemeGalleryScreen extends StatefulWidget {
  const ThemeGalleryScreen({super.key, required this.controller});

  final PosController controller;

  @override
  State<ThemeGalleryScreen> createState() => _ThemeGalleryScreenState();
}

class _ThemeGalleryScreenState extends State<ThemeGalleryScreen> {
  _ThemeFilter _filter = _ThemeFilter.all;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.posTheme;
        final filtered = kPosThemes.where((t) {
          return switch (_filter) {
            _ThemeFilter.all => true,
            _ThemeFilter.light => !t.isDark,
            _ThemeFilter.dark => t.isDark,
          };
        }).toList();

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            title: const Text('Themes'),
          ),
          body: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All (${kPosThemes.length})',
                      selected: _filter == _ThemeFilter.all,
                      onTap: () => setState(() => _filter = _ThemeFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label:
                          'Light (${kPosThemes.where((t) => !t.isDark).length})',
                      selected: _filter == _ThemeFilter.light,
                      onTap: () => setState(() => _filter = _ThemeFilter.light),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label:
                          'Dark (${kPosThemes.where((t) => t.isDark).length})',
                      selected: _filter == _ThemeFilter.dark,
                      onTap: () => setState(() => _filter = _ThemeFilter.dark),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final theme = filtered[index];
                    final isSelected = theme.id == widget.controller.theme.id;
                    return ThemePreviewCard(
                      palette: theme,
                      isSelected: isSelected,
                      onTap: () {
                        widget.controller.setTheme(theme.id);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              duration: const Duration(milliseconds: 1400),
                              content: Text('Theme switched to ${theme.name}'),
                            ),
                          );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      selectedColor: p.primary,
      backgroundColor: p.surface,
      side: BorderSide(color: selected ? p.primary : p.border),
      labelStyle: TextStyle(
        fontSize: 12.2,
        fontWeight: FontWeight.w600,
        color: selected ? p.activePillTextColor : p.textSecondary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }
}

/// Miniature phone mockup previewing a POS theme palette.
class ThemePreviewCard extends StatelessWidget {
  const ThemePreviewCard({
    super.key,
    required this.palette,
    required this.isSelected,
    required this.onTap,
  });

  final PosThemePalette palette;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBorder = isSelected ? palette.primary : context.posTheme.border;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          color: context.posTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: activeBorder,
            width: isSelected ? 2.4 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: palette.primary.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : context.posTheme.cardShadow,
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  color: palette.canvas,
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    children: [
                      // Mini top bar
                      Row(
                        children: [
                          _MiniDot(color: palette.surface, border: palette.border),
                          const Spacer(),
                          Container(
                            width: 34,
                            height: 4,
                            decoration: BoxDecoration(
                              color: palette.textPrimary.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const Spacer(),
                          _MiniDot(color: palette.surface, border: palette.border),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Mini hero card
                      Container(
                        height: 36,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: palette.heroGradient,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 24,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: palette.heroForeground.withValues(alpha: 0.8),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                Container(
                                  width: 26,
                                  height: 5.5,
                                  decoration: BoxDecoration(
                                    color: palette.heroForeground,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(
                                3,
                                (_) => Container(
                                  width: 18,
                                  height: 2.5,
                                  decoration: BoxDecoration(
                                    color: palette.heroForeground.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      // Mini 2x2 KPI grid
                      Row(
                        children: [
                          Expanded(child: _MiniKpi(palette: palette)),
                          const SizedBox(width: 4),
                          Expanded(child: _MiniKpi(palette: palette)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Mini chart card
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: palette.border, width: 0.6),
                          ),
                          padding: const EdgeInsets.all(5),
                          child: CustomPaint(
                            painter: _MiniSparklinePainter(color: palette.chartLine),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      // Mini bottom bar + FAB
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            height: 12,
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: palette.border, width: 0.6),
                            ),
                          ),
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: palette.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        palette.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w700,
                          color: context.posTheme.textPrimary,
                        ),
                      ),
                      Text(
                        palette.isDark ? 'Dark' : 'Light',
                        style: TextStyle(
                          fontSize: 10.6,
                          fontWeight: FontWeight.w500,
                          color: context.posTheme.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: palette.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: palette.fabIconColor,
                    ),
                  )
                else
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      gradient: palette.heroGradient,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.border, width: 0.8),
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

class _MiniDot extends StatelessWidget {
  const _MiniDot({required this.color, required this.border});

  final Color color;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 0.6),
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({required this.palette});

  final PosThemePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 20,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: palette.border, width: 0.6),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 8,
            height: 4,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Container(
            width: 22,
            height: 3.5,
            decoration: BoxDecoration(
              color: palette.textPrimary.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  _MiniSparklinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = [
      Offset(0, size.height * 0.78),
      Offset(size.width * 0.34, size.height * 0.56),
      Offset(size.width * 0.68, size.height * 0.36),
      Offset(size.width, size.height * 0.16),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final midX = (pts[i].dx + pts[i + 1].dx) / 2;
      path.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()..color = color.withValues(alpha: 0.22),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) =>
      oldDelegate.color != color;
}
