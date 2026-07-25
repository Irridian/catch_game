import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';

/// The lit platform an animal stands on: a glowing hoop, a lattice cage rising
/// out of its rim, and the cutout itself haloed in the same colour.
///
/// Home shows the latest catch on it in the accent colour; a pet's own profile
/// shows that pet on it in its rarity colour. One implementation, one [tone].
class StageParams {
  final double stageHeight;
  final double ringWidth; // fraction of stage width
  final double ringFlatten; // ring height / ring width
  final double ringY; // fraction of stage height
  final double subjectScale; // multiples of ring height
  final double subjectDrop; // multiples of ring height, below ring centre
  final double gridOpacity;
  final double gridDepth; // how tall the cage rising from the rim is
  final double gridSpread; // how much the cage narrows toward the top
  final double gridGlow; // bloom along the cage, strongest at its sides
  final double glow;
  final double ringDepth; // px between the hoop's top and bottom rim
  final double haloStrength; // accent bloom around the silhouette
  final bool maskCage; // erase the lattice from the animal's footprint

  const StageParams({
    this.stageHeight = 235,
    this.ringWidth = 0.746,
    this.ringFlatten = 0.348,
    this.ringY = 0.701,
    this.subjectScale = 1.40,
    this.subjectDrop = 0.50,
    this.gridOpacity = 0.25,
    this.gridDepth = 144,
    this.gridSpread = 0,
    this.gridGlow = 0.40,
    this.glow = 0.50,
    this.ringDepth = 5.8,
    this.haloStrength = 0.15,
    this.maskCage = true,
  });

  StageParams copyWith({
    double? stageHeight,
    double? ringWidth,
    double? ringFlatten,
    double? ringY,
    double? subjectScale,
    double? subjectDrop,
    double? gridOpacity,
    double? gridDepth,
    double? gridSpread,
    double? gridGlow,
    double? glow,
    double? ringDepth,
    double? haloStrength,
    bool? maskCage,
  }) =>
      StageParams(
        stageHeight: stageHeight ?? this.stageHeight,
        ringWidth: ringWidth ?? this.ringWidth,
        ringFlatten: ringFlatten ?? this.ringFlatten,
        ringY: ringY ?? this.ringY,
        subjectScale: subjectScale ?? this.subjectScale,
        subjectDrop: subjectDrop ?? this.subjectDrop,
        gridOpacity: gridOpacity ?? this.gridOpacity,
        gridDepth: gridDepth ?? this.gridDepth,
        gridSpread: gridSpread ?? this.gridSpread,
        gridGlow: gridGlow ?? this.gridGlow,
        glow: glow ?? this.glow,
        ringDepth: ringDepth ?? this.ringDepth,
        haloStrength: haloStrength ?? this.haloStrength,
        maskCage: maskCage ?? this.maskCage,
      );

  Map<String, dynamic> toMap() => {
        'stageHeight': stageHeight,
        'ringWidth': ringWidth,
        'ringFlatten': ringFlatten,
        'ringY': ringY,
        'subjectScale': subjectScale,
        'subjectDrop': subjectDrop,
        'gridOpacity': gridOpacity,
        'gridDepth': gridDepth,
        'gridSpread': gridSpread,
        'gridGlow': gridGlow,
        'glow': glow,
        'ringDepth': ringDepth,
        'haloStrength': haloStrength,
        'maskCage': maskCage,
      };

  /// Compared by value so the painters can tell a real change from a rebuild.
  @override
  bool operator ==(Object other) =>
      other is StageParams &&
      other.stageHeight == stageHeight &&
      other.ringWidth == ringWidth &&
      other.ringFlatten == ringFlatten &&
      other.ringY == ringY &&
      other.subjectScale == subjectScale &&
      other.subjectDrop == subjectDrop &&
      other.gridOpacity == gridOpacity &&
      other.gridDepth == gridDepth &&
      other.gridSpread == gridSpread &&
      other.gridGlow == gridGlow &&
      other.glow == glow &&
      other.ringDepth == ringDepth &&
      other.haloStrength == haloStrength &&
      other.maskCage == maskCage;

  @override
  int get hashCode => Object.hash(
        stageHeight,
        ringWidth,
        ringFlatten,
        ringY,
        subjectScale,
        subjectDrop,
        gridOpacity,
        gridDepth,
        gridSpread,
        gridGlow,
        glow,
        ringDepth,
        haloStrength,
        maskCage,
      );

