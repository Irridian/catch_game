import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/theme.dart';

/// Your Squad, built the way the Booklytics Library is: one row of small view
/// buttons switches the same data between a full-width list, a cover grid and a
/// dense grid. The card itself follows `.book-card` — a white wash with an
/// accent hairline, not a grey box — plus a rarity gradient that fades out from
/// the right edge.
enum SquadView { list, grid, compact }

int squadColumns(SquadView view) {
  switch (view) {
    case SquadView.list:
      return 1;
    case SquadView.grid:
      return 3;
    case SquadView.compact:
      return 4;
  }
}

double squadAspect(SquadView view) {
  switch (view) {
    case SquadView.list:
      return 3.4;
    case SquadView.grid:
      return 0.53;
    case SquadView.compact:
      return 0.55;
  }
}

double squadSpacing(SquadView view) => view == SquadView.list ? 0 : 10;

/// List rows run edge to edge, like `grid-column: 1 / -1` in the Library — a
/// full-bleed row with a divider, not a card floating inside a margin.
double squadPadding(SquadView view) => view == SquadView.list ? 0 : 20;

/// The rarity read: a glow anchored to the right edge that falls off in both
/// axes.
///
/// A plain horizontal gradient fills the whole rectangle, so the colour reaches
/// the top and bottom edges — stack a few rows of the same tier and they weld
/// into one block with a hard seam at every boundary, which reads as banding.
/// Fading vertically as well keeps each row's glow an island.
/// `.book-card`: a white wash with an accent hairline, never a grey box.
BoxDecoration _cardShell({required double radius, bool featured = false}) {
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    color: AppColors.cardWash,
    border: Border.all(
      color: featured
          ? AppColors.accent.withValues(alpha: 0.55)
          : AppColors.accent.withValues(alpha: 0.12),
      width: featured ? 1.5 : 1,
    ),
  );
}

/// Stretches a radial gradient sideways, so one shader can fall off fast
/// vertically and slowly horizontally.
class _StretchX extends GradientTransform {
  final double factor;

  const _StretchX(this.factor);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final ox = bounds.right;
    return Matrix4.identity()
      ..translateByDouble(ox, 0, 0, 1)
      ..scaleByDouble(factor, 1.0, 1.0, 1.0)
      ..translateByDouble(-ox, 0, 0, 1);
  }
}

class _RarityGlow extends CustomPainter {
  final Color tone;
  final double strength;

  const _RarityGlow({required this.tone, required this.strength});

  /// One 64×64 tile of noise, generated once for the whole app.
  ///
  /// Skia draws gradients exactly, and a wide ramp from a low alpha down to
  /// zero over a near-black page only has a few dozen distinct 8-bit values —
  /// so it steps in visible bands. A pinch of noise scatters the boundaries.
  static ui.Image? _noise;

  static ui.Image _noiseTile() {
    final cached = _noise;
    if (cached != null) return cached;
    const size = 64;
    final rng = math.Random(7);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint();
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = rng.nextInt(256);
        paint.color = Color.fromARGB(255, v, v, v);
        canvas.drawRect(
          Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
          paint,
        );
      }
    }
    final image = recorder.endRecording().toImageSync(size, size);
    _noise = image;
    return image;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (size.isEmpty) return;

    // A single shader instead of a gradient plus a masking pass: `saveLayer`
    // allocates an offscreen target, and thirteen of those per frame is what
    // pushed the raster thread past its budget.
    final vertical = size.height * 0.55;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.centerRight,
          radius: 0.55,
          transform: _StretchX((size.width * 0.95) / vertical),
          colors: [
            tone.withValues(alpha: strength),
            tone.withValues(alpha: strength * 0.30),
            tone.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );

    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..color = const Color(0x08FFFFFF)
        ..shader = ImageShader(
          _noiseTile(),
          TileMode.repeated,
          TileMode.repeated,
          Matrix4.identity().storage,
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _RarityGlow old) =>
      old.tone != tone || old.strength != strength;
}

