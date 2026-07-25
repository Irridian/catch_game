import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:ultralytics_yolo/ultralytics_yolo.dart';

class DetectedObjectData {
  final String label;
  final double confidence;
  final Rect boundingBox; // Нормализованные координаты [0..1]

  const DetectedObjectData({
    required this.label,
    required this.confidence,
    required this.boundingBox,
  });
}

class MLService {
  YOLO? _yolo;
  bool _isInitialized = false;

  // Категории которые нас интересуют (COCO labels)
  static const Set<String> _targetClasses = {'cat', 'dog', 'bird'};

  // Mapping COCO class indexes to names
  static const Map<int, String> _cocoIndexToLabel = {
    14: 'bird',
    15: 'cat',
    16: 'dog',
  };

  static String _resolveClassName(YOLOResult result) {
    final String rawName = result.className.toLowerCase().trim();
    
    // Check if it's already one of the target labels
    if (rawName == 'cat' || rawName == 'dog' || rawName == 'bird') {
      return rawName;
    }
    
    // Check if it's in the format "class <ID>"
    if (rawName.startsWith('class ')) {
      final idStr = rawName.substring(6).trim();
      final id = int.tryParse(idStr);
      if (id != null && _cocoIndexToLabel.containsKey(id)) {
        return _cocoIndexToLabel[id]!;
      }
    }
    
    // Fallback using dynamic classIndex check
    try {
      final dynamic dynResult = result;
      final int? index = dynResult.classIndex as int?;
      if (index != null && _cocoIndexToLabel.containsKey(index)) {
        return _cocoIndexToLabel[index]!;
      }
    } catch (_) {}

    return rawName;
  }

  // Пороги фильтрации
  static const double _confThreshold = 0.45; // 45% уверенность
  static const double _sizeThreshold = 0.15; // 15% площади кадра

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _yolo = YOLO(
        modelPath: 'assets/ml/yolo11n.tflite',
        task: YOLOTask.detect,
        useGpu: false, // CPU для стабильности на первом запуске
      );
      final success = await _yolo!.loadModel();
      if (!success) {
        throw Exception('YOLO loadModel() returned false');
      }
      _isInitialized = true;
      debugPrint('[MLService] YOLO11n model loaded successfully.');
    } catch (e) {
      debugPrint('[MLService] Error loading YOLO11n model: $e');
      rethrow;
    }
  }

  /// Обрабатывает файл изображения. Возвращает DetectedObjectData если:
  ///   1. Класс == cat / dog / bird
  ///   2. Confidence >= 45%
  ///   3. Площадь normalizedBox >= 15% кадра
  Future<DetectedObjectData?> processImageFile(String imagePath, {void Function(String)? onLog}) async {
    if (!_isInitialized || _yolo == null) {
      onLog?.call('Initializing YOLO model...');
      await initialize();
    }

    try {
      final Uint8List bytes = await File(imagePath).readAsBytes();

      onLog?.call('Running YOLO inference...');
      final Map<String, dynamic> rawResult = await _yolo!.predict(
        bytes,
        confidenceThreshold: 0.25,
        iouThreshold: 0.45,
      );

      final List<dynamic> detectionsList =
          (rawResult['detections'] as List<dynamic>?) ?? [];

      debugPrint('[MLService] YOLO raw detections: ${detectionsList.length}');

      // Парсим в YOLOResult объекты
      final results = detectionsList
          .whereType<Map>()
          .map((d) => YOLOResult.fromMap(d))
          .toList();

      if (results.isEmpty) {
        onLog?.call('YOLO: 0 objects found (conf > 25%)');
      } else {
        final summary = results.map((r) {
          final resolved = _resolveClassName(r);
          return '$resolved (${(r.confidence * 100).toStringAsFixed(0)}%)';
        }).join(', ');
        onLog?.call('YOLO found: $summary');
      }

      // Сортируем по confidence — сначала самые уверенные
      results.sort((a, b) => b.confidence.compareTo(a.confidence));

      for (final result in results) {
        final String className = _resolveClassName(result);
        final double conf = result.confidence;

        debugPrint(
            '[MLService] Detected: "$className" conf=${(conf * 100).toStringAsFixed(1)}%');

        // Фильтр 1: только нужные классы
        if (!_targetClasses.contains(className)) {
          onLog?.call('Rejected "$className": not target animal');
          continue;
        }

        // Фильтр 2: порог уверенности 70%
        if (conf < _confThreshold) {
          debugPrint(
              '[MLService] "$className" rejected: conf ${(conf * 100).toStringAsFixed(1)}% < 45%');
          onLog?.call('Rejected "$className": conf ${(conf * 100).toStringAsFixed(0)}% < 45%');
          continue;
        }

        // normalizedBox — координаты в [0..1] относительно кадра
        final Rect normBox = result.normalizedBox;
        final double bboxArea = normBox.width * normBox.height;

        // Фильтр 3: минимальный размер 15% площади кадра
        if (bboxArea < _sizeThreshold) {
          debugPrint(
              '[MLService] "$className" rejected: area ${(bboxArea * 100).toStringAsFixed(1)}% < 15%');
          onLog?.call('Rejected "$className": area ${(bboxArea * 100).toStringAsFixed(0)}% < 15%');
          continue;
        }

        debugPrint(
            '[MLService] ✅ PASSED: "$className" conf=${(conf * 100).toStringAsFixed(1)}% area=${(bboxArea * 100).toStringAsFixed(1)}%');
        onLog?.call('✅ PASSED: "$className" (${(conf * 100).toStringAsFixed(0)}%)');

        return DetectedObjectData(
          label: className,
          confidence: conf,
          boundingBox: normBox,
        );
      }
    } catch (e) {
      debugPrint('[MLService] Error during detection: $e');
      onLog?.call('ERROR during detection: $e');
      rethrow;
    }

    return null;
  }

  Future<void> dispose() async {
    _yolo = null;
    _isInitialized = false;
  }
}
