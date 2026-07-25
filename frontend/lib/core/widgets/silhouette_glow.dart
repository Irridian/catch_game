import 'dart:ui';
import 'package:flutter/material.dart';

class SilhouetteGlow extends StatefulWidget {
  final String imageUrl;
  final Color glowColor;
  final double padding;

  const SilhouetteGlow({
    super.key,
    required this.imageUrl,
    required this.glowColor,
    this.padding = 0.0,
  });

  @override
  State<SilhouetteGlow> createState() => _SilhouetteGlowState();
}

class _SilhouetteGlowState extends State<SilhouetteGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrl.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(widget.padding),
        child: Icon(Icons.pets, color: widget.glowColor, size: 48),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Animate the blur and scale for a breathing glow effect
        final blur = 2.0 + 3.0 * _controller.value;
        final scale = 1.03 + 0.02 * _controller.value;
        final opacity = 0.6 + 0.4 * _controller.value;

        return Padding(
          padding: EdgeInsets.all(widget.padding),
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.passthrough,
            children: [
              // Outer Soft Glow Silhouette
              Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal),
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(widget.glowColor, BlendMode.srcIn),
                      child: Image.network(
                        widget.imageUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => const SizedBox(),
                      ),
                    ),
                  ),
                ),
              ),
              
              // Inner Sharp Outline
              Transform.scale(
                scale: 1.02,
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(widget.glowColor.withOpacity(0.8), BlendMode.srcIn),
                  child: Image.network(
                    widget.imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const SizedBox(),
                  ),
                ),
              ),

              // Foreground Original Image
              Image.network(
                widget.imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Icon(Icons.pets, color: widget.glowColor, size: 48);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
