import 'dart:math';
import 'package:flutter/material.dart';

class PulsatingHelpIcon extends StatefulWidget {
  final VoidCallback onTap;
  final Color glowColor;

  const PulsatingHelpIcon({
    super.key,
    required this.onTap,
    required this.glowColor,
  });

  @override
  State<PulsatingHelpIcon> createState() => _PulsatingHelpIconState();
}

class _PulsatingHelpIconState extends State<PulsatingHelpIcon> with SingleTickerProviderStateMixin {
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
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final double scale = 1.0 + 0.08 * sin(_controller.value * pi * 2);
          final double opacity = 0.4 + 0.4 * _controller.value;
          final double blurRadius = 8.0 + 8.0 * _controller.value;

          return Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                shape: BoxShape.circle,
                border: Border.all(
                  color: widget.glowColor.withOpacity(opacity),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.glowColor.withOpacity(opacity * 0.5),
                    blurRadius: blurRadius,
                    spreadRadius: 1.0,
                  ),
                ],
              ),
              child: const Icon(
                Icons.help_outline,
                color: Colors.white,
                size: 20,
              ),
            ),
          );
        },
      ),
    );
  }
}
