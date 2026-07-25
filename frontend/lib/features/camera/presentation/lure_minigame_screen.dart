import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/api_client.dart';
import 'package:game_catch/features/album/presentation/widgets/flip_card_widget.dart';
import 'package:game_catch/core/localization.dart';

class LureMinigameScreen extends StatefulWidget {
  final String animalLabel;
  final String? photoUrl; // Реальный URL из Supabase Storage (или null для тест-режима)

  const LureMinigameScreen({
    super.key,
    required this.animalLabel,
    this.photoUrl,
  });

  @override
  State<LureMinigameScreen> createState() => _LureMinigameScreenState();
}

class _LureMinigameScreenState extends State<LureMinigameScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  
  bool _hasThrown = false;
  bool _isSending = false;
  String _resultText = "";
  Color _resultColor = Colors.white;
  double _bonusChance = 0.0;
  bool _isMiss = false;

  final ApiClient _apiClient = ApiClient();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _controller.reverse();
        } else if (status == AnimationStatus.dismissed) {
          _controller.forward();
        }
      });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleThrow() {
    if (_hasThrown) return;
    
    setState(() {
      _hasThrown = true;
      _controller.stop();
    });

    final val = _animation.value;
    
    if (val >= 0.45 && val <= 0.55) {
      _resultText = AppLanguage.translate('perfect_bonus');
      _resultColor = AppColors.accent;
      _bonusChance = 0.05;
      _isMiss = false;
    } else if ((val >= 0.35 && val < 0.45) || (val > 0.55 && val <= 0.65)) {
      _resultText = AppLanguage.translate('great_bonus');
      _resultColor = const Color(0xFFFFD700);
      _bonusChance = 0.01;
      _isMiss = false;
    } else if ((val >= 0.15 && val < 0.35) || (val > 0.65 && val <= 0.85)) {
      _resultText = AppLanguage.translate('good_bonus');
      _resultColor = Colors.orangeAccent;
      _bonusChance = 0.0;
      _isMiss = false;
    } else {
      _resultText = AppLanguage.translate('miss_bonus');
      _resultColor = AppColors.rarityAristocrat;
      _bonusChance = 0.0;
      _isMiss = true;
    }

    setState(() {});

    // Если не промах, автоматически запускаем процесс поимки (сканирования/генерации) без лишнего клика!
    if (!_isMiss) {
      _initializeScanning();
    } else {
      _decrementLureOnMiss();
    }
  }


  // Отправка запроса на бэкенд и генерация карты
  Future<void> _initializeScanning() async {
    setState(() {
      _isSending = true;
    });

    try {
      final session = Supabase.instance.client.auth.currentSession;
      final token = session?.accessToken ?? "test_token_debug";

      // Получаем реальные координаты GPS с помощью geolocator
      double lat = 55.7558;
      double lon = 37.6173;
      try {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (serviceEnabled) {
          LocationPermission permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) {
            permission = await Geolocator.requestPermission();
          }
          if (permission == LocationPermission.whileInUse ||
              permission == LocationPermission.always) {
            final position = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.high,
              timeLimit: const Duration(seconds: 4),
            );
            lat = position.latitude;
            lon = position.longitude;
            debugPrint('[GPS Location] Found position: $lat, $lon');
          }
        }
      } catch (e) {
        debugPrint('[GPS Location] Failed to get position: $e');
      }


      // Используем реальный photoUrl или fallback для тест-режима
      final String resolvedPhotoUrl = widget.photoUrl ??
          'https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?auto=format&fit=crop&q=80&w=400';

      // Отправляем запрос на локальный FastAPI
      final cardData = await _apiClient.sendCatchRequest(
        animalType: widget.animalLabel,
        photoUrl: resolvedPhotoUrl,
        bonusChance: _bonusChance,
        jwtToken: token,
        latitude: lat,
        longitude: lon,
      );

      if (cardData != null && mounted) {
        // Успешно поймали зверя! Показываем 3D переворот сгенерированной карты
        await _showNewCardDialog(cardData);
        if (mounted) {
          Navigator.pop(context); // Возврат на камеру после поимки
        }
      } else {
        throw Exception('Backend returned empty card data');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Catch failed: ${e.toString()}'),
            backgroundColor: AppColors.rarityAristocrat,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // Красивое модальное окно переворота новой карты
  Future<void> _showNewCardDialog(Map<String, dynamic> cardData) async {
    // Маппинг цвета редкости
    final String rarity = (cardData['rarity'] ?? 'common').toString().toLowerCase();
    Color rarityColor = AppColors.rarityFoundling;
    String rarityLabel = 'FOUNDLING';
    
    if (rarity.contains('stray')) {
      rarityColor = AppColors.rarityStray;
      rarityLabel = 'STRAY';
    } else if (rarity.contains('explorer')) {
      rarityColor = AppColors.rarityExplorer;
      rarityLabel = 'EXPLORER';
    } else if (rarity.contains('aristocrat')) {
      rarityColor = AppColors.rarityAristocrat;
      rarityLabel = 'ARISTOCRAT';
    } else if (rarity.contains('phantom')) {
      rarityColor = AppColors.rarityPhantom;
      rarityLabel = 'PHANTOM';
    }

    final stats = cardData['stats'] as Map<String, dynamic>? ?? {};

    // Извлекаем перевод в зависимости от активного языка
    final String activeLang = AppLanguage.currentLanguage.value;
    final translations = cardData['translations'] as Map<String, dynamic>? ?? {};
    final activeTranslation = (translations[activeLang] ?? translations['en'] ?? {}) as Map<String, dynamic>;

    final String name = activeTranslation['name']?.toString() ?? cardData['name']?.toString() ?? 'Unknown';
    final String description = activeTranslation['description']?.toString() ?? cardData['description']?.toString() ?? 'A mysterious beast found in the wild.';
    final List<String> traits = List<String>.from(activeTranslation['traits'] as List? ?? cardData['traits'] as List? ?? ['Mysterious']);

    final String cardId = cardData['id']?.toString() ?? '';
    final int hash = cardId.hashCode;
    final int charm = (hash % 40) + 60;
    final int speed = ((hash >> 2) % 50) + 50;
    final int might = ((hash >> 4) % 45) + 55;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppLanguage.translate('new_beast_unlocked'),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: AppColors.accent,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 420,
                width: 280,
                child: FlipCardWidget(
                  id: cardId,
                  animalType: widget.animalLabel,
                  name: name,
                  description: description,
                  traits: traits,
                  cutoutUrl: cardData['cutout_photo_url']?.toString() ?? '',
                  rarityColor: rarityColor,
                  rarityLabel: rarityLabel,
                  charm: charm,
                  speed: speed,
                  might: might,
                  isBird: widget.animalLabel.toLowerCase() == 'bird',
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(AppLanguage.translate('add_to_collection')),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBird = widget.animalLabel == 'bird';
    final lureName = isBird ? 'Grain Mix' : 'Meat Treat';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          AppLanguage.translate('lure_throw'),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    Text(
                      _hasThrown 
                          ? AppLanguage.translate('result') 
                          : AppLanguage.translate('aim_and_throw'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _hasThrown ? _resultText : AppLanguage.translate('lure_instruction'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _hasThrown ? _resultColor : AppColors.textPrimary,
                        fontSize: _hasThrown ? 20 : 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 24),
    
                Column(
                  children: [
                    AnimatedBuilder(
                      animation: _animation,
                      builder: (context, child) {
                        return Align(
                          alignment: Alignment(_animation.value * 2 - 1, 0.0),
                          child: const Icon(
                            Icons.arrow_drop_down,
                            color: AppColors.textPrimary,
                            size: 36,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 32,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.textPrimary.withOpacity(0.2), width: 1.5),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Row(
                          children: [
                            Expanded(flex: 15, child: Container(color: AppColors.rarityAristocrat.withOpacity(0.8))),
                            Expanded(flex: 20, child: Container(color: Colors.orangeAccent.withOpacity(0.8))),
                            Expanded(flex: 10, child: Container(color: const Color(0xFFFFD700).withOpacity(0.8))),
                            Expanded(flex: 10, child: Container(color: AppColors.accent)),
                            Expanded(flex: 10, child: Container(color: const Color(0xFFFFD700).withOpacity(0.8))),
                            Expanded(flex: 20, child: Container(color: Colors.orangeAccent.withOpacity(0.8))),
                            Expanded(flex: 15, child: Container(color: AppColors.rarityAristocrat.withOpacity(0.8))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    
                const SizedBox(height: 24),
                
                Center(
                  child: PremiumPhotoScanner(
                    photoUrl: widget.photoUrl ?? 'https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?auto=format&fit=crop&q=80&w=400',
                    isScanning: _isSending,
                  ),
                ),
                
                const SizedBox(height: 24),
    
                ElevatedButton(
                  onPressed: _isSending
                    ? null
                    : (_hasThrown 
                        ? (_isMiss ? () => Navigator.pop(context) : _initializeScanning)
                        : _handleThrow),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(60),
                    backgroundColor: _hasThrown 
                        ? (_isMiss ? AppColors.rarityAristocrat : AppColors.accent)
                        : AppColors.accent,
                  ),
                  child: _isSending
                    ? const CircularProgressIndicator(color: AppColors.background)
                    : Text(
                        _hasThrown 
                            ? (_isMiss 
                                ? AppLanguage.translate('return_to_camera') 
                                : AppLanguage.translate('retry_catch'))
                            : "${AppLanguage.translate('release').toUpperCase()} ${lureName.toUpperCase()}",
                        style: TextStyle(
                          color: _hasThrown && _isMiss ? Colors.white : AppColors.background,
                        ),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _decrementLureOnMiss() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final isBird = widget.animalLabel.toLowerCase() == 'bird';
        final lureField = isBird ? 'grain_lures' : 'meat_lures';
        final profileResponse = await Supabase.instance.client
            .from('profiles')
            .select(lureField)
            .eq('id', user.id)
            .single();
        final int currentLures = profileResponse[lureField] ?? 0;
        if (currentLures > 0) {
          await Supabase.instance.client
              .from('profiles')
              .update({lureField: currentLures - 1})
              .eq('id', user.id);
        }
      }
    } catch (e) {
      debugPrint('[Minigame] Failed to decrement lure on miss: $e');
    }
  }
}

class PremiumPhotoScanner extends StatefulWidget {
  final String photoUrl;
  final bool isScanning;

  const PremiumPhotoScanner({
    super.key,
    required this.photoUrl,
    required this.isScanning,
  });

  @override
  State<PremiumPhotoScanner> createState() => _PremiumPhotoScannerState();
}

class _PremiumPhotoScannerState extends State<PremiumPhotoScanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _scanController;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    if (widget.isScanning) {
      _scanController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PremiumPhotoScanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isScanning && !oldWidget.isScanning) {
      _scanController.repeat();
    } else if (!widget.isScanning && oldWidget.isScanning) {
      _scanController.stop();
    }
  }

  @override
  void dispose() {
    _scanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: widget.isScanning ? AppColors.accent : AppColors.textSecondary.withOpacity(0.3),
          width: 2,
        ),
        boxShadow: widget.isScanning
            ? [
                BoxShadow(
                  color: AppColors.accent.withOpacity(0.3),
                  blurRadius: 15,
                  spreadRadius: 2,
                )
              ]
            : [],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Изображение
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              widget.photoUrl,
              fit: BoxFit.cover,
              width: 180,
              height: 180,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const Center(child: CircularProgressIndicator(color: AppColors.accent));
              },
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: AppColors.surface,
                  child: const Icon(Icons.pets, size: 48, color: AppColors.textSecondary),
                );
              },
            ),
          ),

          // 2. Киберпанк эффекты
          if (widget.isScanning) ...[
            // Мерцающая сетка и лазерная линия
            AnimatedBuilder(
              animation: _scanController,
              builder: (context, child) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    size: const Size(180, 180),
                    painter: _ScanOverlayPainter(_scanController.value),
                  ),
                );
              },
            ),
            
            // Глитч-текст поверх
            Positioned(
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.accent, width: 1),
                ),
                child: const Text(
                  'ANALYZING SPECIMEN...',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: AppColors.accent,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScanOverlayPainter extends CustomPainter {
  final double progress;
  _ScanOverlayPainter(this.progress);
  
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          AppColors.accent.withOpacity(0.01),
          AppColors.accent.withOpacity(0.3),
          AppColors.accent,
          AppColors.accent.withOpacity(0.3),
          AppColors.accent.withOpacity(0.01),
          Colors.transparent,
        ],
        stops: const [0.0, 0.4, 0.48, 0.5, 0.52, 0.6, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      
    // Рисуем светящуюся линию, которая движется сверху вниз
    final double y = size.height * progress;
    canvas.save();
    canvas.translate(0, y - size.height / 2);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
    canvas.restore();
    
    // Рисуем сетку (Grid) для эффекта киберпанк сканирования
    final gridPaint = Paint()
      ..color = AppColors.accent.withOpacity(0.08)
      ..strokeWidth = 0.8;
    
    const double gridSize = 12.0;
    for (double x = 0; x < size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }
  
  @override
  bool shouldRepaint(covariant _ScanOverlayPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
