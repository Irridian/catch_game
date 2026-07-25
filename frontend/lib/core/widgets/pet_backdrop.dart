import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';

/// Atmospheric backdrop for an animal cutout.
///
/// The design language asks for cutouts to float free of rigid containers, with
/// depth carried by tonal layering and a soft rarity-coloured aura rather than
/// by shadows. The scene is chosen by rarity, not per animal, so the tier is
/// legible at a glance: the same backdrop appears on the squad card and inside
/// the pet's profile.
enum PetBackdropStyle {
  /// A wide, soft pool of rarity light behind the subject.
  aura,

  /// A beam falling from above onto a lit floor.
  spotlight,

  /// Concentric hoops, echoing the stage on Home.
  rings,

  /// A faint perspective lattice rising behind the subject.
  lattice,

  /// Scattered out-of-focus motes.
  dust,

  /// A low bright arc with open sky above it. Not bound to a tier — available
  /// for surfaces that need a variant of their own.
  horizon,
}

/// Which scene each tier gets, plainest first. A Foundling is 60% of any
/// collection, so its backdrop stays quiet on purpose; the drama is reserved
/// for the tiers that are actually rare.
const Map<String, PetBackdropStyle> _styleByRarity = {
  'foundling': PetBackdropStyle.aura,
  'stray': PetBackdropStyle.dust,
  'explorer': PetBackdropStyle.lattice,
  'aristocrat': PetBackdropStyle.rings,
  'phantom': PetBackdropStyle.spotlight,
};

/// Rarer tiers glow harder.
const Map<String, double> _intensityByRarity = {
  'foundling': 0.45,
  'stray': 0.75,
  'explorer': 0.9,
  'aristocrat': 1.05,
  'phantom': 1.25,
};

class PetBackdrop extends StatelessWidget {
  /// One of the five tiers. Anything unrecognised falls back to Foundling.
  final String? rarity;

  /// Anything stable and unique per animal — its row id works. Only the
  /// scattered variants use it, to keep their motes from repeating card to card.
  final String seed;

  /// Overrides the tier's scene. Handy for previews.
  final PetBackdropStyle? style;

  /// Overrides the tier's glow. Drop it on small surfaces like list thumbnails.
  final double? intensity;

  /// Overrides the rarity colour.
  final Color? tone;

  final Widget? child;

  const PetBackdrop({
    super.key,
    required this.rarity,
    this.seed = '',
    this.style,
    this.intensity,
    this.tone,
    this.child,
  });

  static PetBackdropStyle styleFor(String? rarity) =>
      _styleByRarity[rarity] ?? PetBackdropStyle.aura;

  static double intensityFor(String? rarity) =>
      _intensityByRarity[rarity] ?? 0.45;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BackdropPainter(
        style: style ?? styleFor(rarity),
        tone: tone ?? AppColors.forRarity(rarity),
        intensity: intensity ?? intensityFor(rarity),
        seed: _stableHash(seed),
      ),
      child: child,
    );
  }
}

