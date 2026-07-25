import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';

/// How the hero band renders its subject.
enum HeroStyle {
  /// Bespoke vector motif drawn per screen.
  motif,

  /// The step icon seated on a gradient plate with a rotating dashed orbit.
  medallion,

  /// A large ghost silhouette behind the crisp icon.
  duotone,
}

/// Subject of the bespoke [HeroStyle.motif] artwork.
enum HeroMotif { hexMap, scanner, cards, fusion, trail }

/// Shared shell for every modal window in the app.
///
/// Ported from the Booklytics `RateUsModal` anatomy: a 168px hero band
/// (gradient, faint texture, pulsing glow, floating subject), a centred body,
/// and a centred action row. Screens supply content, never chrome.
class AppDialog extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onClose;
  final Widget child;

  /// Secondary action first, primary action last.
  final List<Widget> actions;

  /// Optional progress strip drawn under the title.
  final int? stepCount;
  final int? currentStep;

  /// Artwork for [HeroStyle.motif]; falls back to the icon when absent.
  final HeroMotif? motif;

  // TODO(hero-style): design decision pending between `motif` and `medallion`.
  // Once picked, delete this flag, `_HeroStylePicker`, the losing branches of
  // `_Hero._subject`, and the `heroStylePicker: true` in OnboardingGuideDialog.
  /// Temporary in-dialog control for comparing hero styles.
  final bool heroStylePicker;

  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onClose,
    required this.child,
    this.actions = const [],
    this.stepCount,
    this.currentStep,
    this.motif,
    this.heroStylePicker = false,
  });

  @override
  State<AppDialog> createState() => _AppDialogState();
}

class _AppDialogState extends State<AppDialog> with TickerProviderStateMixin {
  late final AnimationController _entry;
  late final AnimationController _ambient;
  late final AnimationController _spin;

