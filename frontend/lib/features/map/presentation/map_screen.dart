import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:maplibre/maplibre.dart' hide Position;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/services/map_style_cache_service.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/silhouette_glow.dart';
import 'package:game_catch/features/album/presentation/screens/pet_detail_screen.dart';
import 'package:game_catch/features/album/presentation/widgets/pulsating_help_icon.dart';
import 'package:game_catch/features/map/presentation/widgets/pet_selection_bottom_sheet.dart';
import 'package:game_catch/core/api_client.dart';
import 'package:path_provider/path_provider.dart';
import 'package:game_catch/core/utils/hex_utils.dart';
import 'package:dio/dio.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';

class MapScreen extends StatefulWidget {
  final bool isActive;
  const MapScreen({super.key, this.isActive = false});

  // Global static notifier to programmatic center map camera
  static final ValueNotifier<Geographic?> mapCenterTrigger = ValueNotifier<Geographic?>(null);

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _HomeScreenSighting {
  final String id;
  final String userId;
  final Geographic point;
  final String animalType;
  final String rarity;
  final String cutoutUrl;
  final String name;
  final String description;
  final List<String> traits;
  final int charm;
  final int speed;
  final int might;
  final int level;
  final int experience;
  final int statPoints;
  final int battlesWon;
  final int battlesLost;
  final int defendsWon;
  final int defendsLost;
  final DateTime? injuredUntil;
  final DateTime? lastWalkTime;

  _HomeScreenSighting({
    required this.id,
    required this.userId,
    required this.point,
    required this.animalType,
    required this.rarity,
    required this.cutoutUrl,
    required this.name,
    required this.description,
    required this.traits,
    required this.charm,
    required this.speed,
    required this.might,
    required this.level,
    required this.experience,
    required this.statPoints,
    required this.battlesWon,
    required this.battlesLost,
    required this.defendsWon,
    required this.defendsLost,
    this.injuredUntil,
    this.lastWalkTime,
  });
}

class _MapScreenState extends State<MapScreen> {
  MapController? _mapController;
  Geographic _mapCenter = const Geographic(lon: 37.6173, lat: 55.7558); // по умолчанию Москва
  Geographic? _playerLocation;
  StreamSubscription<Position>? _positionStream;
  _HomeScreenSighting? _selectedSighting;

  String? _signedMapUrl;
  bool _isMapUrlLoading = true;
  bool _isLocationLoading = true;


  int _meatLures = 3;
  int _grainLures = 0;
  DateTime? _lastLureUseTime;
  List<_HomeScreenSighting> _sightings = [];
  bool _isLoading = true;
  bool _firstLoad = true;
  double _currentZoom = 13.0;
  bool _isDownloadingMap = false;
  bool _showPlayerAvatar = true;
  bool _isLegendExpanded = true;

  @override
  void initState() {
    super.initState();
    _fetchMapUrl();
    _loadData();
    _startLocationUpdates();
    MapScreen.mapCenterTrigger.addListener(_onMapCenterTriggered);
    TopBarHeader.refreshTrigger.addListener(_loadData);
  }

  void _onMapCenterTriggered() {
    final target = MapScreen.mapCenterTrigger.value;
    if (target != null && _mapController != null && mounted) {
      _mapController!.moveCamera(center: target, zoom: 16.0, pitch: 50.0);
      setState(() {
        _mapCenter = target;
      });
      // Clear the trigger
      MapScreen.mapCenterTrigger.value = null;
    }
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    MapScreen.mapCenterTrigger.removeListener(_onMapCenterTriggered);
    TopBarHeader.refreshTrigger.removeListener(_loadData);
    super.dispose();
  }

