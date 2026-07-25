import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:maplibre/maplibre.dart' hide Position;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/api_client.dart';
import 'package:path_provider/path_provider.dart';
import 'package:game_catch/core/utils/hex_utils.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';
import 'package:game_catch/core/services/map_style_cache_service.dart';
import 'package:game_catch/core/utils/path_utils.dart';
import 'package:share_plus/share_plus.dart';

class WalkScreen extends StatefulWidget {
  final bool isActive;
  const WalkScreen({super.key, this.isActive = false});

  @override
  State<WalkScreen> createState() => _WalkScreenState();
}

class _WalkScreenState extends State<WalkScreen> {
  // Screen States
  bool _isLoading = true;
  bool _isMapUrlLoading = true;
  String? _signedMapUrl;
  
  // Stats
  List<dynamic> _walks = [];
  int _totalWalksCount = 0;
  double _totalDistanceKm = 0.0;
  int _totalDurationSeconds = 0;
  int _totalCoinsEarned = 0;
  int _totalXpEarned = 0;

  // Active Walk parameters
  bool _isWalking = false;
  bool _isPaused = false;
  int _pausedSeconds = 0;
  DateTime? _pauseStartTime;
  String _categoryFilter = 'all'; // 'all', 'cat', 'dog', 'bird'
  bool _hideResting = false;
  Map<String, dynamic>? _selectedCompanion;
  List<dynamic> _companions = [];
  
  // Live walk tracking state
  Geographic? _currentLocation;
  List<Geographic> _walkPath = [];
  double _activeWalkDistanceMeters = 0.0;
  int _activeWalkDurationSeconds = 0;
  DateTime? _walkStartTime;
  Timer? _activeWalkTimer;
  StreamSubscription<Position>? _positionStreamSub;
  StreamSubscription<Position>? _preWalkPositionSub;
  MapController? _liveMapController;

  // Precondition indicators
  bool _gpsLocked = false;
  bool _gpsPermissionGranted = false;