  /// Kept static so the choice survives step changes while comparing.
  static HeroStyle _style = HeroStyle.motif;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..forward();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _entry.dispose();
    _ambient.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // cubic-bezier(.2,.9,.25,1) — the Booklytics modal entrance.
    final curve = CurvedAnimation(
      parent: _entry,
      curve: const Cubic(0.2, 0.9, 0.25, 1),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: AnimatedBuilder(
        animation: curve,
        builder: (context, child) => Opacity(
          opacity: curve.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - curve.value)),
            child: Transform.scale(scale: 0.95 + 0.05 * curve.value, child: child),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.borderSoft),
              boxShadow: AppShadows.glass,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              // Without stretch the hero collapses to the width of its widest
              // child, taking the close button with it.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    _Hero(
                      icon: widget.icon,
                      motif: widget.motif,
                      style: _style,
                      ambient: _ambient,
                      spin: _spin,
                    ),
                    if (widget.onClose != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: _CloseButton(onTap: widget.onClose!),
                      ),
                  ],
                ),
                // Drawn as a sibling, not as the hero's decoration: a
                // DecoratedBox border paints behind its child and the hero
                // content would cover it.
                Container(height: 1, color: AppColors.borderSoft),
                Padding(
                  // .rateus-body { padding: 20px 24px 6px }
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: AppText.dialogTitle,
                      ),
                      if (widget.stepCount != null && widget.currentStep != null) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: 150,
                          child: _StepBar(
                            count: widget.stepCount!,
                            current: widget.currentStep!,
                          ),
                        ),
                      ],
                      if (widget.subtitle != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          widget.subtitle!,
                          textAlign: TextAlign.center,
                          style: AppText.sectionLabel,
                        ),
                      ],
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: widget.child,
                      ),
                    ],
                  ),
                ),
                if (widget.actions.isNotEmpty)
                  Padding(
                    // .rateus-actions { padding: 16px 24px 22px; gap: 10px }
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 22),
                    child: IntrinsicHeight(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.actions,
                      ),
                    ),
                  ),
                if (widget.heroStylePicker)
                  _HeroStylePicker(
                    value: _style,
                    onChanged: (s) => setState(() => _style = s),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Hero ─────────────────────────────────────────────────────────────────────

class _Hero extends StatelessWidget {
  final IconData icon;
  final HeroMotif? motif;
  final HeroStyle style;
  final Animation<double> ambient;
  final Animation<double> spin;

  const _Hero({
    required this.icon,
    required this.motif,
    required this.style,
    required this.ambient,
    required this.spin,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // Width must be explicit: the parent Stack hands out loose constraints,
      // so the band would otherwise shrink to its widest child.
      width: double.infinity,
      height: 168,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          // linear-gradient(165deg, surface-container-high, surface-container)
          gradient: LinearGradient(
            begin: Alignment(-0.26, -1),
            end: Alignment(0.26, 1),
            colors: [AppColors.surfaceLight, AppColors.surface],
          ),
        ),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          alignment: Alignment.center,
          children: [
            const Positioned.fill(
              child: ClipRect(
                child: Opacity(
                  opacity: 0.18,
                  child: CustomPaint(painter: _PawTexturePainter()),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: ambient,
              builder: (context, _) {
                final t = Curves.easeInOut.transform(ambient.value);
                return Opacity(
                  opacity: 0.30 + 0.24 * t,
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        // Fades to a transparent *accent*: Colors.transparent is
                        // transparent black and would dull the halo to grey.
                        colors: [AppColors.accent, AppColors.accentClear],
                        stops: [0.0, 0.62],
                      ),
                    ),
                  ),
                );
              },
            ),
            AnimatedBuilder(
              animation: ambient,
              builder: (context, _) {
                final t = Curves.easeInOut.transform(ambient.value);
                return Transform.translate(
                  offset: Offset(0, -3.5 + 7 * (1 - t)),
                  child: _subject(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _subject() {
    switch (style) {
      case HeroStyle.motif:
        if (motif == null) return _crispIcon(74);
        return SizedBox(
          width: 116,
          height: 116,
          child: CustomPaint(painter: _MotifPainter(motif!)),
        );
      case HeroStyle.medallion:
        return _Medallion(icon: icon, spin: spin);
      case HeroStyle.duotone:
        return Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, size: 132, color: AppColors.accent18),
            _crispIcon(70),
          ],
        );
    }
  }

  Widget _crispIcon(double size) => Icon(
        icon,
        size: size,
        color: AppColors.accent,
        shadows: const [
          Shadow(color: Color(0x73000000), blurRadius: 18, offset: Offset(0, 6)),
        ],
      );
}

class _Medallion extends StatelessWidget {
  final IconData icon;
  final Animation<double> spin;

  const _Medallion({required this.icon, required this.spin});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 118,
      height: 118,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: spin,
            builder: (context, _) => Transform.rotate(
              angle: spin.value * 2 * math.pi,
              child: const SizedBox(
                width: 118,
                height: 118,
                child: CustomPaint(painter: _DashedOrbitPainter()),
              ),
            ),
          ),
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.surfaceLight, AppColors.surface],
              ),
              border: Border.all(color: AppColors.accent35, width: 1.5),
              boxShadow: const [
                BoxShadow(color: Color(0x59000000), blurRadius: 16, offset: Offset(0, 6)),
              ],
            ),
            child: Icon(icon, size: 44, color: AppColors.accent),
          ),
        ],
      ),
    );
  }
}

class _DashedOrbitPainter extends CustomPainter {
  const _DashedOrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.accent35
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    const dashes = 28;
    for (var i = 0; i < dashes; i++) {
      final start = (i / dashes) * 2 * math.pi;
      canvas.drawArc(rect.deflate(1), start, 0.11, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedOrbitPainter oldDelegate) => false;
}

// ── Bespoke motifs ───────────────────────────────────────────────────────────

class _MotifPainter extends CustomPainter {
  final HeroMotif motif;

  const _MotifPainter(this.motif);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = AppColors.accent;
    final soft = Paint()..color = AppColors.accent35;

    switch (motif) {
      case HeroMotif.hexMap:
        _hexMap(canvas, size, stroke, fill, soft);
      case HeroMotif.scanner:
        _scanner(canvas, size, stroke, fill);
      case HeroMotif.cards:
        _cards(canvas, size, stroke, soft, fill);
      case HeroMotif.fusion:
        _fusion(canvas, size, stroke, fill);
      case HeroMotif.trail:
        _trail(canvas, size, fill);
    }
  }