  Future<void> _fetchMapUrl() async {
    try {
      final style = await MapStyleCacheService.getLocalAdaptedStyle();
      if (mounted) {
        setState(() {
          _signedMapUrl = style;
          _isMapUrlLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[MapScreen] Failed to load cached map style: $e');
      if (mounted) {
        setState(() => _isMapUrlLoading = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadData();
    }
  }

  void _startLocationUpdates() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _isLocationLoading = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _isLocationLoading = false);
        return;
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        // Пробуем получить последнее известное местоположение для мгновенной загрузки
        try {
          final lastPos = await Geolocator.getLastKnownPosition();
          if (lastPos != null && mounted) {
            setState(() {
              _playerLocation = Geographic(lon: lastPos.longitude, lat: lastPos.latitude);
              _mapCenter = _playerLocation!;
              _isLocationLoading = false;
            });
            _mapController?.moveCamera(center: _playerLocation!, zoom: 14.0, pitch: 50.0);
          }
        } catch (e) {
          debugPrint('[MapScreen] Last known position error: $e');
        }

        // Начальная геолокация игрока
        try {
          final pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 8),
          );
          if (mounted) {
            setState(() {
              _playerLocation = Geographic(lon: pos.longitude, lat: pos.latitude);
              _mapCenter = _playerLocation!;
              _isLocationLoading = false;
            });
            _mapController?.moveCamera(center: _playerLocation!, zoom: 16.0, pitch: 50.0);
            MapStyleCacheService.checkAndDownloadRegion(pos.latitude, pos.longitude);
            _loadData();
          }
        } catch (e) {
          debugPrint('[MapScreen] getCurrentPosition error: $e');
          if (mounted) {
            setState(() => _isLocationLoading = false);
          }
        }

        // Подписка на обновление геопозиции
        _positionStream = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5, // Обновлять каждые 5 метров
          ),
        ).listen((Position position) {
          if (mounted) {
            final newLoc = Geographic(lon: position.longitude, lat: position.latitude);
            bool movedToNewSector = false;
            final bool wasLocationNull = _playerLocation == null;

            if (_playerLocation != null) {
              final oldHex = HexUtils.latLonToHex(_playerLocation!.lat, _playerLocation!.lon);
              final newHex = HexUtils.latLonToHex(newLoc.lat, newLoc.lon);
              if (oldHex.key != newHex.key || oldHex.value != newHex.value) {
                movedToNewSector = true;
              }
            } else {
              movedToNewSector = true;
            }

            setState(() {
              _playerLocation = newLoc;
              if (wasLocationNull) {
                _mapCenter = newLoc;
                _isLocationLoading = false;
              }
            });

            // Запускаем фоновое скачивание оффлайн-региона карты
            MapStyleCacheService.checkAndDownloadRegion(newLoc.lat, newLoc.lon);

            if (wasLocationNull) {
              _mapController?.moveCamera(center: newLoc, zoom: 16.0);
            }

            if (movedToNewSector) {
              _loadData();
            }
          }
        });
      }
    } catch (e) {
      debugPrint('[MapScreen] Error starting location updates: $e');
      if (mounted) {
        setState(() => _isLocationLoading = false);
      }
    }
  }

  Future<void> _loadData() async {
    try {
      final user = SupabaseConfig.client.auth.currentUser;
      if (user != null) {
        // 1. Загружаем баланс приманок пользователя
        try {
          await SupabaseConfig.client.rpc('recharge_user_lures', params: {'p_user_id': user.id});
        } catch (e) {
          debugPrint('[MapScreen] Error recharging lures: $e');
        }
        final profileResponse = await SupabaseConfig.client
            .from('profiles')
            .select('meat_lures, grain_lures, last_lure_use_time')
            .eq('id', user.id)
            .maybeSingle();

        // Определяем язык: сначала проверяем метаданные пользователя, затем локаль девайса
        final String? userLang = user.userMetadata?['language'] as String?;
        final String deviceLang = Localizations.localeOf(context).languageCode;
        final String currentLang = userLang ?? deviceLang;
        final Set<String> supportedLangs = {'en', 'ru', 'fr', 'de', 'es'};
        final String queryLang = supportedLangs.contains(currentLang) ? currentLang : 'en';

        // 2. Загружаем последние прогулки питомцев игрока
        final Map<String, DateTime> petLastWalkMap = {};
        try {
          final walksResponse = await SupabaseConfig.client
              .from('walks')
              .select('pet_id, start_time')
              .eq('user_id', user.id)
              .order('start_time', ascending: false);

          if (walksResponse != null) {
            for (final walk in walksResponse as List<dynamic>) {
              final pId = walk['pet_id']?.toString();
              final sTimeStr = walk['start_time'] as String?;
              final sTime = sTimeStr != null ? DateTime.tryParse(sTimeStr) : null;
              if (pId != null && sTime != null && !petLastWalkMap.containsKey(pId)) {
                petLastWalkMap[pId] = sTime;
              }
            }
          }
        } catch (e) {
          debugPrint('[MapScreen] Error fetching walks: $e');
        }

        // 3. Загружаем питомцев пользователя и питомцев других игроков по отдельности
        const selectFields = '''
          id, user_id, latitude, longitude, animal_type, rarity, cutout_photo_url,
          might, speed, charm, level, experience, stat_points,
          battles_won, battles_lost, defends_won, defends_lost, injured_until,
          caught_animal_translations (
            name, description, personality_traits
          )
        ''';

        List<dynamic> animalsList = [];

        // 3a. Питомцы текущего пользователя
        try {
          final userAnimals = await SupabaseConfig.client
              .from('caught_animals')
              .select(selectFields)
              .eq('user_id', user.id)
              .eq('caught_animal_translations.language_code', queryLang);
          if (userAnimals != null) {
            animalsList.addAll(userAnimals as List<dynamic>);
          }
        } catch (e) {
          debugPrint('[MapScreen] Error fetching user animals: $e');
        }

        // 3b. Питомцы других игроков поблизости
        if (_playerLocation != null) {
          try {
            final double lat = _playerLocation!.lat;
            final double lon = _playerLocation!.lon;
            final double cosLat = math.cos(lat * math.pi / 180.0).abs();
            final double dLat = 0.25; // ~28 км вокруг игрока (покрытие всего города)
            final double dLon = 0.25 / (cosLat < 0.01 ? 0.01 : cosLat);

            final nearbyAnimals = await SupabaseConfig.client
                .from('caught_animals')
                .select(selectFields)
                .neq('user_id', user.id)
                .gte('latitude', lat - dLat)
                .lte('latitude', lat + dLat)
                .gte('longitude', lon - dLon)
                .lte('longitude', lon + dLon)
                .eq('caught_animal_translations.language_code', queryLang);

            if (nearbyAnimals != null) {
              animalsList.addAll(nearbyAnimals as List<dynamic>);
            }
          } catch (e) {
            debugPrint('[MapScreen] Error fetching nearby animals: $e');
          }
        }

        // Убираем дубликаты
        final Map<String, dynamic> uniqueAnimalsMap = {};
        for (final item in animalsList) {
          final idStr = item['id']?.toString();
          if (idStr != null) {
            uniqueAnimalsMap[idStr] = item;
          }
        }

        if (mounted) {
          setState(() {
            if (profileResponse != null) {
              _meatLures = profileResponse['meat_lures'] ?? 0;
              _grainLures = profileResponse['grain_lures'] ?? 0;
              final useTimeStr = profileResponse['last_lure_use_time'] as String?;
              _lastLureUseTime = useTimeStr != null ? DateTime.tryParse(useTimeStr)?.toLocal() : null;
            }

            _sightings = [];
            MapEntry<int, int>? playerHex;
            if (_playerLocation != null) {
              playerHex = HexUtils.latLonToHex(_playerLocation!.lat, _playerLocation!.lon);
            }

            for (final item in uniqueAnimalsMap.values) {
              final translations = item['caught_animal_translations'] as List<dynamic>?;
              if (translations == null || translations.isEmpty) continue;

              final trans = translations.first;
              final traitsData = trans['personality_traits'] as Map<String, dynamic>?;
              final List<dynamic> traitsList = traitsData?['traits'] ?? [];

              final double? petLat = item['latitude'] != null ? (item['latitude'] as num).toDouble() : null;
              final double? petLon = item['longitude'] != null ? (item['longitude'] as num).toDouble() : null;
              final String petUserId = item['user_id']?.toString() ?? '';

              if (petLat == null || petLon == null || (petLat == 0.0 && petLon == 0.0)) {
                continue;
              }



              final int hash = item['id'].hashCode;

              _sightings.add(
                _HomeScreenSighting(
                  id: item['id'],
                  userId: petUserId,
                  point: Geographic(lon: petLon, lat: petLat),
                  animalType: item['animal_type'],
                  rarity: item['rarity'],
                  cutoutUrl: item['cutout_photo_url'] ?? '',
                  name: trans['name'] ?? 'Unknown',
                  description: trans['description'] ?? '',
                  traits: traitsList.map((e) => e.toString()).toList(),
                  charm: item['charm'] ?? ((hash % 40) + 60),
                  speed: item['speed'] ?? (((hash >> 2) % 50) + 50),
                  might: item['might'] ?? (((hash >> 4) % 45) + 55),
                  level: item['level'] ?? 1,
                  experience: item['experience'] ?? 0,
                  statPoints: item['stat_points'] ?? 0,
                  battlesWon: item['battles_won'] ?? 0,
                  battlesLost: item['battles_lost'] ?? 0,
                  defendsWon: item['defends_won'] ?? 0,
                  defendsLost: item['defends_lost'] ?? 0,
                  injuredUntil: item['injured_until'] != null ? DateTime.parse(item['injured_until']) : null,
                  lastWalkTime: petLastWalkMap[item['id']?.toString()],
                ),
              );
            }

            // Динамически центрируем карту по игроку или по последней поимке только на первом запуске
            if (_firstLoad) {
              _firstLoad = false;
              if (_playerLocation != null) {
                _mapCenter = _playerLocation!;
                _mapController?.moveCamera(center: _mapCenter, zoom: 16.0);
              } else if (_sightings.isNotEmpty) {
                _mapCenter = _sightings.last.point;
                _mapController?.moveCamera(center: _mapCenter, zoom: 16.0);
              } else {
                _centerMapByGps();
              }
            }
          });
        }
      }
    } catch (e) {
      debugPrint("Failed to fetch Map and Profile data: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showLureStatusDialog() {
    showDialog(
      context: context,
      builder: (context) => LureStatusDialog(
        meatLures: _meatLures,
        grainLures: _grainLures,
        lastLureUseTime: _lastLureUseTime,
      ),
    ).then((_) {
      _loadData();
    });
  }

  Future<void> _centerMapByGps() async {
    if (_playerLocation != null) {
      _mapController?.moveCamera(center: _playerLocation!, zoom: 16.0);
      return;
    }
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
          if (mounted) {
            setState(() {
              _playerLocation = Geographic(lon: position.longitude, lat: position.latitude);
              _mapCenter = _playerLocation!;
            });
            _mapController?.moveCamera(center: _mapCenter, zoom: 16.0);
          }
        }
      }
    } catch (e) {
      debugPrint('[MapScreen] Failed to get GPS position for centering: $e');
    }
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
        return AppColors.rarityFoundling;
    }
  }

  void _showAvatarSettings() {
    final user = Supabase.instance.client.auth.currentUser;
    final String currentName = user?.userMetadata?['display_name'] as String? ?? 
                               user?.userMetadata?['full_name'] as String? ?? 
                               (user?.email != null && user!.email!.contains('@') ? user.email!.split('@').first : 'Explorer');
    final TextEditingController nameController = TextEditingController(text: currentName);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final List<String> avatars = ['🦊', '🐼', '🐨', '🐯', '🐸'];
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
            left: 20,
            right: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ПРОФИЛЬ И ИМЯ',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              // Поле смены ника
              TextField(
                controller: nameController,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Ваше имя / Никнейм',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  prefixIcon: const Icon(Icons.person, color: AppColors.accent),
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'ВЫБОР АВАТАРА',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: avatars.map((emoji) {
                  return GestureDetector(
                    onTap: () async {
                      try {
                        await Supabase.instance.client.auth.updateUser(
                          UserAttributes(data: {
                            'avatar': emoji,
                            'display_name': nameController.text.trim(),
                          }),
                        );
                        if (mounted) setState(() {});
                      } catch (e) {
                        debugPrint('Failed to save avatar: $e');
                      }
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.textSecondary.withOpacity(0.2),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        emoji,
                        style: const TextStyle(fontSize: 30),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  try {
                    await Supabase.instance.client.auth.updateUser(
                      UserAttributes(data: {
                        'display_name': nameController.text.trim(),
                      }),
                    );
                    if (mounted) setState(() {});
                  } catch (e) {
                    debugPrint('Failed to save nickname: $e');
                  }
                  Navigator.pop(context);
                },
                child: const Text('СОХРАНИТЬ ИМЯ', style: TextStyle(fontWeight: FontWeight.bold)),
              )
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfileButton() {
    final String avatar = Supabase.instance.client.auth.currentUser?.userMetadata?['avatar'] as String? ?? '🦊';
    return GestureDetector(
      onTap: _showAvatarSettings,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.surface.withOpacity(0.9),
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.accent.withOpacity(0.5),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.accent.withOpacity(0.2),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Text(
          avatar,
          style: const TextStyle(fontSize: 24),
        ),
      ),
    );
  }

  String? _lastLoadedLanguage;

  List<LocalSector> _calculateNearbySectors() {
    final playerLoc = _playerLocation ?? _mapCenter;
    final playerHex = HexUtils.latLonToHex(playerLoc.lat, playerLoc.lon);
    final int pq = playerHex.key;
    final int pr = playerHex.value;
    
    Map<String, LocalSector> sectorsMap = {};
    
    // Генерируем 19 гексагонов в радиусе 2 колец вокруг игрока
    // Используем кубические координаты: |dq| <= 2, |dr| <= 2, |ds| <= 2 (где ds = -dq - dr)
    for (int dq = -2; dq <= 2; dq++) {
      for (int dr = math.max(-2, -dq - 2); dr <= math.min(2, -dq + 2); dr++) {
        final int q = pq + dq;
        final int r = pr + dr;
        final center = HexUtils.hexToLatLon(q, r);
        final key = '$q,$r';
        sectorsMap[key] = LocalSector(
          q: q,
          r: r,
          centerLat: center.lat,
          centerLon: center.lon,
          userPetCounts: {},
        );
      }
    }
    
    // Группируем питомцев по секторам во всей видимой области (до 28 км)
    for (final sighting in _sightings) {
      final petHex = HexUtils.latLonToHex(sighting.point.lat, sighting.point.lon);
      final int q = petHex.key;
      final int r = petHex.value;
      final key = '$q,$r';
      
      sectorsMap.putIfAbsent(key, () {
        final center = HexUtils.hexToLatLon(q, r);
        return LocalSector(
          q: q,
          r: r,
          centerLat: center.lat,
          centerLon: center.lon,
          userPetCounts: {},
        );
      });
      
      final userId = sighting.userId;
      sectorsMap[key]!.userPetCounts[userId] = (sectorsMap[key]!.userPetCounts[userId] ?? 0) + 1;
    }

    debugPrint('[MapScreen] Player hex: ($pq, $pr), Total sectors: ${sectorsMap.length}');
    for (final entry in sectorsMap.entries) {
      if (entry.value.userPetCounts.isNotEmpty) {
        debugPrint('[MapScreen] Sector ${entry.key}: pets=${entry.value.userPetCounts}, owner=${entry.value.getOwnerId()}'  );
      }
    }
    
    return sectorsMap.values.toList();
  }

  List<PetCluster> _clusterSightings([List<_HomeScreenSighting>? sightingsToCluster]) {
    final targetList = sightingsToCluster ?? _sightings;
    double clusterRadius = 0.04 / math.pow(2.0, _currentZoom - 8.0);
    if (clusterRadius < 0.005) clusterRadius = 0.005;
    
    List<PetCluster> clusters = [];
    for (final sighting in targetList) {
      bool addedToCluster = false;
      for (final cluster in clusters) {
        double dLat = (sighting.point.lat - cluster.lat).abs();
        double dLon = (sighting.point.lon - cluster.lon).abs();
        if (dLat < clusterRadius && dLon < clusterRadius) {
          cluster.sightings.add(sighting);
          
          // Вычисляем гео-центр масс для точного виртуального позиционирования кластера
          double sumLat = 0;
          double sumLon = 0;
          for (final s in cluster.sightings) {
            sumLat += s.point.lat;
            sumLon += s.point.lon;
          }
          cluster.lat = sumLat / cluster.sightings.length;
          cluster.lon = sumLon / cluster.sightings.length;

          addedToCluster = true;
          break;
        }
      }
      if (!addedToCluster) {
        clusters.add(PetCluster(
          lat: sighting.point.lat,
          lon: sighting.point.lon,
          sightings: [sighting],
        ));
      }
    }
    return clusters;
  }

  void _updateZoomLevel() {
    if (_mapController != null) {
      final newZoom = _mapController!.getCamera().zoom;
      if ((newZoom - _currentZoom).abs() > 0.1) {
        setState(() {
          _currentZoom = newZoom;
        });
      }
    }
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Реактивная перезагрузка данных при смене языка в настройках
    final String? metadataLang = Supabase.instance.client.auth.currentUser?.userMetadata?['language'] as String?;
    if (metadataLang != _lastLoadedLanguage) {
      _lastLoadedLanguage = metadataLang;
      Future.microtask(() => _loadData());
    }

    final String currentUserId = SupabaseConfig.client.auth.currentUser?.id ?? '';
    final List<Marker> markers = [];
    final List<PolygonLayer> sectorPolygons = [];

    if (_currentZoom >= 12.0) {
      // 1. Расчет активных секторов вокруг местоположения игрока
      final nearbySectors = _calculateNearbySectors();
      final playerLoc = _playerLocation ?? _mapCenter;
      final playerHex = HexUtils.latLonToHex(playerLoc.lat, playerLoc.lon);

      // Активные 19 секторов (радиус 2 кольца) для отображения индивидуальных питомцев
      final activeSectorKeys = nearbySectors
          .where((s) => HexUtils.hexDistance(playerHex.key, playerHex.value, s.q, s.r) <= 2)
          .map((s) => '${s.q},${s.r}')
          .toSet();

      final List<_HomeScreenSighting> insideSectorSightings = [];
      final List<_HomeScreenSighting> outsideSectorSightings = [];

      for (final sighting in _sightings) {
        final hex = HexUtils.latLonToHex(sighting.point.lat, sighting.point.lon);
        final key = '${hex.key},${hex.value}';
        if (activeSectorKeys.contains(key)) {
          insideSectorSightings.add(sighting);
        } else {
          outsideSectorSightings.add(sighting);
        }
      }

      // 2. Индивидуальные метки только для животных внутри активных секторов
      markers.addAll(insideSectorSightings.map((sighting) {
        final isBird = sighting.animalType == 'bird';
        final isDog = sighting.animalType == 'dog';
        
        final IconData markerIcon = isBird 
            ? Icons.grain 
            : (isDog ? Icons.pets : Icons.pets);
            
        final Color markerColor = _getRarityColor(sighting.rarity);

        return Marker(
          point: sighting.point,
          size: const Size(50, 50),
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedSighting = sighting;
              });
            },
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface.withOpacity(0.9),
                shape: BoxShape.circle,
                border: Border.all(color: markerColor, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: markerColor.withOpacity(0.4),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: ClipOval(
                  child: sighting.cutoutUrl.isNotEmpty
                      ? Image.network(
                          sighting.cutoutUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return Icon(markerIcon, color: markerColor, size: 20);
                          },
                        )
                      : Icon(markerIcon, color: markerColor, size: 20),
                ),
              ),
            ),
          ),
        );
      }));

      // 3. Кластеризация для питомцев за пределами активных секторов (каждому сектору свой пончик)
      final Map<String, PetCluster> sectorClustersMap = {};
      for (final sighting in outsideSectorSightings) {
        final hex = HexUtils.latLonToHex(sighting.point.lat, sighting.point.lon);
        final key = '${hex.key},${hex.value}';
        
        if (!sectorClustersMap.containsKey(key)) {
          final center = HexUtils.hexToLatLon(hex.key, hex.value);
          sectorClustersMap[key] = PetCluster(
            lat: center.lat,
            lon: center.lon,
            sightings: [],
          );
        }
        sectorClustersMap[key]!.sightings.add(sighting);
      }
      final outsideClusters = sectorClustersMap.values.toList();
      for (final cluster in outsideClusters) {
        int cats = cluster.sightings.where((s) => s.animalType == 'cat').length;
        int dogs = cluster.sightings.where((s) => s.animalType == 'dog').length;
        int birds = cluster.sightings.where((s) => s.animalType == 'bird').length;
        int total = cluster.sightings.length;

        markers.add(
          Marker(
            point: Geographic(lon: cluster.lon, lat: cluster.lat),
            size: const Size(48, 48),
            child: GestureDetector(
              onTap: () => _showClusterDetailsModal(cluster),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surface.withOpacity(0.95),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.4),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: ClusterDoughnutPainter(cats: cats, dogs: dogs, birds: birds),
                      ),
                    ),
                    Center(
                      child: Text(
                        '$total',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          fontFamily: 'monospace',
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
      
      List<Feature<Polygon>> playerSectors = [];
      List<Feature<Polygon>> competitorSectors = [];
      List<Feature<Polygon>> contestedSectors = [];
      List<Feature<Polygon>> neutralSectors = [];
      List<Feature<Polygon>> unclaimedWithPetsSectors = [];

      for (final sector in nearbySectors) {
        final vertices = HexUtils.getHexVerticesByAxial(sector.q, sector.r);
        final polyFeature = Feature<Polygon>(
          geometry: Polygon.from([
            vertices.map((v) => Geographic(lon: v.lon, lat: v.lat)).toList()
          ]),
        );
        
        final ownerId = sector.getOwnerId();
        final isContested = sector.isContested();
        
        if (ownerId == currentUserId) {
          playerSectors.add(polyFeature);
        } else if (isContested) {
          contestedSectors.add(polyFeature);
        } else if (ownerId != null) {
          competitorSectors.add(polyFeature);
        } else {
          if (sector.userPetCounts.isNotEmpty) {
            unclaimedWithPetsSectors.add(polyFeature);
          } else {
            neutralSectors.add(polyFeature);
          }
        }

        // Добавляем круглый индикатор по центру сектора ТОЛЬКО для активных 19 секторов игрока
        if (sector.userPetCounts.isNotEmpty && activeSectorKeys.contains('${sector.q},${sector.r}')) {
          final totalPets = sector.userPetCounts.values.reduce((a, b) => a + b);
          markers.add(
            Marker(
              point: Geographic(lon: sector.centerLon, lat: sector.centerLat),
              size: const Size(36, 36),
              child: Container(
                decoration: BoxDecoration(
                  color: ownerId == currentUserId 
                      ? Colors.green.withOpacity(0.9) 
                      : (isContested 
                          ? Colors.orange.withOpacity(0.9) 
                          : (ownerId == null ? Colors.blue.withOpacity(0.9) : Colors.red.withOpacity(0.9))),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: Center(
                  child: Text(
                    isContested ? '⚔️' : '$totalPets',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
      }

      if (neutralSectors.isNotEmpty) {
        sectorPolygons.add(PolygonLayer(
          polygons: neutralSectors,
          // alpha НЕ может быть 0 — MapLibre использует color.a как fill-opacity всего слоя
          color: const Color(0x0AFFFFFF), // почти прозрачный белый (alpha ~4%)
          outlineColor: Colors.cyanAccent,
        ));
      }
      if (unclaimedWithPetsSectors.isNotEmpty) {
        sectorPolygons.add(PolygonLayer(
          polygons: unclaimedWithPetsSectors,
          color: const Color(0x250088FF), // бледно-синий (alpha ~14.5%)
          outlineColor: Colors.lightBlueAccent.withOpacity(0.4),
        ));
      }
      if (playerSectors.isNotEmpty) {
        sectorPolygons.add(PolygonLayer(
          polygons: playerSectors,
          color: const Color(0x4000FF00), // зеленый с alpha ~25%
          outlineColor: Colors.greenAccent,
        ));
      }
      if (competitorSectors.isNotEmpty) {
        sectorPolygons.add(PolygonLayer(
          polygons: competitorSectors,
          color: const Color(0x40FF0000), // красный с alpha ~25%
          outlineColor: Colors.redAccent,
        ));
      }
      if (contestedSectors.isNotEmpty) {
        sectorPolygons.add(PolygonLayer(
          polygons: contestedSectors,
          color: const Color(0x40FF9800), // оранжевый с alpha ~25%
          outlineColor: Colors.orangeAccent,
        ));
      }
      debugPrint('[MapScreen] Zoom=$_currentZoom, Polygons: neutral=${neutralSectors.length}, player=${playerSectors.length}, comp=${competitorSectors.length}, contested=${contestedSectors.length}, unclaimedWithPets=${unclaimedWithPetsSectors.length}, total layers=${sectorPolygons.length}');
    } else {
      // 3. Zoom < 12.0 - Кластеризация
      final clusters = _clusterSightings();
      for (final cluster in clusters) {
        int cats = cluster.sightings.where((s) => s.animalType == 'cat').length;
        int dogs = cluster.sightings.where((s) => s.animalType == 'dog').length;
        int birds = cluster.sightings.where((s) => s.animalType == 'bird').length;
        int total = cluster.sightings.length;

        markers.add(
          Marker(
            point: Geographic(lon: cluster.lon, lat: cluster.lat),
            size: const Size(48, 48),
            child: GestureDetector(
              onTap: () => _showClusterDetailsModal(cluster),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surface.withOpacity(0.95),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.4),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: ClusterDoughnutPainter(cats: cats, dogs: dogs, birds: birds),
                      ),
                    ),
                    Center(
                      child: Text(
                        '$total',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          fontFamily: 'monospace',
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
    }

    // Добавляем маркер игрока (если не скрыт)
    if (_playerLocation != null && _showPlayerAvatar) {
      final String avatar = Supabase.instance.client.auth.currentUser?.userMetadata?['avatar'] as String? ?? '🦊';
      markers.add(
        Marker(
          point: _playerLocation!,
          size: const Size(50, 50),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.2),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.accent, width: 2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withOpacity(0.4),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Center(
              child: Text(
                avatar,
                style: const TextStyle(fontSize: 26),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          // Векторная карта MapLibre
          if (_isMapUrlLoading || _isLocationLoading)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: AppColors.accent),
                  const SizedBox(height: 16),
                  Text(
                    _isMapUrlLoading 
                        ? AppLanguage.translate('loading_style') 
                        : AppLanguage.translate('locating'),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            )
          else if (_signedMapUrl == null)
            Center(
              child: Text(
                AppLanguage.translate('map_load_error'),
                style: const TextStyle(color: AppColors.textPrimary),
              ),
            )
          else
            MapLibreMap(
              onMapCreated: (controller) {
                setState(() {
                  _mapController = controller;
                });
              },
              onEvent: (event) {
                if (event is MapEventClick) {
                  if (_selectedSighting != null) {
                    setState(() {
                      _selectedSighting = null;
                    });
                  }
                } else if (event is MapEventMoveCamera || event is MapEventCameraIdle) {
                  _updateZoomLevel();
                }
              },
              options: MapOptions(
                initCenter: _mapCenter,
                initZoom: 16.0,
                initPitch: 50.0,
                initStyle: _signedMapUrl!,
              ),
              layers: [
                if (_currentZoom >= 12.0) ...sectorPolygons,
              ],
              children: [
                WidgetLayer(
                  markers: markers,
                  allowInteraction: true,
                ),
              ],
            ),
          
          // Панель баланса приманок (Floating Lure Inventory) + кнопка профиля (поднята наверх под меню)
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildLureIndicator(
                  icon: Icons.cookie,
                  color: Colors.orangeAccent,
                  count: _meatLures,
                  maxCount: 3,
                  label: AppLanguage.translate('meat'),
                  onTap: _showLureStatusDialog,
                ),
                _buildProfileButton(),
                _buildLureIndicator(
                  icon: Icons.grain,
                  color: Colors.lightGreen,
                  count: _grainLures,
                  maxCount: 1,
                  label: AppLanguage.translate('grain'),
                  onTap: _showLureStatusDialog,
                ),
              ],
            ),
          ),

          // Интерактивная легенда карты (работает на любом зуме)
          Positioned(
            top: 80,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface.withOpacity(0.9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.textSecondary.withOpacity(0.2),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _isLegendExpanded = !_isLegendExpanded;
                      });
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.map_outlined, size: 14, color: AppColors.accent),
                        const SizedBox(width: 6),
                        Text(
                          AppLanguage.translate('legend').toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          _isLegendExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                  if (_isLegendExpanded) ...[
                    const SizedBox(height: 8),
                    _buildLegendItem(const Color(0xFFFF9F43), AppLanguage.translate('cats')),
                    const SizedBox(height: 4),
                    _buildLegendItem(const Color(0xFF54A0FF), AppLanguage.translate('dogs')),
                    const SizedBox(height: 4),
                    _buildLegendItem(const Color(0xFF2ED573), AppLanguage.translate('birds')),
                    const SizedBox(height: 6),
                    Container(height: 1, width: 85, color: Colors.white10),
                    const SizedBox(height: 6),
                    _buildLegendItem(Colors.greenAccent, AppLanguage.translate('my_sectors')),
                    const SizedBox(height: 4),
                    _buildLegendItem(Colors.lightBlueAccent, AppLanguage.translate('sectors_with_pets')),
                    const SizedBox(height: 4),
                    _buildLegendItem(Colors.redAccent, AppLanguage.translate('competitor_sectors')),
                  ],
                ],
              ),
            ),
          ),

          // Кнопки управления картой (справа внизу)
          Positioned(
            bottom: _selectedSighting != null ? 230 : 20,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Кнопка скрытия/показа аватара игрока
                SizedBox(
                  width: 44,
                  height: 44,
                  child: FloatingActionButton(
                    heroTag: 'map_toggle_avatar',
                    onPressed: () {
                      setState(() {
                        _showPlayerAvatar = !_showPlayerAvatar;
                      });
                    },
                    backgroundColor: AppColors.surface.withOpacity(0.9),
                    foregroundColor: _showPlayerAvatar ? AppColors.accent : AppColors.textSecondary,
                    shape: const CircleBorder(),
                    child: Icon(
                      _showPlayerAvatar ? Icons.visibility : Icons.visibility_off,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Кнопка центрирования по GPS
                FloatingActionButton(
                  heroTag: 'map_gps_center',
                  onPressed: _centerMapByGps,
                  backgroundColor: AppColors.surface.withOpacity(0.9),
                  foregroundColor: AppColors.accent,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),

          // Интерактивная HUD-карточка животного внизу экрана
          if (_selectedSighting != null)
            Positioned(
              bottom: 20,
              left: 16,
              right: 16,
              child: _buildSightingCard(_selectedSighting!),
            ),
        ],
      ),
    );
  }

  Widget _buildLureIndicator({
    required IconData icon,
    required Color color,
    required int count,
    required int maxCount,
    required String label,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface.withOpacity(0.9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.textSecondary.withOpacity(0.2),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  '$count / $maxCount',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, int value, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 50,
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
              fontFamily: 'monospace',
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value / 100,
              backgroundColor: Colors.white.withOpacity(0.1),
              color: color,
              minHeight: 6,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildSightingCard(_HomeScreenSighting sighting) {
    final rarityColor = _getRarityColor(sighting.rarity);
    final currentUser = SupabaseConfig.client.auth.currentUser;
    final bool canChallenge = currentUser != null &&
        sighting.userId != currentUser.id &&
        sighting.animalType.toLowerCase() != 'bird';

    return Card(
      margin: EdgeInsets.zero,
      elevation: 10,
      shadowColor: rarityColor.withOpacity(0.2),
      child: Container(
        padding: const EdgeInsets.all(16),
        height: canChallenge ? 250 : 200,
        decoration: BoxDecoration(
          color: AppColors.surface.withOpacity(0.95),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: rarityColor.withOpacity(0.5),
            width: 1.5,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with Name (left) and spacer for buttons (right)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        sighting.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 64), // Reserve space for the top-right close & help buttons
                  ],
                ),
                const SizedBox(height: 12),
                
                // Content Row
                Expanded(
                  child: Row(
                    children: [
                      // Изображение
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: AppColors.background.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: rarityColor.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: sighting.cutoutUrl.isNotEmpty
                            ? SilhouetteGlow(
                                imageUrl: sighting.cutoutUrl,
                                glowColor: rarityColor,
                                padding: 4.0,
                              )
                            : const Icon(Icons.pets, color: AppColors.textSecondary, size: 36),
                      ),
                      const SizedBox(width: 16),
                      
                      // Детали и Статы
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Бейдж редкости
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: rarityColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: rarityColor.withOpacity(0.4), width: 1),
                              ),
                              child: Text(
                                AppLanguage.translate(sighting.rarity.toLowerCase()).toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: rarityColor,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            
                            // Подсказка (описание)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.0),
                                child: Text(
                                  sighting.description,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            
                            // Статы
                            sighting.animalType.toLowerCase() == 'bird'
                                ? _buildBirdBuffRow(sighting)
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      _buildStatRow(AppLanguage.translate('charm'), sighting.charm, Colors.pinkAccent),
                                      const SizedBox(height: 3),
                                      _buildStatRow(AppLanguage.translate('speed'), sighting.speed, Colors.cyan),
                                      const SizedBox(height: 3),
                                      _buildStatRow(AppLanguage.translate('might'), sighting.might, Colors.orangeAccent),
                                    ],
                                  ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (canChallenge) ...[
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.withOpacity(0.2),
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      minimumSize: const Size.fromHeight(40),
                    ),
                    onPressed: () => _showPetSelection(context, sighting),
                    icon: const Icon(Icons.bolt, size: 18),
                    label: Text(
                      AppLanguage.translate('challenge').toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            
            // Кнопка подробностей (знак вопроса)
            Positioned(
              top: 6,
              right: 32,
              child: PulsatingHelpIcon(
                glowColor: rarityColor,
                onTap: () {
                  final pet = Pet(
                    id: sighting.id,
                    name: sighting.name,
                    description: sighting.description,
                    traits: sighting.traits,
                    cutoutUrl: sighting.cutoutUrl,
                    rarity: sighting.rarity,
                    dbCharm: sighting.charm,
                    dbSpeed: sighting.speed,
                    dbMight: sighting.might,
                    isBird: sighting.animalType.toLowerCase() == 'bird',
                    animalType: sighting.animalType,
                    level: sighting.level,
                    experience: sighting.experience,
                    statPoints: sighting.statPoints,
                    battlesWon: sighting.battlesWon,
                    battlesLost: sighting.battlesLost,
                    defendsWon: sighting.defendsWon,
                    defendsLost: sighting.defendsLost,
                    injuredUntil: sighting.injuredUntil,
                    lastWalkTime: sighting.lastWalkTime,
                    userId: sighting.userId,
                  );
                  Navigator.push(
                    context,
                    PetDetailScreen.route(pet),
                  );
                },
              ),
            ),

            // Кнопка закрытия
            Positioned(
              top: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => setState(() => _selectedSighting = null),
                child: Icon(
                  Icons.close,
                  color: AppColors.textSecondary.withOpacity(0.7),
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBirdBuffRow(_HomeScreenSighting sighting) {
    // Вычисляем тип бонуса
    String boostType = 'MIGHT';
    IconData boostIcon = Icons.flash_on;
    Color boostColor = Colors.orangeAccent;
    
    if (sighting.speed >= sighting.might && sighting.speed >= sighting.charm) {
      boostType = 'SPEED';
      boostIcon = Icons.offline_bolt_rounded;
      boostColor = Colors.cyanAccent;
    } else if (sighting.charm >= sighting.might && sighting.charm >= sighting.speed) {
      boostType = 'CHARM';
      boostIcon = Icons.auto_awesome;
      boostColor = Colors.pinkAccent;
    }

    // Процент по редкости
    String percent = '+5%';
    final rarityLower = sighting.rarity.toLowerCase();
    if (rarityLower.contains('stray')) {
      percent = '+10%';
    } else if (rarityLower.contains('explorer')) {
      percent = '+20%';
    } else if (rarityLower.contains('aristocrat')) {
      percent = '+35%';
    } else if (rarityLower.contains('phantom')) {
      percent = '+50%';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: boostColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: boostColor.withOpacity(0.3), width: 1.2),
      ),
      child: Row(
        children: [
          Icon(boostIcon, color: boostColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppLanguage.translate('${boostType.toLowerCase()}_boost').toUpperCase()}: $percent',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: boostColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppLanguage.currentLanguage.value == 'ru'
                      ? 'Дает пассивный бонус к наземным битвам в бою.'
                      : 'Passive squad boost in ground skirmishes during battle.',
                  style: const TextStyle(
                    fontSize: 8,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showPetSelection(BuildContext context, _HomeScreenSighting opponent) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PetSelectionBottomSheet(opponent: opponent),
    );
  }

  void _showClusterDetailsModal(PetCluster cluster) {
    int cats = cluster.sightings.where((s) => s.animalType == 'cat').length;
    int dogs = cluster.sightings.where((s) => s.animalType == 'dog').length;
    int birds = cluster.sightings.where((s) => s.animalType == 'bird').length;
    int total = cluster.sightings.length;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: AppColors.accent.withOpacity(0.3), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.6),
                blurRadius: 16,
                spreadRadius: 4,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.radar, color: AppColors.accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLanguage.translate('sector_recon'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            AppLanguage.translate('pets_cluster_desc'),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$total',
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 16),

              // Breakdown cards row
              Row(
                children: [
                  Expanded(child: _buildClusterStatCard('🐱 ${AppLanguage.translate('cats')}', cats, const Color(0xFFFF9F43))),
                  const SizedBox(width: 8),
                  Expanded(child: _buildClusterStatCard('🐶 ${AppLanguage.translate('dogs')}', dogs, const Color(0xFF54A0FF))),
                  const SizedBox(width: 8),
                  Expanded(child: _buildClusterStatCard('🐦 ${AppLanguage.translate('birds')}', birds, const Color(0xFF2ED573))),
                ],
              ),
              const SizedBox(height: 16),

              // Hint info banner
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withOpacity(0.3), width: 1),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⚔️', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppLanguage.translate('battle_recon_hint'),
                        style: TextStyle(
                          color: Colors.amber.shade200,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Actions
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _mapController?.moveCamera(
                      center: Geographic(lon: cluster.lon, lat: cluster.lat),
                      zoom: 16.0,
                    );
                  },
                  icon: const Icon(Icons.center_focus_strong, size: 20),
                  label: Text(
                    AppLanguage.translate('focus_camera'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildClusterStatCard(String title, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class LocalSector {
  final int q;
  final int r;
  final double centerLat;
  final double centerLon;
  final Map<String, int> userPetCounts; // userId -> count
  
  LocalSector({
    required this.q,
    required this.r,
    required this.centerLat,
    required this.centerLon,
    required this.userPetCounts,
  });
  
  String? getOwnerId() {
    if (userPetCounts.isEmpty) return null;
    var sorted = userPetCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;
    if (top.value <= 3) return null;
    if (sorted.length > 1 && sorted[1].value == top.value) return null; // Tie
    return top.key;
  }
  
  bool isContested() {
    if (userPetCounts.isEmpty) return false;
    var sorted = userPetCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;
    if (top.value <= 3) return false;
    if (sorted.length > 1 && sorted[1].value == top.value) return true;
    return false;
  }
}

class PetCluster {
  double lat;
  double lon;
  final List<_HomeScreenSighting> sightings;
  
  PetCluster({required this.lat, required this.lon, required this.sightings});
}

class ClusterDoughnutPainter extends CustomPainter {
  final int cats;
  final int dogs;
  final int birds;
  
  ClusterDoughnutPainter({required this.cats, required this.dogs, required this.birds});
  
  @override
  void paint(Canvas canvas, Size size) {
    final double total = (cats + dogs + birds).toDouble();
    if (total == 0) return;
    
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;
      
    final double radius = size.width / 2 - 2;
    final Rect rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: radius);
    
    double startAngle = -math.pi / 2;
    
    // Cats (orange)
    if (cats > 0) {
      paint.color = const Color(0xFFFF9F43);
      final double sweepAngle = 2 * math.pi * (cats / total);
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
    
    // Dogs (blue)
    if (dogs > 0) {
      paint.color = const Color(0xFF54A0FF);
      final double sweepAngle = 2 * math.pi * (dogs / total);
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
    
    // Birds (green)
    if (birds > 0) {
      paint.color = const Color(0xFF2ED573);
      final double sweepAngle = 2 * math.pi * (birds / total);
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant ClusterDoughnutPainter oldDelegate) {
    return oldDelegate.cats != cats || oldDelegate.dogs != dogs || oldDelegate.birds != birds;
  }
}

class LureStatusDialog extends StatefulWidget {
  final int meatLures;
  final int grainLures;
  final DateTime? lastLureUseTime;

  const LureStatusDialog({
    super.key,
    required this.meatLures,
    required this.grainLures,
    required this.lastLureUseTime,
  });

  @override
  State<LureStatusDialog> createState() => _LureStatusDialogState();
}

class _LureStatusDialogState extends State<LureStatusDialog> {
  late Timer _timer;
  late ValueNotifier<Duration> _timeRemainingNotifier;
  late int _currentMeatLures;

  @override
  void initState() {
    super.initState();
    _currentMeatLures = widget.meatLures;
    _timeRemainingNotifier = ValueNotifier<Duration>(_calculateTimeRemaining());
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      
      final now = DateTime.now();
      if (_currentMeatLures < 3 && widget.lastLureUseTime != null) {
        final diff = now.difference(widget.lastLureUseTime!);
        final luresGained = diff.inHours ~/ 12;
        if (luresGained > 0) {
          final newCount = (widget.meatLures + luresGained).clamp(0, 3);
          if (newCount != _currentMeatLures) {
            setState(() {
              _currentMeatLures = newCount;
            });
          }
        }
      }
      _timeRemainingNotifier.value = _calculateTimeRemaining();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _timeRemainingNotifier.dispose();
    super.dispose();
  }

  Duration _calculateTimeRemaining() {
    if (_currentMeatLures >= 3 || widget.lastLureUseTime == null) {
      return Duration.zero;
    }
    final nextRechargeTime = widget.lastLureUseTime!.add(const Duration(hours: 12));
    final diff = nextRechargeTime.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isRu = AppLanguage.currentLanguage.value == 'ru';
    
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface.withOpacity(0.95),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AppColors.textSecondary.withOpacity(0.15),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isRu ? 'Состояние приманок' : 'Lure Status',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              
              // Meat Lures Row
              _buildLureRow(
                title: isRu ? 'Мясное лакомство' : 'Meat Treat',
                icon: Icons.cookie,
                iconColor: Colors.orangeAccent,
                countText: '$_currentMeatLures / 3',
                subtitle: _currentMeatLures >= 3
                    ? (isRu ? 'Полностью восстановлено' : 'Fully charged')
                    : null,
                child: _currentMeatLures >= 3
                    ? null
                    : ValueListenableBuilder<Duration>(
                        valueListenable: _timeRemainingNotifier,
                        builder: (context, duration, _) {
                          return Text(
                            isRu 
                                ? 'Восстановление через: ${_formatDuration(duration)}'
                                : 'Next recharge in: ${_formatDuration(duration)}',
                            style: TextStyle(
                              color: AppColors.textSecondary.withOpacity(0.8),
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                          );
                        },
                      ),
              ),
              
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16.0),
                child: Divider(color: Colors.white10),
              ),
              
              // Grain Lures Row
              _buildLureRow(
                title: isRu ? 'Зерновая смесь' : 'Grain Mix',
                icon: Icons.grain,
                iconColor: Colors.lightGreen,
                countText: '${widget.grainLures} / 1',
                subtitle: isRu 
                    ? 'Максимум: 1. Выдается бесплатно за 2-й уровень игрока.' 
                    : 'Maximum: 1. Awarded for player level 2.',
              ),
              
              const SizedBox(height: 24),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    isRu ? 'Закрыть' : 'Close',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLureRow({
    required String title,
    required IconData icon,
    required Color iconColor,
    required String countText,
    String? subtitle,
    Widget? child,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    countText,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              if (child != null) ...[
                const SizedBox(height: 4),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}