/// FNV-1a. `String.hashCode` is not stable across platforms, and a backdrop
/// that changes between web and Android would look like a bug.
int _stableHash(String value) {
  var hash = 0x811c9dc5;
  for (var i = 0; i < value.length; i++) {
    hash ^= value.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash;
}

class _BackdropPainter extends CustomPainter {
  final PetBackdropStyle style;
  final Color tone;
  final double intensity;
  final int seed;

  const _BackdropPainter({
    required this.style,
    required this.tone,
    required this.intensity,
    required this.seed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Base: the same tonal layering every card shares, so the variants read as
    // one family rather than six different cards.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(AppColors.surfaceLight, tone, _a(0.18))!,
            AppColors.surface,
          ],
        ).createShader(rect),
    );

    switch (style) {
      case PetBackdropStyle.aura:
        _aura(canvas, size);
      case PetBackdropStyle.spotlight:
        _spotlight(canvas, size);
      case PetBackdropStyle.rings:
        _rings(canvas, size);
      case PetBackdropStyle.lattice:
        _lattice(canvas, size);
      case PetBackdropStyle.dust:
        _dust(canvas, size);
      case PetBackdropStyle.horizon:
        _horizon(canvas, size);
    }

    // A vignette on every variant: it pushes the corners back and keeps the
    // subject the brightest thing in the frame.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: [
            AppColors.background.withValues(alpha: 0),
            AppColors.background.withValues(alpha: 0.45),
          ],
          stops: const [0.55, 1],
        ).createShader(rect),
    );
  }

  double _a(double base) => (base * intensity).clamp(0.0, 1.0);

  void _aura(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.52);
    canvas.drawCircle(
      centre,
      size.width * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            tone.withValues(alpha: _a(0.30)),
            tone.withValues(alpha: _a(0.10)),
            tone.withValues(alpha: 0),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(
          Rect.fromCircle(center: centre, radius: size.width * 0.62),
        ),
    );
  }

  void _spotlight(Canvas canvas, Size size) {
    // The beam: narrow at the top, spreading to the floor.
    final beam = Path()
      ..moveTo(size.width * 0.34, -size.height * 0.1)
      ..lineTo(size.width * 0.66, -size.height * 0.1)
      ..lineTo(size.width * 1.02, size.height * 0.9)
      ..lineTo(size.width * -0.02, size.height * 0.9)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tone.withValues(alpha: _a(0.22)),
            tone.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );

    // The floor it lands on.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.88),
        width: size.width * 0.9,
        height: size.height * 0.22,
      ),
      Paint()
        ..color = tone.withValues(alpha: _a(0.26))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
  }

  void _rings(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.74);
    for (var i = 1; i <= 4; i++) {
      final t = i / 4;
      canvas.drawOval(
        Rect.fromCenter(
          center: centre,
          width: size.width * 0.4 + size.width * 0.62 * t,
          height: size.height * 0.12 + size.height * 0.2 * t,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = tone.withValues(alpha: _a(0.34 * (1 - t * 0.7))),
      );
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: centre,
        width: size.width * 0.55,
        height: size.height * 0.16,
      ),
      Paint()
        ..color = tone.withValues(alpha: _a(0.22))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }

  void _lattice(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = tone.withValues(alpha: _a(0.20));

    final cx = size.width / 2;
    final floor = size.height * 0.86;
    final horizon = size.height * 0.18;

    for (var c = -4; c <= 4; c++) {
      canvas.drawLine(
        Offset(cx + c * size.width * 0.16, floor),
        Offset(cx + c * size.width * 0.055, horizon),
        paint,
      );
    }
    for (var r = 1; r <= 5; r++) {
      final t = math.pow(r / 5, 1.7).toDouble();
      final y = horizon + (floor - horizon) * t;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Fade the mesh out at the top so it has no cut edge.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0),
            Colors.black,
          ],
          stops: const [0.05, 0.6],
        ).createShader(Offset.zero & size),
    );
  }

  void _dust(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    for (var i = 0; i < 14; i++) {
      final r = size.width * (0.02 + rng.nextDouble() * 0.07);
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        r,
        Paint()
          ..color = tone.withValues(alpha: _a(0.05 + rng.nextDouble() * 0.16))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.9),
      );
    }
  }

  void _horizon(Canvas canvas, Size size) {
    final y = size.height * 0.72;
    canvas.drawRect(
      Rect.fromLTRB(0, y - size.height * 0.5, size.width, y),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tone.withValues(alpha: 0),
            tone.withValues(alpha: _a(0.24)),
          ],
        ).createShader(
          Rect.fromLTRB(0, y - size.height * 0.5, size.width, y),
        ),
    );
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..strokeWidth = 1
        ..color = tone.withValues(alpha: _a(0.5)),
    );
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..strokeWidth = 5
        ..color = tone.withValues(alpha: _a(0.3))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) =>
      old.style != style ||
      old.tone != tone ||
      old.intensity != intensity ||
      old.seed != seed;
}