  /// Honeycomb of sectors with the claimed one lit and pinned.
  void _hexMap(Canvas canvas, Size size, Paint stroke, Paint fill, Paint soft) {
    const r = 21.0;
    final centre = Offset(size.width / 2, size.height / 2 + 4);
    final cells = <Offset>[
      Offset.zero,
      const Offset(0, -1),
      const Offset(0, 1),
      const Offset(-1, -0.5),
      const Offset(-1, 0.5),
      const Offset(1, -0.5),
      const Offset(1, 0.5),
    ];
    for (final c in cells) {
      final o = centre + Offset(c.dx * r * 1.5, c.dy * r * math.sqrt(3));
      final path = _hexPath(o, r - 2);
      if (c == Offset.zero) {
        canvas.drawPath(path, Paint()..color = AppColors.accent18);
      }
      canvas.drawPath(path, stroke..strokeWidth = c == Offset.zero ? 2.4 : 1.4);
    }
    // Pin in the claimed cell.
    canvas.drawCircle(centre.translate(0, -4), 5.5, fill);
    final tail = Path()
      ..moveTo(centre.dx - 4, centre.dy - 1)
      ..lineTo(centre.dx, centre.dy + 9)
      ..lineTo(centre.dx + 4, centre.dy - 1)
      ..close();
    canvas.drawPath(tail, fill);
    canvas.drawCircle(centre.translate(0, -4), 2.1, Paint()..color = AppColors.surface);
    canvas.drawCircle(centre.translate(0, 13), 6, soft..style = PaintingStyle.fill);
  }

  Path _hexPath(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  /// Viewfinder brackets closing in on a paw.
  void _scanner(Canvas canvas, Size size, Paint stroke, Paint fill) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: 84,
      height: 84,
    );
    const arm = 22.0;
    stroke.strokeWidth = 2.6;
    for (final corner in [
      [rect.topLeft, const Offset(1, 0), const Offset(0, 1)],
      [rect.topRight, const Offset(-1, 0), const Offset(0, 1)],
      [rect.bottomLeft, const Offset(1, 0), const Offset(0, -1)],
      [rect.bottomRight, const Offset(-1, 0), const Offset(0, -1)],
    ]) {
      final o = corner[0];
      final h = corner[1];
      final v = corner[2];
      canvas.drawLine(o, o + Offset(h.dx * arm, 0), stroke);
      canvas.drawLine(o, o + Offset(0, v.dy * arm), stroke);
    }
    canvas.drawLine(
      Offset(rect.left + 10, rect.center.dy),
      Offset(rect.right - 10, rect.center.dy),
      Paint()
        ..color = AppColors.accent35
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    _pawGlyph(canvas, rect.center, 34, fill.color);
  }

  /// A fanned stack of collected cards.
  void _cards(Canvas canvas, Size size, Paint stroke, Paint soft, Paint fill) {
    final c = Offset(size.width / 2, size.height / 2);
    const w = 52.0;
    const h = 68.0;
    for (final spec in [
      [-0.28, -16.0, 0.55],
      [0.0, 0.0, 1.0],
    ]) {
      final angle = spec[0];
      final dx = spec[1];
      final strong = spec[2] == 1.0;
      canvas.save();
      canvas.translate(c.dx + dx, c.dy);
      canvas.rotate(angle);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        const Radius.circular(8),
      );
      canvas.drawRRect(r, Paint()..color = strong ? AppColors.accent18 : AppColors.accent10);
      canvas.drawRRect(
        r,
        Paint()
          ..color = strong ? AppColors.accent : AppColors.accent35
          ..style = PaintingStyle.stroke
          ..strokeWidth = strong ? 2.2 : 1.4,
      );
      if (strong) _pawGlyph(canvas, Offset.zero, 26, fill.color);
      canvas.restore();
    }
  }

  /// Two orbits merging into a spark.
  void _fusion(Canvas canvas, Size size, Paint stroke, Paint fill) {
    final c = Offset(size.width / 2, size.height / 2);
    stroke.strokeWidth = 2.2;
    canvas.drawCircle(c.translate(-17, 0), 26, stroke);
    canvas.drawCircle(c.translate(17, 0), 26, stroke);
    canvas.drawCircle(c, 13, Paint()..color = AppColors.accent18);
    // Four-point spark.
    final spark = Path()
      ..moveTo(c.dx, c.dy - 22)
      ..quadraticBezierTo(c.dx + 3, c.dy - 3, c.dx + 22, c.dy)
      ..quadraticBezierTo(c.dx + 3, c.dy + 3, c.dx, c.dy + 22)
      ..quadraticBezierTo(c.dx - 3, c.dy + 3, c.dx - 22, c.dy)
      ..quadraticBezierTo(c.dx - 3, c.dy - 3, c.dx, c.dy - 22)
      ..close();
    canvas.drawPath(spark, fill);
  }

  /// A walking trail of prints receding into the distance.
  void _trail(Canvas canvas, Size size, Paint fill) {
    final start = Offset(size.width * 0.16, size.height * 0.84);
    for (var i = 0; i < 5; i++) {
      final t = i / 4;
      final o = Offset(
        start.dx + t * size.width * 0.66,
        start.dy - t * size.height * 0.62,
      );
      final side = i.isEven ? 6.0 : -6.0;
      _pawGlyph(
        canvas,
        o.translate(side, 0),
        30 - i * 3.4,
        AppColors.accent.withValues(alpha: 1.0 - t * 0.55),
        rotation: -0.5,
      );
    }
  }

  void _pawGlyph(Canvas canvas, Offset at, double size, Color color, {double rotation = 0}) {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.pets.codePoint),
        style: TextStyle(
          fontSize: size,
          fontFamily: Icons.pets.fontFamily,
          package: Icons.pets.fontPackage,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(rotation);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MotifPainter oldDelegate) => oldDelegate.motif != motif;
}