Widget _photo(String? url, {double pad = 6, int decodeWidth = 320}) {
  if (url == null || url.isEmpty) {
    return const Center(
      child: Icon(Icons.pets_rounded, color: AppColors.textFaint, size: 28),
    );
  }
  return Padding(
    padding: EdgeInsets.all(pad),
    child: Image.network(
      url,
      // The cutouts are full-resolution PNGs; decoding them at native size for
      // a thumbnail costs memory and upload time for pixels nobody sees.
      cacheWidth: decodeWidth,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Center(
        child: Icon(Icons.pets_rounded, color: AppColors.textFaint, size: 28),
      ),
    ),
  );
}

class SquadCard extends StatelessWidget {
  final SquadView view;
  final Map<String, dynamic> pet;
  final String name;
  final bool featured;
  final bool injured;
  final VoidCallback onTap;

  const SquadCard({
    super.key,
    required this.view,
    required this.pet,
    required this.name,
    required this.featured,
    required this.injured,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final rarity = pet['rarity'] as String?;
    final tone = AppColors.forRarity(rarity);
    final url = pet['cutout_photo_url'] as String?;
    final level = '${AppLanguage.translate('home_stat_level')} ${pet['level'] ?? 1}';

    late final Widget body;
    switch (view) {
      case SquadView.list:
        body = _list(tone, rarity, url, level);
      case SquadView.grid:
        body = _grid(tone, rarity, url, level);
      case SquadView.compact:
        body = _compact(tone, url);
    }

    // Its own layer, so scrolling re-composites the card instead of repainting
    // its gradient and photo.
    return RepaintBoundary(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: injured
            ? Opacity(opacity: 0.55, child: body)
            : body,
      ),
    );
  }

  // Full-width row: the Library's default. No card chrome, just a divider —
  // rows in a column read as a list, boxes in a column read as clutter.
  Widget _list(Color tone, String? rarity, String? url, String level) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x14E4EBF2))),
      ),
      child: CustomPaint(
        painter: _RarityGlow(tone: tone, strength: 0.22),
        child: Row(
        children: [
          const SizedBox(width: 20),
          SizedBox(width: 96, child: _photo(url, pad: 6, decodeWidth: 240)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    color:
                        featured ? AppColors.accent : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                _RarityChip(rarity: rarity, tone: tone),
                const SizedBox(height: 5),
                Text(level,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ),
          if (injured)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child:
                  Icon(Icons.healing_rounded, size: 16, color: AppColors.error),
            ),
          const SizedBox(width: 20),
        ],
        ),
      ),
    );
  }

  Widget _grid(Color tone, String? rarity, String? url, String level) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _cardShell(radius: 10, featured: featured),
      child: CustomPaint(
        painter: _RarityGlow(tone: tone, strength: 0.30),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 2 / 3, child: _photo(url)),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color:
                        featured ? AppColors.accent : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(level,
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _compact(Color tone, String? url) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _cardShell(radius: 8, featured: featured),
      child: CustomPaint(
        painter: _RarityGlow(tone: tone, strength: 0.30),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 2 / 3, child: _photo(url, pad: 4, decodeWidth: 220)),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 1, 6, 6),
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: featured ? AppColors.accent : AppColors.textPrimary,
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _RarityChip extends StatelessWidget {
  final String? rarity;
  final Color tone;

  const _RarityChip({required this.rarity, required this.tone});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        AppLanguage.translate(rarity ?? 'foundling'),
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: tone,
        ),
      ),
    );
  }
}

/// The `.lib-fv-btn` trio from the Library header.
class SquadViewToggle extends StatelessWidget {
  final SquadView current;
  final ValueChanged<SquadView> onPick;

  const SquadViewToggle({
    super.key,
    required this.current,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    Widget button(SquadView view, IconData icon) {
      final active = view == current;
      return GestureDetector(
        onTap: () => onPick(view),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: Icon(
            icon,
            size: 17,
            color: active ? AppColors.accent : AppColors.textFaint,
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(SquadView.list, Icons.view_list_rounded),
        button(SquadView.grid, Icons.grid_view_rounded),
        button(SquadView.compact, Icons.apps_rounded),
      ],
    );
  }
}