  factory StageParams.fromMap(Map<String, dynamic> m) {
    double v(String k, double fallback) =>
        (m[k] as num?)?.toDouble() ?? fallback;
    const d = StageParams();
    return StageParams(
      stageHeight: v('stageHeight', d.stageHeight),
      ringWidth: v('ringWidth', d.ringWidth),
      ringFlatten: v('ringFlatten', d.ringFlatten),
      ringY: v('ringY', d.ringY),
      subjectScale: v('subjectScale', d.subjectScale),
      subjectDrop: v('subjectDrop', d.subjectDrop),
      gridOpacity: v('gridOpacity', d.gridOpacity),
      gridDepth: v('gridDepth', d.gridDepth),
      gridSpread: v('gridSpread', d.gridSpread),
      gridGlow: v('gridGlow', d.gridGlow),
      glow: v('glow', d.glow),
      ringDepth: v('ringDepth', d.ringDepth),
      haloStrength: v('haloStrength', d.haloStrength),
      maskCage: m['maskCage'] as bool? ?? d.maskCage,
    );
  }
}


const String stageTuningKey = 'stage_tuning';

final ValueNotifier<StageParams> stageTuning =
    ValueNotifier<StageParams>(const StageParams());
/// Proportions read off the reference mock, expressed against the stage width
/// so every part agrees: hoop, animal and lattice are all derived here.
class _StageGeometry {
  final Size size;
  final StageParams p;
  const _StageGeometry(this.size, this.p);

  Rect get ring {
    final w = size.width * p.ringWidth;
    final h = w * p.ringFlatten;
    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height * p.ringY),
      width: w,
      height: h,
    );
  }

  double get subjectHeight => ring.height * p.subjectScale;
  double get subjectBottom => ring.center.dy + ring.height * p.subjectDrop;

  /// The lattice sits behind the animal and must survive its halo, so it
  /// reaches past the silhouette on both sides.
  Rect get lattice => Rect.fromCenter(
        center: Offset(size.width / 2, ring.top - 46),
        width: size.width * 0.66,
        height: 132,
      );
}

/// out by the file's frame puts the animal wherever the exporter happened to
/// leave it. Cropping to the opaque bounds makes every pet fill the same box.
class _Subject {
  final ui.Image image;
  final Rect bounds;

  /// Per-column height of the topmost opaque pixel, as a fraction of [bounds]
  /// (-1 where the column is empty). Everything at or below this line is the
  /// animal's own footprint — including the gaps between its legs, which are
  /// transparent but must not show the lattice through them.
  final List<double> topProfile;

  const _Subject(this.image, this.bounds, this.topProfile);
}

final Map<String, Future<_Subject>> _subjectCache = {};

Future<_Subject> _resolveSubject(String url) {
  return _subjectCache.putIfAbsent(url, () async {
    final completer = Completer<ui.Image>();
    final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        completer.complete(info.image);
        stream.removeListener(listener);
      },
      onError: (error, stack) {
        completer.completeError(error);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    final image = await completer.future;

    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final whole = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    if (data == null) return _Subject(image, whole, const []);

    final bytes = data.buffer.asUint8List();
    int minX = image.width, minY = image.height, maxX = -1, maxY = -1;
    // Rows are scanned top-down, so the first hit in a column is its top edge.
    final columnTop = List<int>.filled((image.width / 2).ceil(), -1);
    // Every 2nd pixel is plenty to find the silhouette and halves the scan.
    for (var y = 0; y < image.height; y += 2) {
      final row = y * image.width * 4;
      for (var x = 0; x < image.width; x += 2) {
        if (bytes[row + x * 4 + 3] > 24) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          final c = x >> 1;
          if (columnTop[c] < 0) columnTop[c] = y;
        }
      }
    }
    if (maxX < 0) return _Subject(image, whole, const []);

    final span = (maxY + 2 - minY).toDouble();
    final profile = <double>[];
    for (var c = minX >> 1; c <= maxX >> 1; c++) {
      final t = columnTop[c];
      profile.add(t < 0 ? -1 : ((t - minY) / span).clamp(0.0, 1.0));
    }

    return _Subject(
      image,
      Rect.fromLTRB(
        minX.toDouble(),
        minY.toDouble(),
        (maxX + 2).toDouble(),
        (maxY + 2).toDouble(),
      ),
      profile,
    );
  });
}

/// Where the animal lands on the stage. Shared so the lattice mask and the
/// photo itself cannot drift apart.
Rect _subjectRect(_Subject subject, Size size, StageParams p) {
  final src = subject.bounds;
  final geo = _StageGeometry(size, p);
  final h = geo.subjectHeight;
  final w = src.width * (h / src.height);
  return Rect.fromLTWH((size.width - w) / 2, geo.subjectBottom - h, w, h);
}

