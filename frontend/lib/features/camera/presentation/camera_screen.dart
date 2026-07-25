import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/features/camera/data/ml_service.dart';
import 'package:game_catch/features/camera/presentation/widgets/detector_painter.dart';
import 'package:game_catch/features/camera/presentation/lure_minigame_screen.dart';
import 'package:game_catch/core/localization.dart';

class CameraScreen extends StatefulWidget {
  final bool isActive;
  const CameraScreen({super.key, this.isActive = true});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  final MLService _mlService = MLService();

  bool _isProcessing = false;
  DetectedObjectData? _detectedObject;
  Size? _imageSize;

  int _meatLures = 0;
  int _grainLures = 0;
  bool _isCheckingLures = true;

  // Публичный URL последнего загруженного фото в Supabase Storage
  String? _capturedPhotoUrl;

  // Строка для отладочных логов на экране
  String _debugLog = 'Status: Initializing...';

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _loadLuresCount();
  }

  @override
  void didUpdateWidget(covariant CameraScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadLuresCount();
    }
  }

  Future<void> _loadLuresCount() async {
    setState(() => _isCheckingLures = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final profile = await Supabase.instance.client
            .from('profiles')
            .select('meat_lures, grain_lures')
            .eq('id', user.id)
            .single();
        if (mounted) {
          setState(() {
            _meatLures = profile['meat_lures'] ?? 0;
            _grainLures = profile['grain_lures'] ?? 0;
            _isCheckingLures = false;
          });
        }
      } else {
        if (mounted) setState(() => _isCheckingLures = false);
      }
    } catch (e) {
      debugPrint('[CameraScreen] Failed to load lures: $e');
      if (mounted) setState(() => _isCheckingLures = false);
    }
  }

  Future<void> _initializeCamera() async {
    _updateDebugLog('Requesting camera permission...');

    // Запрашиваем разрешение на камеру (нужно для Android 6+)
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      _updateDebugLog('ERROR: Camera permission denied!');
      return;
    }

    _updateDebugLog('Initializing cameras...');
    _cameras = await availableCameras();
    if (_cameras == null || _cameras!.isEmpty) {
      _updateDebugLog('ERROR: No cameras available.');
      return;
    }

    final backCamera = _cameras!.firstWhere(
      (cam) => cam.lensDirection == CameraLensDirection.back,
      orElse: () => _cameras!.first,
    );

    _cameraController = CameraController(
      backCamera,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    try {
      await _cameraController!.initialize();
      _updateDebugLog('Camera initialized. Loading ML model...');
      await _mlService.initialize();
      _updateDebugLog(AppLanguage.translate('ready_point_camera'));
      if (mounted) setState(() {});
    } catch (e) {
      _updateDebugLog('Initialization error: $e');
    }
  }

  void _updateDebugLog(String message) {
    debugPrint('[CameraDebug] $message');
    if (mounted) {
      setState(() => _debugLog = message);
    }
  }

  // Загрузка фото в Supabase Storage → возвращает публичный URL
  Future<String?> _uploadPhotoToSupabase(String localPath) async {
    try {
      final file = File(localPath);
      final bytes = await file.readAsBytes();
      final fileName = 'catch_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storagePath = 'photos/$fileName';

      _updateDebugLog('Uploading photo to Supabase Storage...');

      await Supabase.instance.client.storage
          .from('animal-photos')
          .uploadBinary(storagePath, bytes, fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ));

      final publicUrl = Supabase.instance.client.storage
          .from('animal-photos')
          .getPublicUrl(storagePath);

      _updateDebugLog('Photo uploaded: $fileName');
      return publicUrl;
    } catch (e) {
      debugPrint('[CameraScreen] Supabase upload error: $e');
      // Не прерываем поток — возвращаем null, minigame использует fallback
      return null;
    }
  }

  // Сканирование текущего кадра
  Future<void> _scanCurrentFrame() async {
    if (_meatLures + _grainLures == 0) {
      _updateDebugLog('Scan ignored: 0 lures available!');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLanguage.currentLanguage.value == 'ru'
                ? 'Нет приманок! Мясные восстановятся со временем. Зерновые для птиц можно купить в магазине.'
                : 'No lures available! Meat recharges over time. Grain for birds must be purchased in shop.',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_cameraController == null ||
        !_cameraController!.value.isInitialized ||
        _isProcessing ||
        _cameraController!.value.isTakingPicture) {
      _updateDebugLog('Scan ignored: controller busy.');
      return;
    }

    _updateDebugLog('Scanning initiated...');
    setState(() {
      _isProcessing = true;
      _detectedObject = null;
      _capturedPhotoUrl = null;
    });

    String? tempFilePath;

    try {
      _updateDebugLog('Step 1: Taking picture...');
      final XFile file = await _cameraController!.takePicture();
      tempFilePath = file.path;
      _updateDebugLog('Step 2: Running YOLO11n detection...');

      final DetectedObjectData? detected =
          await _mlService.processImageFile(file.path, onLog: _updateDebugLog);

      final Size previewSize = _cameraController!.value.previewSize!;

      if (detected != null) {
        // Успешная детекция — загружаем фото в Supabase Storage
        _updateDebugLog(
            'Detected ${detected.label} (${(detected.confidence * 100).toStringAsFixed(1)}%). Uploading...');

        final photoUrl = await _uploadPhotoToSupabase(file.path);

        if (mounted) {
          setState(() {
            _detectedObject = detected;
            _imageSize = Size(previewSize.height, previewSize.width);
            _capturedPhotoUrl = photoUrl;
          });
          _updateDebugLog(
              '✅ ${detected.label.toUpperCase()} caught! Conf: ${(detected.confidence * 100).toStringAsFixed(1)}%');
        }
      } else {
        if (mounted) {
          setState(() {
            _detectedObject = null;
            _imageSize = null;
          });
          // Сохраняем детальный лог из MLService, чтобы видеть причину неудачи в статус-баре.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLanguage.translate('no_beasts_detected'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              duration: const Duration(seconds: 3),
              backgroundColor: AppColors.accent,
            ),
          );
        }
      }
    } catch (e) {
      _updateDebugLog('ERROR: $e');
    } finally {
      // Удаляем временный файл
      if (tempFilePath != null) {
        final ioFile = File(tempFilePath);
        if (await ioFile.exists()) {
          await ioFile.delete();
        }
      }
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _mlService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.accent),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(_cameraController!),

          // Bounding box overlay
          if (_detectedObject != null && _imageSize != null)
            CustomPaint(
              painter: DetectorPainter(
                boundingBox: _detectedObject!.boundingBox,
                imageSize: _imageSize!,
                label: _detectedObject!.label,
              ),
            ),

          // Верхний градиент
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.background.withOpacity(0.8),
                    Colors.transparent,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),


          // Панель онлайн логов
          Positioned(
            top: 110,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.accent.withOpacity(0.5), width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.analytics_outlined,
                      color: Colors.greenAccent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _debugLog,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: Colors.greenAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Кнопка сканирования (RADAR — по центру справа)
          Positioned(
            right: 20,
            top: MediaQuery.of(context).size.height / 2 - 40,
            child: FloatingActionButton.large(
              heroTag: 'camera_radar',
              onPressed: (_isProcessing || (!_isCheckingLures && (_meatLures + _grainLures == 0))) ? null : _scanCurrentFrame,
              backgroundColor: (_meatLures + _grainLures == 0 && !_isCheckingLures) 
                  ? Colors.grey.withOpacity(0.3) 
                  : AppColors.surface.withOpacity(0.9),
              foregroundColor: (_meatLures + _grainLures == 0 && !_isCheckingLures) 
                  ? Colors.grey 
                  : AppColors.accent,
              shape: CircleBorder(
                side: BorderSide(
                  color: (_meatLures + _grainLures == 0 && !_isCheckingLures) 
                      ? Colors.grey 
                      : AppColors.accent, 
                  width: 1.5
                ),
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                          color: AppColors.accent, strokeWidth: 3),
                    )
                  : const Icon(Icons.radar, size: 40),
            ),
          ),

          // Warning overlay banner when no lures are available
          if (!_isCheckingLures && (_meatLures + _grainLures == 0))
            Positioned(
              bottom: 40,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.redAccent, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.redAccent.withOpacity(0.3),
                      blurRadius: 15,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLanguage.currentLanguage.value == 'ru'
                                ? 'НЕТ ПРИМАНОК!'
                                : 'NO LURES AVAILABLE!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppLanguage.currentLanguage.value == 'ru'
                                ? 'Мясные приманки восстановятся автоматически. Зерновые для птиц можно приобрести только в магазине.'
                                : 'Meat lures recharge automatically. Grain lures for birds must be purchased in shop.',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Карточка поимки внизу экрана
          if (_detectedObject != null)
            Positioned(
              bottom: 40,
              left: 24,
              right: 24,
              child: _buildCatchPromptCard(_detectedObject!),
            ),
        ],
      ),
    );
  }

  Widget _buildCatchPromptCard(DetectedObjectData detected) {
    final isBird = detected.label == 'bird';
    final lureIcon = isBird ? Icons.grain : Icons.cookie;
    final lureName = isBird ? 'Grain Mix' : 'Meat Treat';
    final confText =
        '${(detected.confidence * 100).toStringAsFixed(0)}% confidence';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.accent.withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.pets, color: AppColors.accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      confText.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detected.label.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () async {
              final isBird = detected.label == 'bird';
              final requiredLureCount = isBird ? _grainLures : _meatLures;
              final lureTitle = isBird 
                  ? (AppLanguage.currentLanguage.value == 'ru' ? 'Зерновая смесь' : 'Grain Mix')
                  : (AppLanguage.currentLanguage.value == 'ru' ? 'Мясное лакомство' : 'Meat Treat');

              if (requiredLureCount <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: Colors.redAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    behavior: SnackBarBehavior.floating,
                    margin: const EdgeInsets.all(16),
                    content: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: Colors.white),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppLanguage.currentLanguage.value == 'ru'
                                ? 'У вас нет приманки "$lureTitle"! Пополните запасы.'
                                : 'You do not have "$lureTitle"! Restock required.',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
                return;
              }

              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => LureMinigameScreen(
                    animalLabel: detected.label,
                    photoUrl: _capturedPhotoUrl, // передаём реальный URL
                  ),
                ),
              );
              
              _loadLuresCount();
              // Сбрасываем состояние сканирования после возврата из мини-игры
              if (mounted) {
                setState(() {
                  _detectedObject = null;
                  _isProcessing = false;
                  _capturedPhotoUrl = null;
                });
                _updateDebugLog('Ready. Point camera at cat or dog.');
              }
            },
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(lureIcon, color: AppColors.background),
                const SizedBox(width: 10),
                Text('THROW ${lureName.toUpperCase()}'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