/// Even paw texture across the hero — the game's stand-in for the Booklytics
/// 26px lattice.
class _PawTexturePainter extends CustomPainter {
  const _PawTexturePainter();

  static const double _stepX = 74;
  static const double _stepY = 62;

  @override
  void paint(Canvas canvas, Size size) {
    var row = 0;
    for (double y = 10; y < size.height + _stepY; y += _stepY) {
      final offsetX = row.isEven ? 0.0 : _stepX / 2;
      var col = 0;
      for (double x = 8 + offsetX; x < size.width + _stepX; x += _stepX) {
        final tilt = ((row * 7 + col * 3) % 5 - 2) * 0.22;
        _paw(canvas, Offset(x, y), tilt, 11);
        col++;
      }
      row++;
    }
  }

  void _paw(Canvas canvas, Offset at, double angle, double glyphSize) {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.pets.codePoint),
        style: TextStyle(
          fontSize: glyphSize,
          fontFamily: Icons.pets.fontFamily,
          package: Icons.pets.fontPackage,
          color: AppColors.accent,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PawTexturePainter oldDelegate) => false;
}

// ── Chrome ───────────────────────────────────────────────────────────────────

class _CloseButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CloseButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x47000000),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const SizedBox(
          width: 32,
          height: 32,
          child: Icon(Icons.close_rounded, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}

class _StepBar extends StatelessWidget {
  final int count;
  final int current;

  const _StepBar({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(count, (index) {
        final bool passed = index <= current;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: passed ? AppColors.accent : AppColors.accent18,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
          ),
        );
      }),
    );
  }
}

/// TEMPORARY: lets us compare hero treatments side by side in the running app.
class _HeroStylePicker extends StatelessWidget {
  final HeroStyle value;
  final ValueChanged<HeroStyle> onChanged;

  const _HeroStylePicker({required this.value, required this.onChanged});

  static const _labels = {
    HeroStyle.motif: 'Мотив',
    HeroStyle.medallion: 'Медальон',
    HeroStyle.duotone: 'Дуотон',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.borderGlass)),
      ),
      child: Column(
        children: [
          Text('Hero style — preview', style: AppText.sectionLabel.copyWith(fontSize: 10)),
          const SizedBox(height: 8),
          Row(
            children: HeroStyle.values.map((s) {
              final selected = s == value;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => onChanged(s),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.accent18 : Colors.transparent,
                        border: Border.all(
                          color: selected ? AppColors.accent : AppColors.borderGlass,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        _labels[s]!,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: selected ? AppColors.accent : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Inset card used inside dialogs to call out a hint or an affordance.
class AppDialogHint extends StatelessWidget {
  final String text;
  final IconData icon;

  const AppDialogHint(this.text, {super.key, this.icon = Icons.touch_app_rounded});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderGlass),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: AppColors.accent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