/// The animal's footprint: its top outline, closed off at the bottom of the
/// stage. Used to erase the lattice from everything the animal occupies.
Path _subjectFootprint(_Subject subject, Rect dst, double floor) {
  final profile = subject.topProfile;
  if (profile.isEmpty) return Path()..addRect(Rect.fromLTRB(dst.left, dst.top, dst.right, floor));

  final path = Path()..moveTo(dst.left, floor);
  for (var i = 0; i < profile.length; i++) {
    final x = dst.left + dst.width * (i + 0.5) / profile.length;
    final t = profile[i];
    path.lineTo(x, t < 0 ? floor : dst.top + dst.height * t);
  }
  path
    ..lineTo(dst.right, floor)
    ..close();
  return path;
}

/// The rim highlight: the same hue lifted toward white.
Color _lift(Color tone) => Color.lerp(tone, Colors.white, 0.28)!;

class _SubjectPainter extends CustomPainter {
  final _Subject subject;
  final StageParams params;
  final Color tone;

  const _SubjectPainter(this.subject, this.params, this.tone);

  /// The halo costs two full-size blurred draws of the cutout. It only depends
  /// on the subject, the box and the strength, so it is rasterised once and
  /// replayed as a plain image afterwards.
  static String? _haloKey;
  static ui.Image? _halo;

  @override
  void paint(Canvas canvas, Size size) {
    final src = subject.bounds;
    final dst = _subjectRect(subject, size, params);

    void draw(Canvas target, Paint paint, Rect rect) =>
        target.drawImageRect(subject.image, src, rect, paint);

    if (params.haloStrength > 0) {
      final key = '${identityHashCode(subject)}|${dst.width.toStringAsFixed(1)}'
          '|${dst.height.toStringAsFixed(1)}|${params.haloStrength}|${tone.toARGB32()}';
      // The bloom spreads well past the photo's box, so the raster gets a
      // margin — without it the glow would be sliced off square.
      const margin = 64.0;
      if (_haloKey != key) {
        final recorder = ui.PictureRecorder();
        final scratch = Canvas(recorder);
        for (final pass in const [[26.0, 1.0, 1.06], [9.0, 1.18, 1.02]]) {
          final sigma = pass[0];
          final opacity = (pass[1] * params.haloStrength).clamp(0.0, 1.0);
          final grow = pass[2];
          draw(
            scratch,
            Paint()
              ..colorFilter =
                  ColorFilter.mode(tone, BlendMode.srcATop)
              ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
              ..color = Colors.white.withValues(alpha: opacity),
            Rect.fromCenter(
              center: Offset(margin + dst.width / 2, margin + dst.height / 2),
              width: dst.width * grow,
              height: dst.height * grow,
            ),
          );
        }
        _halo?.dispose();
        _halo = recorder.endRecording().toImageSync(
              (dst.width + margin * 2).ceil().clamp(1, 4096),
              (dst.height + margin * 2).ceil().clamp(1, 4096),
            );
        _haloKey = key;
      }
      final halo = _halo;
      if (halo != null) {
        canvas.drawImage(
          halo,
          dst.topLeft - const Offset(margin, margin),
          Paint(),
        );
      }
    }

    draw(canvas, Paint(), dst);
  }

  @override
  bool shouldRepaint(covariant _SubjectPainter old) =>
      old.subject != subject || old.params != params || old.tone != tone;
}

/// The stage: a flat lattice patch, the glowing hoop and its light. Everything
/// is derived from [_StageGeometry] so the parts cannot drift apart.
class _StagePainter extends CustomPainter {
  final StageParams p;
  final Color tone;
  final _Subject? subject;

  /// Position of the travelling highlight: 0 at the rim, 1 at the top of the
  /// cage. Null leaves the lattice still.
  final double? sweep;

  /// 0..1, swelling and settling the hoop's own glow. Null holds it steady.
  final double? breath;

  const _StagePainter(this.p, this.tone,
      {this.subject, this.sweep, this.breath});