  // Key for share card screenshotting
  final GlobalKey _shareCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _checkGpsPermissions();
    _loadHistoryAndCompanions();
    _loadMapStyle();
  }

  @override
  void dispose() {
    _activeWalkTimer?.cancel();
    _positionStreamSub?.cancel();
    _preWalkPositionSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WalkScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadHistoryAndCompanions();
    }
  }

  Future<void> _checkGpsPermissions() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
      setState(() {
        _gpsPermissionGranted = true;
      });
      _startGpsChecking();
    } else {
      final request = await Geolocator.requestPermission();
      if (request == LocationPermission.always || request == LocationPermission.whileInUse) {
        setState(() {
          _gpsPermissionGranted = true;
        });
        _startGpsChecking();
      }
    }
  }

  void _startGpsChecking() async {
    try {
      final lastPos = await Geolocator.getLastKnownPosition();
      if (lastPos != null && mounted) {
        setState(() {
          _currentLocation = Geographic(lon: lastPos.longitude, lat: lastPos.latitude);
          _gpsLocked = true;
        });
      }
    } catch (e) {
      debugPrint('[WalkScreen] GPS last known error: $e');
    }

    _preWalkPositionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 3,
      ),
    ).listen((Position position) {
      if (mounted && !_isWalking) {
        setState(() {
          _currentLocation = Geographic(lon: position.longitude, lat: position.latitude);
          _gpsLocked = true;
        });
      }
    });
  }

  Future<void> _loadMapStyle() async {
    try {
      final style = await MapStyleCacheService.getLocalAdaptedStyle();
      if (mounted) {
        setState(() {
          _signedMapUrl = style;
          _isMapUrlLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[WalkScreen] Failed to load cached map style: $e');
      if (mounted) {
        setState(() => _isMapUrlLoading = false);
      }
    }
  }

  Future<void> _loadHistoryAndCompanions() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;

    if (mounted) setState(() => _isLoading = true);

    try {
      // 1. Fetch Companions safely
      final language = AppLanguage.currentLanguage.value;
      List<dynamic> companionsRaw = [];
      try {
        final resp = await SupabaseConfig.client
            .from('caught_animals')
            .select('''
              id, animal_type, rarity, cutout_photo_url, injured_until,
              might, speed, charm, level, experience,
              caught_animal_translations (name, language_code)
            ''')
            .eq('user_id', user.id);
        companionsRaw = resp as List<dynamic>;
      } catch (e) {
        debugPrint('[WalkScreen] Error fetching companions with translations: $e');
        // Fallback without translations join
        final resp = await SupabaseConfig.client
            .from('caught_animals')
            .select('id, animal_type, rarity, cutout_photo_url, injured_until, might, speed, charm, level, experience')
            .eq('user_id', user.id);
        companionsRaw = resp as List<dynamic>;
      }

      // 2. Fetch Past Walks safely
      List<dynamic> walksList = [];
      try {
        final walksResponse = await SupabaseConfig.client
            .from('walks')
            .select('*, pet:caught_animals(id, animal_type, rarity, cutout_photo_url, caught_animal_translations(name, language_code))')
            .eq('user_id', user.id)
            .order('start_time', ascending: false);
        walksList = walksResponse as List<dynamic>;
      } catch (e) {
        debugPrint('[WalkScreen] Error fetching walks with pet join: $e');
        try {
          final walksResponse = await SupabaseConfig.client
              .from('walks')
              .select('*')
              .eq('user_id', user.id)
              .order('start_time', ascending: false);
          walksList = walksResponse as List<dynamic>;
        } catch (err) {
          debugPrint('[WalkScreen] Error fetching raw walks: $err');
        }
      }

      // Map last walk time for each companion from walksList
      final Map<String, DateTime> petLastWalkMap = {};
      for (final w in walksList) {
        final pId = w['pet_id']?.toString();
        final sTime = w['start_time'] != null ? DateTime.tryParse(w['start_time']) : null;
        if (pId != null && sTime != null && !petLastWalkMap.containsKey(pId)) {
          petLastWalkMap[pId] = sTime;
        }
      }

      final loadedCompanions = companionsRaw.map((item) {
        final translations = item['caught_animal_translations'] as List<dynamic>?;
        dynamic targetTranslation;
        if (translations != null && translations.isNotEmpty) {
          targetTranslation = translations.firstWhere(
            (t) => t['language_code'] == language,
            orElse: () => translations.first,
          );
        }

        final name = targetTranslation != null 
            ? targetTranslation['name'] 
            : (item['animal_type'] == 'cat' ? 'Кошка' : (item['animal_type'] == 'bird' ? 'Птица' : 'Собака'));
        
        final DateTime? injuredUntil = item['injured_until'] != null ? DateTime.tryParse(item['injured_until']) : null;
        final DateTime? lastWalkTime = petLastWalkMap[item['id']?.toString()];
        
        return {
          'id': item['id'],
          'animal_type': item['animal_type'],
          'rarity': item['rarity'],
          'cutout_url': item['cutout_photo_url'],
          'name': name,
          'level': item['level'] ?? 1,
          'might': item['might'] ?? 10,
          'speed': item['speed'] ?? 10,
          'charm': item['charm'] ?? 10,
          'injured_until': injuredUntil,
          'last_walk_time': lastWalkTime,
          'is_injured': injuredUntil != null && injuredUntil.isAfter(DateTime.now()),
          'is_resting': lastWalkTime != null && DateTime.now().difference(lastWalkTime).inHours < 24,
        };
      }).toList();

      // 3. Compute overall totals
      double totalDist = 0.0;
      int totalDur = 0;
      int totalCoins = 0;
      int totalXp = 0;

      for (final walk in walksList) {
        totalDist += (walk['distance_meters'] ?? 0.0) / 1000.0;
        totalDur += (walk['duration_seconds'] ?? 0) as int;
        totalCoins += (walk['coins_gained'] ?? 0) as int;
        totalXp += (walk['xp_gained'] ?? 0) as int;
      }

      if (mounted) {
        setState(() {
          _walks = walksList;
          _companions = loadedCompanions;
          _totalWalksCount = walksList.length;
          _totalDistanceKm = totalDist;
          _totalDurationSeconds = totalDur;
          _totalCoinsEarned = totalCoins;
          _totalXpEarned = totalXp;
          
          if (_companions.isNotEmpty && _selectedCompanion == null) {
            _selectedCompanion = _companions.first;
          }
          
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[WalkScreen] Error loading walks: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Preconditions checking helpers
  String? _validateCompanionWalk(Map<String, dynamic> companion) {
    if (companion['is_injured']) {
      return AppLanguage.translate('pet_injured_error');
    }
    return null;
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) {
        _pauseStartTime = DateTime.now();
      } else if (_pauseStartTime != null) {
        _pausedSeconds += DateTime.now().difference(_pauseStartTime!).inSeconds;
        _pauseStartTime = null;
      }
    });
  }

  void _confirmStartWalk() {
    if (_selectedCompanion == null) return;

    final String petName = _selectedCompanion!['name'] ?? 'Companion';
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('НАЧАТЬ ПРОГУЛКУ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Text('Вы действительно хотите начать прогулку с питомцем "$petName"?', style: const TextStyle(color: AppColors.textSecondary)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ОТМЕНА', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(context);
                _startWalk();
              },
              child: const Text('ПОГНАЛИ!', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _confirmCompleteWalk() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('ЗАВЕРШИТЬ ПРОГУЛКУ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Уверены, что хотите завершить текущую прогулку?', style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              Text(
                'Пройдено: ${(_activeWalkDistanceMeters / 1000.0).toStringAsFixed(2)} км  •  Время: ${_formatDuration(_activeWalkDurationSeconds)}',
                style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ПРОДОЛЖИТЬ', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(context);
                _completeWalk();
              },
              child: const Text('ЗАВЕРШИТЬ', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _startWalk() async {
    if (_selectedCompanion == null) return;
    
    final companionError = _validateCompanionWalk(_selectedCompanion!);
    if (companionError != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(companionError)));
      return;
    }

    if (!_gpsLocked || _currentLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLanguage.translate('no_gps_error')))
      );
      return;
    }

    // Verify 1 walk per pet per day (in local UI state first)
    final petId = _selectedCompanion!['id'];
    try {
      final lastWalkResponse = await SupabaseConfig.client
          .from('walks')
          .select('start_time')
          .eq('pet_id', petId)
          .gt('start_time', DateTime.now().subtract(const Duration(hours: 24)).toUtc().toIso8601String())
          .limit(1);
          
      if ((lastWalkResponse as List).isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLanguage.translate('already_walked_today')))
        );
        return;
      }
    } catch (e) {
      debugPrint('[WalkScreen] Failed checking last walk: $e');
    }

    _preWalkPositionSub?.cancel();
    _preWalkPositionSub = null;

    setState(() {
      _isWalking = true;
      _walkPath = [_currentLocation!];
      _activeWalkDistanceMeters = 0.0;
      _activeWalkDurationSeconds = 0;
      _walkStartTime = DateTime.now();
    });

    // Start live tracking timer based on actual DateTime delta (resilient to lock screen sleep)
    _activeWalkTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && _walkStartTime != null) {
        setState(() {
          _activeWalkDurationSeconds = DateTime.now().difference(_walkStartTime!).inSeconds;
        });
      }
    });

    // Configure background-resilient location stream
    late final LocationSettings locationSettings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 3,
        forceLocationManager: false,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: "GameCatch — Прогулка",
          notificationText: "Идёт запись вашего маршрута...",
          notificationIcon: AndroidResource(name: 'launch_background'),
          enableWakeLock: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS) {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.fitness,
        distanceFilter: 3,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 3,
      );
    }
    
    _positionStreamSub = Geolocator.getPositionStream(locationSettings: locationSettings).listen((Position position) {
      if (mounted && _isWalking) {
        // Filter out inaccurate GPS readings (>25 meters error margin)
        if (position.accuracy > 25.0) {
          debugPrint('[Walk] Low accuracy point (${position.accuracy}m), ignoring');
          return;
        }

        final rawPt = Geographic(lon: position.longitude, lat: position.latitude);
        final lastPt = _walkPath.last;
        final newPt = PathUtils.smoothNewPoint(lastPt, rawPt);
        final dist = Geolocator.distanceBetween(
          lastPt.lat, lastPt.lon,
          newPt.lat, newPt.lon
        );

        // Filter out unrealistic GPS teleport glitches (>80 meters in single update)
        if (dist > 80.0) {
          debugPrint('[Walk] Teleport glitch detected ($dist m), ignoring');
          return;
        }

        // Ignore micro-jitter while stationary (<1.5m)
        if (dist < 1.5) {
          return;
        }

        setState(() {
          _walkPath.add(newPt);
          _activeWalkDistanceMeters += dist;
          _currentLocation = newPt;
        });

        _liveMapController?.moveCamera(center: newPt);
      }
    });
  }

  void _completeWalk() async {
    if (_selectedCompanion == null) return;
    
    // Stop timers and streams
    _activeWalkTimer?.cancel();
    _positionStreamSub?.cancel();

    setState(() => _isLoading = true);

    if (_walkPath.length == 1) {
      _walkPath.add(Geographic(
        lat: _walkPath.first.lat + 0.00001,
        lon: _walkPath.first.lon + 0.00001,
      ));
    }

    final petId = _selectedCompanion!['id'];
    final smoothedPath = PathUtils.smoothPath(_walkPath);
    final gpsPathJson = smoothedPath.map((p) => [p.lat, p.lon]).toList();

    try {
      final response = await SupabaseConfig.client.rpc('complete_walk', params: {
        'p_pet_id': petId,
        'p_distance_meters': _activeWalkDistanceMeters,
        'p_duration_seconds': _activeWalkDurationSeconds,
        'p_gps_path': gpsPathJson,
      });

      setState(() => _isLoading = false);

      if (response != null && response['success'] == true) {
        final coins = response['coins_gained'] ?? 0;
        final xp = response['xp_gained'] ?? 10;
        final buffType = response['buff_type'];
        final buffVal = response['buff_value'] ?? 0;
        final buffDur = response['buff_duration_minutes'] ?? 0;

        _showRewardDialog(coins, xp, buffType, buffVal, buffDur);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save walk.'))
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error completing walk: $e'))
      );
    }

    setState(() {
      _isWalking = false;
    });

    _loadHistoryAndCompanions();
    TopBarHeader.refreshTrigger.value++;
  }

  void _showRewardDialog(int coins, int xp, String? buffType, int buffVal, int buffDur) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_outline, color: Colors.green, size: 48),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLanguage.translate('completed_walk_summary'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                
                // Gained metrics
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildRewardItem(Icons.monetization_on, Colors.amber, '+$coins', AppLanguage.translate('coins')),
                    _buildRewardItem(Icons.star, Colors.purpleAccent, '+$xp', 'Player XP'),
                  ],
                ),

                if (buffType != null) ...[
                  const SizedBox(height: 16),
                  const Divider(color: AppColors.surfaceLight),
                  const SizedBox(height: 12),
                  Text(
                    AppLanguage.translate('active_buff').toUpperCase(),
                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        buffType == 'might' ? Icons.flash_on : (buffType == 'speed' ? Icons.directions_run : Icons.favorite),
                        color: Colors.cyanAccent,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '+$buffVal ${buffType.toUpperCase()} ($buffDur min)',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          AppLanguage.translate('details').toUpperCase(),
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          _generateAndShareCard(coins, xp, buffType, buffVal, buffDur);
                        },
                        child: Text(
                          AppLanguage.translate('share_result').toUpperCase(),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRewardItem(IconData icon, Color color, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
      ],
    );
  }

  Color _getRarityColor(String rarity) {
    switch (rarity.toLowerCase()) {
      case 'foundling':
        return AppColors.rarityFoundling;
      case 'stray':
        return AppColors.rarityStray;
      case 'explorer':
        return AppColors.rarityExplorer;
      case 'aristocrat':
        return AppColors.rarityAristocrat;
      case 'phantom':
        return AppColors.rarityPhantom;
      default:
        return AppColors.accent;
    }
  }

  void _generateAndShareCard(int coins, int xp, String? buffType, int buffVal, int buffDur) {
    final user = SupabaseConfig.client.auth.currentUser;
    final String userAvatar = user?.userMetadata?['avatar'] as String? ?? '🦊';
    final String userName = user?.userMetadata?['display_name'] as String? ??
                           user?.userMetadata?['full_name'] as String? ??
                           (user?.email != null && user!.email!.contains('@') ? user.email!.split('@').first : 'Explorer');
    final String dateStr = "${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().year} ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}";
    final String companionCutout = _selectedCompanion?['cutout_url'] ?? '';
    final String companionName = _selectedCompanion?['name'] ?? 'Companion';
    final int companionLevel = _selectedCompanion?['level'] ?? 1;
    final String companionRarity = _selectedCompanion?['rarity'] as String? ?? 'foundling';
    final Color rarityColor = _getRarityColor(companionRarity);

    // Calculate map center & dynamic fitZoom for route preview
    final Geographic routeCenter = _walkPath.isNotEmpty 
        ? Geographic(
            lat: (_walkPath.map((p) => p.lat).reduce((a, b) => a + b)) / _walkPath.length,
            lon: (_walkPath.map((p) => p.lon).reduce((a, b) => a + b)) / _walkPath.length,
          ) 
        : (_currentLocation ?? const Geographic(lat: 55.7558, lon: 37.6173));

    double fitZoom = 15.5;
    List<Geographic> cardPath = List.from(_walkPath);
    if (cardPath.length == 1) {
      cardPath.add(Geographic(
        lat: cardPath.first.lat + 0.00001,
        lon: cardPath.first.lon + 0.00001,
      ));
    }

    if (cardPath.length >= 2) {
      double minLat = cardPath.first.lat, maxLat = cardPath.first.lat;
      double minLon = cardPath.first.lon, maxLon = cardPath.first.lon;
      for (final pt in cardPath) {
        if (pt.lat < minLat) minLat = pt.lat;
        if (pt.lat > maxLat) maxLat = pt.lat;
        if (pt.lon < minLon) minLon = pt.lon;
        if (pt.lon > maxLon) maxLon = pt.lon;
      }
      final double maxDelta = math.max((maxLat - minLat).abs(), (maxLon - minLon).abs());
      if (maxDelta > 0.00001) {
        fitZoom = (15.2 - (math.log(maxDelta / 0.004) / math.ln2)).clamp(11.5, 17.0);
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'SHARE YOUR WALK',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Colors.white),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54),
                    onPressed: () => Navigator.of(context).pop(),
                  )
                ],
              ),
              const SizedBox(height: 12),

              // STEPN-style Premium Printable Card
              RepaintBoundary(
                key: _shareCardKey,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0F172A)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: rarityColor.withOpacity(0.4), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: rarityColor.withOpacity(0.15),
                        blurRadius: 24,
                        spreadRadius: 2,
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      // Header: User Info & Timestamp
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLight,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Text(userAvatar, style: const TextStyle(fontSize: 20)),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    userName,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  Text(
                                    dateStr,
                                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 10, fontFamily: 'monospace'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber.withOpacity(0.5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.monetization_on, color: Colors.amber, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  '+$coins COINS',
                                  style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 11, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Main Companion Card Display with Rarity Glowing Frame
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withOpacity(0.9),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: rarityColor.withOpacity(0.5), width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: rarityColor.withOpacity(0.2),
                              blurRadius: 16,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: rarityColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: rarityColor, width: 1.2),
                                  ),
                                  child: Text(
                                    '🐾 $companionName (Level $companionLevel)',
                                    style: TextStyle(color: rarityColor, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            // Glowing Circular Avatar Frame for Companion
                            Container(
                              width: 115,
                              height: 115,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF0F172A),
                                border: Border.all(color: rarityColor, width: 3),
                                boxShadow: [
                                  BoxShadow(
                                    color: rarityColor.withOpacity(0.6),
                                    blurRadius: 20,
                                    spreadRadius: 3,
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: ClipOval(
                                  child: companionCutout.isNotEmpty
                                      ? Image.network(
                                          companionCutout,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => Icon(Icons.pets, size: 55, color: rarityColor),
                                        )
                                      : Icon(Icons.pets, size: 55, color: rarityColor),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Key Workout Stats Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Column(
                            children: [
                              Text(
                                (_activeWalkDistanceMeters / 1000.0).toStringAsFixed(2),
                                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'monospace'),
                              ),
                              const Text('км', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          ),
                          Container(width: 1, height: 30, color: Colors.white12),
                          Column(
                            children: [
                              Text(
                                _formatDuration(_activeWalkDurationSeconds),
                                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'monospace'),
                              ),
                              const Text('Время', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          ),
                          Container(width: 1, height: 30, color: Colors.white12),
                          Column(
                            children: [
                              Text(
                                '+$xp',
                                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.purpleAccent, fontFamily: 'monospace'),
                              ),
                              const Text('XP', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Real Vector Map Canvas of the Walk Path (1:1 Native Scale)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SizedBox(
                          height: 160,
                          width: double.infinity,
                          child: Stack(
                            children: [
                              if (_signedMapUrl != null)
                                MapLibreMap(
                                  options: MapOptions(
                                    initCenter: routeCenter,
                                    initZoom: fitZoom,
                                    initStyle: _signedMapUrl!,
                                  ),
                                  layers: [
                                    if (cardPath.length >= 2)
                                      PolylineLayer(
                                        polylines: [
                                          Feature<LineString>(
                                            geometry: LineString.from(cardPath),
                                          )
                                        ],
                                        color: const Color(0xFF00E5FF),
                                        width: 4,
                                      )
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Footer Brand Bar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: const [
                              Icon(Icons.pets, color: AppColors.accent, size: 14),
                              SizedBox(width: 6),
                              Text(
                                'GAMECATCH',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1.5),
                              ),
                            ],
                          ),
                          const Text(
                            'Catch & Explore in Real-World',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 9, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Native Share Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                ),
                icon: const Icon(Icons.share, size: 20),
                label: const Text('ПОДЕЛИТЬСЯ В СОЦСЕТЯХ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1)),
                onPressed: () async {
                  try {
                    RenderRepaintBoundary boundary = _shareCardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
                    ui.Image image = await boundary.toImage(pixelRatio: 3.0);
                    ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
                    if (byteData != null) {
                      final buffer = byteData.buffer.asUint8List();
                      final tempDir = await getTemporaryDirectory();
                      final file = File('${tempDir.path}/gamecatch_walk_${DateTime.now().millisecondsSinceEpoch}.png');
                      await file.writeAsBytes(buffer);

                      // Native OS Share Sheet (Telegram, WhatsApp, X, Instagram, etc.)
                      await Share.shareXFiles(
                        [XFile(file.path)],
                        text: 'Моя прогулка с $companionName в GameCatch! 🐾\nПройдено: ${(_activeWalkDistanceMeters / 1000.0).toStringAsFixed(2)} км',
                      );

                      if (mounted) {
                        Navigator.of(context).pop();
                      }
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Ошибка создания изображения: $e'))
                      );
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCardStat(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 9, color: AppColors.textSecondary, letterSpacing: 0.5)),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
          ],
        ),
      ],
    );
  }

  // Format Duration helper
  String _formatDuration(int seconds) {
    final int hours = seconds ~/ 3600;
    final int minutes = (seconds % 3600) ~/ 60;
    final int remainingSeconds = seconds % 60;

    if (hours > 0) {
      return '$hours h ${minutes} m';
    } else if (minutes > 0) {
      return '$minutes m ${remainingSeconds} s';
    } else {
      return '$remainingSeconds s';
    }
  }

  void _showWalkDetails(dynamic walk) {
    final pathRaw = walk['gps_path'] as List<dynamic>?;
    final List<Geographic> points = [];
    if (pathRaw != null) {
      for (final pt in pathRaw) {
        if (pt is List && pt.length >= 2) {
          points.add(Geographic(lat: (pt[0] as num).toDouble(), lon: (pt[1] as num).toDouble()));
        }
      }
    }

    final petData = walk['pet'];
    final String companionType = petData?['animal_type'] ?? 'cat';
    final String companionRarity = petData?['rarity'] ?? 'foundling';
    final String cutoutUrl = petData?['cutout_photo_url'] ?? '';
    final translations = petData?['caught_animal_translations'] as List<dynamic>?;
    final String companionName = (translations != null && translations.isNotEmpty) 
        ? translations.first['name'] 
        : (companionType == 'cat' ? 'Кошка' : 'Собака');
    final Color rarityColor = _getRarityColor(companionRarity);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.only(left: 20, right: 10, top: 10, bottom: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ДЕТАЛИ ПРОГУЛКИ',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.cyanAccent.withOpacity(0.8), letterSpacing: 1),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    )
                  ],
                ),
              ),

              // Summary Stats bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 4.0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildRewardItem(Icons.directions_walk, Colors.cyanAccent, '${((walk['distance_meters'] ?? 0.0) / 1000.0).toStringAsFixed(2)} km', 'Distance'),
                      _buildRewardItem(Icons.timer, Colors.orangeAccent, _formatDuration(walk['duration_seconds'] ?? 0), 'Duration'),
                      _buildRewardItem(Icons.monetization_on, Colors.amber, '+${walk['coins_gained']}', 'Coins'),
                    ],
                  ),
                ),
              ),

              // Companion Info Bar with Photo & Name
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 6.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: rarityColor.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surfaceLight,
                          border: Border.all(color: rarityColor, width: 1.5),
                        ),
                        child: Center(
                          child: cutoutUrl.isNotEmpty
                              ? Image.network(cutoutUrl, fit: BoxFit.contain)
                              : Text(companionType == 'cat' ? '🐱' : (companionType == 'bird' ? '🐦' : '🐶'), style: const TextStyle(fontSize: 18)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            companionName,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            companionRarity.toUpperCase(),
                            style: TextStyle(color: rarityColor, fontWeight: FontWeight.bold, fontSize: 10, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                      if (walk['buff_type'] != null) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.cyanAccent.withOpacity(0.15),
                            border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '✨ BUFF: ${walk['buff_type'].toUpperCase()} (+${walk['buff_value']})',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Historical Map container
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: _isMapUrlLoading || _signedMapUrl == null
                        ? const Center(child: CircularProgressIndicator())
                        : MapLibreMap(
                            options: MapOptions(
                              initCenter: points.isNotEmpty 
                                  ? points.first 
                                  : const Geographic(lon: 37.6173, lat: 55.7558), // fallback Moscow
                              initZoom: 15.0,
                              initStyle: _signedMapUrl!,
                            ),
                            layers: [
                              if (points.isNotEmpty)
                                PolylineLayer(
                                  polylines: [
                                    Feature<LineString>(
                                      geometry: LineString.from(PathUtils.smoothPath(points)),
                                    )
                                  ],
                                  color: AppColors.accent,
                                  width: 4,
                                )
                            ],
                          ),
                  ),
                ),
              )
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isWalking) {
      return _buildLiveWalkUI();
    }

    return _buildOverviewUI();
  }

  Widget _buildOverviewUI() {
    return Column(
      children: [
        // Overall Walk Stats Card
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Card(
            margin: EdgeInsets.zero,
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: AppColors.accent.withOpacity(0.2)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLanguage.translate('walk_history').toUpperCase(),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: AppColors.textSecondary),
                      ),
                      const Icon(Icons.directions_run, color: AppColors.accent, size: 20),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Row metrics
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMetricItem('${_totalDistanceKm.toStringAsFixed(1)} km', AppLanguage.translate('total_distance')),
                      _buildMetricItem(_formatDuration(_totalDurationSeconds), AppLanguage.translate('total_time')),
                      _buildMetricItem('$_totalWalksCount', AppLanguage.translate('total_walks')),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  // Start walk triggers
                  if (_companions.isEmpty) ...[
                    Text(
                      AppLanguage.translate('no_cards_found'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ] else ...[
                    // Preconditions checker warning
                    if (!_gpsLocked)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          children: [
                            const Icon(Icons.gps_off, color: Colors.orangeAccent, size: 14),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                AppLanguage.translate('no_gps_error'),
                                style: const TextStyle(color: Colors.orangeAccent, fontSize: 11),
                              ),
                            )
                          ],
                        ),
                      ),
                    
                    // Category Filter Chips & Hide Resting Toggle
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'ВЫБОР СПУТНИКА',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, fontFamily: 'monospace'),
                        ),
                        InkWell(
                          onTap: () => setState(() => _hideResting = !_hideResting),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            child: Row(
                              children: [
                                Icon(
                                  _hideResting ? Icons.check_box : Icons.check_box_outline_blank,
                                  size: 16,
                                  color: _hideResting ? AppColors.accent : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Скрыть отдыхающих',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _hideResting ? AppColors.accent : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Quick Category Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildCategoryChip('all', '✨ ВСЕ'),
                          const SizedBox(width: 6),
                          _buildCategoryChip('cat', '🐱 КОШКИ'),
                          const SizedBox(width: 6),
                          _buildCategoryChip('dog', '🐶 СОБАКИ'),
                          const SizedBox(width: 6),
                          _buildCategoryChip('bird', '🐦 ПТИЦЫ'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Filtered Companion Carousel selector
                    Builder(
                      builder: (context) {
                        final filteredCompanions = _companions.where((comp) {
                          final type = comp['animal_type'].toString().toLowerCase();
                          if (_categoryFilter != 'all' && type != _categoryFilter) {
                            return false;
                          }
                          if (_hideResting && (comp['is_resting'] == true || comp['is_injured'] == true)) {
                            return false;
                          }
                          return true;
                        }).toList();

                        if (filteredCompanions.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: const Text(
                              'Нет доступных питомцев по выбранным фильтрам.',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }

                        return SizedBox(
                          height: 56,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: filteredCompanions.length,
                            itemBuilder: (context, index) {
                              final comp = filteredCompanions[index];
                              final isSelected = _selectedCompanion?['id'] == comp['id'];
                              final bool isInjured = comp['is_injured'] == true;
                              final bool isResting = comp['is_resting'] == true;
                              
                              return GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedCompanion = comp;
                                  });
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppColors.accent.withOpacity(0.15) : AppColors.surfaceLight,
                                    border: Border.all(
                                      color: isSelected 
                                          ? AppColors.accent 
                                          : (isInjured ? Colors.redAccent.withOpacity(0.4) : (isResting ? Colors.orangeAccent.withOpacity(0.4) : Colors.transparent)),
                                      width: 1.5,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(comp['animal_type'] == 'cat' ? '🐱' : (comp['animal_type'] == 'bird' ? '🐦' : '🐶'), style: const TextStyle(fontSize: 16)),
                                      const SizedBox(width: 6),
                                      Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            comp['name'],
                                            style: TextStyle(
                                              fontSize: 12, 
                                              fontWeight: FontWeight.bold,
                                              color: isInjured ? Colors.redAccent : (isSelected ? AppColors.accent : Colors.white),
                                            ),
                                          ),
                                          if (isInjured)
                                            const Text('🤕 Травма', style: TextStyle(fontSize: 9, color: Colors.redAccent))
                                          else if (isResting)
                                            const Text('⏳ Отдыхает', style: TextStyle(fontSize: 9, color: Colors.orangeAccent))
                                          else
                                            Text('Level ${comp['level'] ?? 1}', style: const TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(double.infinity, 54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        elevation: 6,
                        shadowColor: AppColors.accent.withOpacity(0.4),
                      ),
                      onPressed: _selectedCompanion == null ? null : _confirmStartWalk,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.play_arrow, size: 24),
                          const SizedBox(width: 8),
                          Text(
                            AppLanguage.translate('start_walk').toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        // List of history walks
        Expanded(
          child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : _walks.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _walks.length,
                      itemBuilder: (context, index) {
                        final walk = _walks[index];
                        final petType = walk['pet']?['animal_type'] ?? 'cat';
                        final petIcon = petType == 'cat' ? '🐱' : (petType == 'bird' ? '🐦' : '🐶');
                        final double km = (walk['distance_meters'] ?? 0.0) / 1000.0;
                        final duration = walk['duration_seconds'] ?? 0;
                        final date = DateTime.parse(walk['start_time']).toLocal();
                        final String dateStr = '${date.day}.${date.month}.${date.year}';
                        final petData = walk['pet'];
                        final String cutoutUrl = petData?['cutout_photo_url'] ?? '';
                        final translations = petData?['caught_animal_translations'] as List<dynamic>?;
                        final String petName = (translations != null && translations.isNotEmpty) 
                            ? translations.first['name'] 
                            : (petType == 'cat' ? 'Кошка' : 'Собака');

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => _showWalkDetails(walk),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Row(
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceLight,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppColors.accent.withOpacity(0.3)),
                                    ),
                                    child: Center(
                                      child: cutoutUrl.isNotEmpty
                                          ? Image.network(cutoutUrl, fit: BoxFit.contain)
                                          : Text(petIcon, style: const TextStyle(fontSize: 20)),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '🐾 $petName',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${km.toStringAsFixed(2)} км  •  ${_formatDuration(duration)}  •  $dateStr',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  
                                  // Coins reward badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.monetization_on, color: Colors.amber, size: 14),
                                        const SizedBox(width: 4),
                                        Text(
                                          '+${walk['coins_gained']}',
                                          style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  )
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.directions_run_outlined, size: 64, color: AppColors.textSecondary.withOpacity(0.3)),
          const SizedBox(height: 16),
          Text(
            AppLanguage.translate('no_walks_desc'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String catKey, String label) {
    final bool isSelected = _categoryFilter == catKey;
    return GestureDetector(
      onTap: () => setState(() => _categoryFilter = catKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accent : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricItem(String value, String label) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'monospace')),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildLiveWalkUI() {
    return Stack(
      children: [
        // Live map background
        Positioned.fill(
          child: _isMapUrlLoading || _signedMapUrl == null
              ? const Center(child: CircularProgressIndicator())
              : MapLibreMap(
                  onMapCreated: (controller) {
                    setState(() {
                      _liveMapController = controller;
                    });
                    if (_currentLocation != null) {
                      controller.moveCamera(center: _currentLocation!);
                    }
                  },
                  options: MapOptions(
                    initCenter: _currentLocation ?? const Geographic(lon: 37.6173, lat: 55.7558),
                    initZoom: 16.0,
                    initStyle: _signedMapUrl!,
                  ),
                  layers: [
                    if (_walkPath.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Feature<LineString>(
                            geometry: LineString.from(_walkPath),
                          )
                        ],
                        color: Colors.cyanAccent,
                        width: 5,
                      )
                  ],
                ),
        ),

        // Live stats panel overlay (top)
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.background.withOpacity(0.9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.cyanAccent.withOpacity(0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 10,
                )
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildLiveStatItem(
                  '${(_activeWalkDistanceMeters / 1000.0).toStringAsFixed(2)} km',
                  AppLanguage.translate('distance'),
                  Icons.directions_walk,
                  Colors.cyanAccent
                ),
                _buildLiveStatItem(
                  _formatDuration(_activeWalkDurationSeconds),
                  AppLanguage.translate('duration'),
                  Icons.timer,
                  Colors.orangeAccent
                ),
              ],
            ),
          ),
        ),

        // complete walk triggers (bottom)
        Positioned(
          bottom: 24,
          left: 32,
          right: 32,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pause Indicator if active
              if (_isPaused) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber),
                  ),
                  child: const Text(
                    '⏸️ ПРОГУЛКА НА ПАУЗЕ',
                    style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],

              // companion avatar indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.surfaceLight),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_selectedCompanion?['animal_type'] == 'cat' ? '🐱' : (_selectedCompanion?['animal_type'] == 'bird' ? '🐦' : '🐶'), style: const TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Text(
                      _selectedCompanion?['name'] ?? 'Companion',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Action Buttons Row: Pause / Resume & Complete Walk
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isPaused ? AppColors.accent : Colors.amber,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(0, 54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: _togglePause,
                      icon: Icon(_isPaused ? Icons.play_arrow : Icons.pause, size: 22),
                      label: Text(
                        _isPaused ? 'ПРОДОЛЖИТЬ' : 'ПАУЗА',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: _confirmCompleteWalk,
                      icon: const Icon(Icons.stop, size: 22),
                      label: Text(
                        AppLanguage.translate('end_walk').toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildLiveStatItem(String value, String label, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'monospace')),
            Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          ],
        )
      ],
    );
  }
}

class WalkRoutePainter extends CustomPainter {
  final List<Geographic> path;
  WalkRoutePainter({required List<Geographic> path})
      : path = PathUtils.smoothPath(path);

  @override
  void paint(Canvas canvas, Size size) {
    if (path.length < 2) return;

    // 2. Compute bounding box
    double minLat = path.first.lat;
    double maxLat = path.first.lat;
    double minLon = path.first.lon;
    double maxLon = path.first.lon;

    for (final pt in path) {
      if (pt.lat < minLat) minLat = pt.lat;
      if (pt.lat > maxLat) maxLat = pt.lat;
      if (pt.lon < minLon) minLon = pt.lon;
      if (pt.lon > maxLon) maxLon = pt.lon;
    }

    double dLat = maxLat - minLat;
    double dLon = maxLon - minLon;
    if (dLat < 0.0001) dLat = 0.0001;
    if (dLon < 0.0001) dLon = 0.0001;

    minLat -= dLat * 0.2;
    maxLat += dLat * 0.2;
    minLon -= dLon * 0.2;
    maxLon += dLon * 0.2;

    final double width = size.width;
    final double height = size.height;

    Offset toOffset(Geographic pt) {
      final double x = (pt.lon - minLon) / (maxLon - minLon) * width;
      final double y = (1.0 - (pt.lat - minLat) / (maxLat - minLat)) * height;
      return Offset(x, y);
    }

    final List<Offset> points = path.map(toOffset).toList();

    // 3. Draw Glow behind route line
    final Paint glowPaint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.4)
      ..strokeWidth = 8.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.0);

    final Path routePath = Path();
    routePath.moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      routePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(routePath, glowPaint);

    // 4. Draw Main Route line
    final Paint linePaint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(routePath, linePaint);

    // 5. Draw Start Pin (GO)
    final Offset startPt = points.first;
    final Paint startBgPaint = Paint()..color = const Color(0xFF10B981);
    canvas.drawCircle(startPt, 10, startBgPaint);

    final TextPainter goText = TextPainter(
      text: const TextSpan(
        text: 'GO',
        style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    goText.paint(canvas, startPt - Offset(goText.width / 2, goText.height / 2));

    // 6. Draw End Pin (END)
    final Offset endPt = points.last;
    final Paint endBgPaint = Paint()..color = const Color(0xFFEF4444);
    canvas.drawCircle(endPt, 10, endBgPaint);

    final TextPainter endText = TextPainter(
      text: const TextSpan(
        text: 'END',
        style: TextStyle(color: Colors.white, fontSize: 7, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    endText.paint(canvas, endPt - Offset(endText.width / 2, endText.height / 2));
  }

  @override
  bool shouldRepaint(covariant WalkRoutePainter oldDelegate) => true;
}

