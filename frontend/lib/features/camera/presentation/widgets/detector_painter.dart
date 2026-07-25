import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';

class DetectorPainter extends CustomPainter {
  final Rect boundingBox;
  final Size imageSize;
  final String label;

  DetectorPainter({
    required this.boundingBox,
    required this.imageSize,
    required this.label,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Рассчитываем коэффициенты масштабирования кадра камеры под размер экрана
    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    // Пересчитываем координаты рамки
    final double left = boundingBox.left * scaleX;
    final double top = boundingBox.top * scaleY;
    final double right = boundingBox.right * scaleX;
    final double bottom = boundingBox.bottom * scaleY;
    
    final rect = Rect.fromLTRB(left, top, right, bottom);

    // Рисуем красивую размытую внешнюю тень для эффекта свечения
    final paintShadow = Paint()
      ..color = AppColors.accent.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(16)),
      paintShadow,
    );

    // Основная неоновая линия рамки
    final paintRect = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(16)),
      paintRect,
    );

    // Рисуем полупрозрачную плашку с текстом класса над рамкой
    final textPainter = TextPainter(
      text: TextSpan(
        text: label.toUpperCase(),
        style: const TextStyle(
          color: AppColors.background,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    
    textPainter.layout();

    final textBackgroundRect = Rect.fromLTWH(
      rect.left,
      rect.top - 24 > 0 ? rect.top - 24 : rect.top,
      textPainter.width + 16,
      24,
    );

    final paintTextBg = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(textBackgroundRect, const Radius.circular(6)),
      paintTextBg,
    );

    textPainter.paint(
      canvas,
      Offset(textBackgroundRect.left + 8, textBackgroundRect.top + 4),
    );
  }

  @override
  bool shouldRepaint(covariant DetectorPainter oldDelegate) {
    return oldDelegate.boundingBox != boundingBox || oldDelegate.label != label;
  }
}