  @override
  void paint(Canvas canvas, Size size) {
    final geo = _StageGeometry(size, p);
    final ring = geo.ring;

    final cx = ring.center.dx;
    final cy = ring.center.dy;
    final rx = ring.width / 2;
    final ry = ring.height / 2;

    // ── The cage: a lattice rising out of the hoop itself ──
    // Every spoke starts on a point of the rim ellipse and climbs to the
    // matching point of the top hoop, so the mesh is welded to the ring instead
    // of floating behind it. Hoops flatten as they rise because they approach
    // eye level — that flattening is what reads as volume.
    canvas.saveLayer(Offset.zero & size, Paint());

    final height = p.gridDepth;
    final taper = p.gridSpread;

    double hoopRx(double t) => rx * (1 - taper * t);
    double hoopRy(double t) => ry * (1 - 0.8 * t);
    double hoopY(double t) => cy - height * t;

    void drawCage(Paint paint) {
      const spokes = 24;
      for (var i = 0; i < spokes; i++) {
        final a = 2 * math.pi * i / spokes;
        final cos = math.cos(a);
        final sin = math.sin(a);
        canvas.drawLine(
          Offset(cx + rx * cos, cy + ry * sin),
          Offset(cx + hoopRx(1) * cos, hoopY(1) + hoopRy(1) * sin),
          paint,
        );
      }

      const hoops = 5;
      for (var k = 1; k <= hoops; k++) {
        final t = k / hoops;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, hoopY(t)),
            width: hoopRx(t) * 2,
            height: hoopRy(t) * 2,
          ),
          paint,
        );
      }
    }

    // Bloom pass first, so the crisp mesh sits on top of its own light. The
    // gradient keeps the centre clear — behind the animal the haze would only
    // grey out its silhouette — and lets it bank up at the sides, as in the mock.
    if (p.gridGlow > 0) {
      final cageRect = Rect.fromLTRB(cx - rx, hoopY(1), cx + rx, cy);
      drawCage(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11)
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              tone.withValues(alpha: p.gridGlow),
              tone.withValues(alpha: p.gridGlow * 0.12),
              tone.withValues(alpha: p.gridGlow),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(cageRect),
      );
    }

    drawCage(
      Paint()
        ..color = tone.withValues(alpha: p.gridOpacity)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );

    // Bands of light climbing the cage.
    //
    // One band alone snaps: it reaches the top and reappears at the rim in the
    // same frame. So the wave is drawn at several phases an octave apart — as
    // one leaves through the top its successor is already entering at the rim —
    // and each is faded in and out by an envelope so neither end pops.
    final s = sweep;
    if (s != null) {
      // The shader spans further than the cage in both directions, which lets a
      // band sit partly outside without its gradient stops leaving 0..1.
      const overshoot = 0.35;
      const halo = 0.22;
      final span = 1 + overshoot * 2;
      final cageHeight = cy - hoopY(1);
      final shaderRect = Rect.fromLTRB(
        0,
        hoopY(1) - cageHeight * overshoot,
        size.width,
        cy + cageHeight * overshoot,
      );

      void drawSweep(double at) {
        final fadeIn = ((at + 0.15) / 0.4).clamp(0.0, 1.0);
        final fadeOut = ((1.15 - at) / 0.4).clamp(0.0, 1.0);
        final strength = fadeIn * fadeOut;
        if (strength <= 0.01) return;

        final centre = (at + overshoot) / span;
        final width = halo / span;
        drawCage(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                tone.withValues(alpha: 0),
                tone.withValues(alpha: 0.85 * strength),
                tone.withValues(alpha: 0),
              ],
              stops: [
                (centre - width).clamp(0.0, 1.0),
                centre.clamp(0.0, 1.0),
                (centre + width).clamp(0.0, 1.0),
              ],
            ).createShader(shaderRect),
        );
      }

      drawSweep(s - 1);
      drawSweep(s);
    }

    // Punch the animal's own footprint out of the lattice. The cutouts are not
    // solid — a pug has daylight between its legs — and a mesh showing through
    // those gaps reads as the animal being transparent rather than standing in
    // front of the cage. Behind and beside it the mesh stays.
    final masked = subject;
    if (masked != null && p.maskCage) {
      canvas.drawPath(
        _subjectFootprint(
            masked, _subjectRect(masked, size, p), size.height),
        Paint()..blendMode = BlendMode.dstOut,
      );
    }

    // Dissolve the cage upward so it has no cut-off top edge.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0),
            Colors.black.withValues(alpha: 0.35),
            Colors.black,
          ],
          stops: const [0, 0.45, 1],
        ).createShader(
          Rect.fromLTRB(0, hoopY(1) - 20, size.width, cy),
        ),
    );
    canvas.restore();

    // ── Golden pool of light under the animal ──
    // Clipped to the hoop: a blurred oval left free would bleed past the rim
    // and read as fog rather than as light lying on the platform.
    final ringPath = Path()..addOval(ring);
    canvas.save();
    canvas.clipPath(ringPath);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, ring.center.dy + 4),
        width: ring.width * 0.78,
        height: ring.height * 1.05,
      ),
      Paint()
        ..color = tone.withValues(alpha: p.glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
    );
    canvas.restore();

    // ── Light emanating from the hoop itself ──
    // Breathing moves both the strength and the spread: a glow that only
    // changes opacity reads as a flicker, one that also widens reads as light.
    final swell = breath == null ? 1.0 : 0.55 + 1.05 * breath!;
    canvas.drawOval(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26 * swell
        ..color = tone.withValues(alpha: (0.26 * swell).clamp(0.0, 1.0))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 26 * swell),
    );
    canvas.drawOval(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = tone.withValues(alpha: (0.42 * swell).clamp(0.0, 1.0))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * swell),
    );

    // ── The hoop, as a solid band with real thickness ──
    // Two rims a few pixels apart with the shaded side wall between them: the
    // wall is only visible along the front arc, because on the back arc the
    // hoop's own top face hides it. That difference is what sells the volume.
    final lowerPath = Path()..addOval(ring.shift(Offset(0, p.ringDepth)));
    final wall = Path.combine(PathOperation.difference, lowerPath, ringPath);
    canvas.drawPath(
      wall,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(tone, AppColors.background, 0.55)!,
            Color.lerp(tone, AppColors.background, 0.85)!,
          ],
        ).createShader(ring.shift(Offset(0, p.ringDepth))),
    );

    // The lower rim: catching much less light than the top edge.
    canvas.drawPath(
      lowerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = tone.withValues(alpha: 0.55),
    );

    // The top rim, brightest at the front arc.
    canvas.drawOval(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tone.withValues(alpha: 0.5),
            _lift(tone),
          ],
        ).createShader(ring),
    );
  }

  @override
  bool shouldRepaint(covariant _StagePainter old) =>
      old.p != p ||
      old.subject != subject ||
      old.tone != tone ||
      old.sweep != sweep ||
      old.breath != breath;
}

/// Public entry point: an animal on its stage, tinted by [tone].
class PetStage extends StatefulWidget {
  final String? url;
  final Color tone;

  /// Overrides the shared tuning, e.g. for a shorter stage on a profile page.
  final StageParams? params;

  /// Runs a band of light up the lattice, over and over.
  final bool animateCage;

  const PetStage({
    super.key,
    required this.url,
    required this.tone,
    this.params,
    this.animateCage = false,
  });

  @override
  State<PetStage> createState() => _PetStageState();
}

class _PetStageState extends State<PetStage> with TickerProviderStateMixin {
  AnimationController? _rise;
  AnimationController? _breath;

  @override
  void initState() {
    super.initState();
    if (widget.animateCage) _start();
  }

  @override
  void didUpdateWidget(covariant PetStage old) {
    super.didUpdateWidget(old);
    if (widget.animateCage && _rise == null) _start();
    if (!widget.animateCage && _rise != null) _stop();
  }

  void _start() {
    _rise = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    // Deliberately not a divisor of the sweep: matching periods would make the
    // two effects land together every cycle and read as one pulse.
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
  }

  void _stop() {
    _rise?.dispose();
    _breath?.dispose();
    _rise = null;
    _breath = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.url;
    final tone = widget.tone;
    return ValueListenableBuilder<StageParams>(
      valueListenable: stageTuning,
      builder: (context, tuned, _) {
        final p = widget.params ?? tuned;
        // Its own layer: without it the stage repaints on every frame the page
        // scrolls, and its paint is the most expensive in the app.
        return RepaintBoundary(
          child: SizedBox(
            height: p.stageHeight,
            width: double.infinity,
            // One resolved cutout feeds both painters: the background needs the
            // silhouette to mask its lattice, the foreground to draw it.
            child: FutureBuilder<_Subject>(
              future: (source == null || source.isEmpty)
                  ? null
                  : _resolveSubject(source),
              builder: (context, snapshot) {
                final subject = snapshot.data;
                return Stack(
                  alignment: Alignment.bottomCenter,
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: _rise == null
                          ? CustomPaint(
                              painter: _StagePainter(p, tone, subject: subject),
                            )
                          : AnimatedBuilder(
                              animation: Listenable.merge([_rise, _breath]),
                              builder: (context, _) => CustomPaint(
                                painter: _StagePainter(
                                  p,
                                  tone,
                                  subject: subject,
                                  sweep: _rise!.value,
                                  breath: Curves.easeInOut
                                      .transform(_breath!.value),
                                ),
                              ),
                            ),
                    ),
                    if (subject != null)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SubjectPainter(subject, p, tone),
                        ),
                      )
                    else if (source == null || source.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 40),
                        child: Icon(Icons.pets_rounded,
                            size: 96, color: AppColors.textFaint),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
