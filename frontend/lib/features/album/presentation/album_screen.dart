import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/features/album/presentation/widgets/flip_card_widget.dart';
import 'package:game_catch/core/utils/hex_utils.dart';
import 'package:game_catch/features/home/home_screen.dart';
import 'package:game_catch/features/map/presentation/map_screen.dart';
import 'package:maplibre/maplibre.dart' show Geographic;
import 'package:game_catch/core/widgets/top_bar_header.dart';

class AlbumScreen extends StatefulWidget {
  final bool isActive;
  const AlbumScreen({super.key, this.isActive = false});

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _CardModel {
  final String id;
  final String animalType;
  final String rarity;
  final String name;
  final String description;
  final List<String> traits;
  final String cutoutUrl;
  final int? dbCharm;
  final int? dbSpeed;
  final int? dbMight;
  final DateTime? injuredUntil;
  final DateTime? lastWalkTime;
  final int level;
  final int experience;
  final int statPoints;
  final int battlesWon;
  final int battlesLost;
  final int defendsWon;
  final int defendsLost;

  _CardModel({
    required this.id,
    required this.animalType,
    required this.rarity,
    required this.name,
    required this.description,
    required this.traits,
    required this.cutoutUrl,
    this.dbCharm,
    this.dbSpeed,
    this.dbMight,
    this.injuredUntil,
    this.lastWalkTime,
    this.level = 1,
    this.experience = 0,
    this.statPoints = 0,
    this.battlesWon = 0,
    this.battlesLost = 0,
    this.defendsWon = 0,
    this.defendsLost = 0,
  });

  int get charm {
    if (dbCharm != null) return dbCharm!;
    final int hash = id.hashCode;
    return (hash % 40) + 60;
  }

  int get speed {
    if (dbSpeed != null) return dbSpeed!;
    final int hash = id.hashCode;
    return ((hash >> 2) % 50) + 50;
  }

  int get might {
    if (dbMight != null) return dbMight!;
    final int hash = id.hashCode;
    return ((hash >> 4) % 45) + 55;
  }

  bool get isInjured => injuredUntil != null && injuredUntil!.toUtc().isAfter(DateTime.now().toUtc());
}

class _SectorModel {
  final int q;
  final int r;
  final double centerLat;
  final double centerLon;
  final int topPetCount;
  final int competitorPetCount;
  final int totalPets;
  final DateTime? lastClaimTime;

  _SectorModel({
    required this.q,
    required this.r,
    required this.centerLat,
    required this.centerLon,
    required this.topPetCount,
    required this.competitorPetCount,
    required this.totalPets,
    this.lastClaimTime,
  });
}

class _AlbumScreenState extends State<AlbumScreen> {
  List<_CardModel> _cards = [];
  List<_SectorModel> _sectors = [];
  bool _isLoading = true;
  bool _isSectorsLoading = true;
  bool _isClaimingReward = false;
  String? _lastLoadedLanguage;
  String _selectedCategory = 'all';
  DateTime? _lastSectorRewardClaim;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    TopBarHeader.refreshTrigger.addListener(_loadPropertyData);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    TopBarHeader.refreshTrigger.removeListener(_loadPropertyData);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadPropertyData();
  }

  @override
  void didUpdateWidget(covariant AlbumScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadPropertyData();
    }
  }

  void _loadPropertyData() {
    _loadUserCards();
    _loadSectorsData();
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {});
    });
  }

  Future<void> _loadSectorsData() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isSectorsLoading = false);
      return;
    }
    
    try {
      final response = await SupabaseConfig.client
          .from('v_sectors')
          .select()
          .eq('top_user_id', user.id)
          .gt('top_pet_count', 3)
          .eq('is_tie', false);
          
      final List<dynamic> data = response as List<dynamic>;

      // Fetch sector claims for this user
      final claimsResponse = await SupabaseConfig.client
          .from('sector_claims')
          .select('q, r, last_claim_time')
          .eq('user_id', user.id);

      final List<dynamic> claimsData = claimsResponse as List<dynamic>? ?? [];
      final Map<String, DateTime> claimsMap = {};
      for (final claim in claimsData) {
        final cq = claim['q'] as int;
        final cr = claim['r'] as int;
        final cTimeStr = claim['last_claim_time'] as String?;
        if (cTimeStr != null) {
          claimsMap['$cq,$cr'] = DateTime.parse(cTimeStr).toLocal();
        }
      }

      final List<_SectorModel> loadedSectors = [];
      for (final item in data) {
        final sq = item['q'] as int;
        final sr = item['r'] as int;
        loadedSectors.add(_SectorModel(
          q: sq,
          r: sr,
          centerLat: (item['center_lat'] as num).toDouble(),
          centerLon: (item['center_lon'] as num).toDouble(),
          topPetCount: item['top_pet_count'] as int,
          competitorPetCount: item['competitor_pet_count'] as int,
          totalPets: item['total_pets'] as int,
          lastClaimTime: claimsMap['$sq,$sr'],
        ));
      }
      
      if (mounted) {
        setState(() {
          _sectors = loadedSectors;
          _startCountdownTimer();
        });
      }
    } catch (e) {
      debugPrint("Failed to fetch captured sectors: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isSectorsLoading = false;
        });
      }
    }
  }

  Future<void> _claimSingleSectorReward(_SectorModel sector) async {
    if (_isClaimingReward) return;
    setState(() => _isClaimingReward = true);
    
    try {
      final response = await SupabaseConfig.client.rpc(
        'claim_single_sector_reward',
        params: {'p_q': sector.q, 'p_r': sector.r},
      );
      final bool success = response['success'] as bool? ?? false;
      final int coinsGained = response['coins_gained'] as int? ?? 0;
      final int xpGained = response['xp_gained'] as int? ?? 0;
      final String message = response['message'] as String? ?? '';
      
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              success ? AppLanguage.translate('income_claimed') : 'INFO',
              style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
            ),
            content: Text(
              success 
                  ? (AppLanguage.currentLanguage.value == 'ru'
                      ? 'Вы получили $coinsGained 🪙 и $xpGained ⭐ опыта!'
                      : 'You received $coinsGained 🪙 and $xpGained ⭐ XP!')
                  : message,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _loadPropertyData();
                },
                child: const Text('OK', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('Failed to claim rewards: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to claim rewards: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isClaimingReward = false);
      }
    }
  }

  Future<void> _loadUserCards() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    // Определяем язык: сначала проверяем метаданные пользователя, затем локаль девайса
    final String? userLang = user.userMetadata?['language'] as String?;
    final String deviceLang = Localizations.localeOf(context).languageCode;
    final String currentLang = userLang ?? deviceLang;
    final Set<String> supportedLangs = {'en', 'ru', 'fr', 'de', 'es'};
    final String queryLang = supportedLangs.contains(currentLang) ? currentLang : 'en';

    try {
      // Запрашиваем прогулки для расчета времени отдыха
      final walksResponse = await SupabaseConfig.client
          .from('walks')
          .select('pet_id, start_time')
          .eq('user_id', user.id)
          .order('start_time', ascending: false);

      final Map<String, DateTime> petLastWalkMap = {};
      if (walksResponse != null) {
        for (final walk in walksResponse as List<dynamic>) {
          final pId = walk['pet_id']?.toString();
          final sTime = walk['start_time'] != null ? DateTime.tryParse(walk['start_time']) : null;
          if (pId != null && sTime != null && !petLastWalkMap.containsKey(pId)) {
            petLastWalkMap[pId] = sTime;
          }
        }
      }

      // Запрашиваем карточки + их джоин-переводы из БД
      final response = await SupabaseConfig.client
          .from('caught_animals')
          .select('''
            id, animal_type, rarity, cutout_photo_url, injured_until,
            might, speed, charm, level, experience, stat_points,
            battles_won, battles_lost, defends_won, defends_lost,
            caught_animal_translations (
              name, description, personality_traits
            )
          ''')
          .eq('user_id', user.id)
          .eq('caught_animal_translations.language_code', queryLang);

      final List<dynamic> data = response as List<dynamic>;

      final List<_CardModel> loadedCards = [];
      for (final item in data) {
        final translations = item['caught_animal_translations'] as List<dynamic>?;
        if (translations == null || translations.isEmpty) continue;
        
        final trans = translations.first;
        final traitsData = trans['personality_traits'] as Map<String, dynamic>?;
        final List<dynamic> traitsList = traitsData?['traits'] ?? [];
        
        final DateTime? injuredUntil = item['injured_until'] != null ? DateTime.parse(item['injured_until']) : null;
        final DateTime? lastWalkTime = petLastWalkMap[item['id']?.toString()];
        
        loadedCards.add(
          _CardModel(
            id: item['id'],
            animalType: item['animal_type'],
            rarity: item['rarity'],
            cutoutUrl: item['cutout_photo_url'],
            name: trans['name'],
            description: trans['description'],
            traits: traitsList.map((e) => e.toString()).toList(),
            dbCharm: item['charm'] as int?,
            dbSpeed: item['speed'] as int?,
            dbMight: item['might'] as int?,
            injuredUntil: injuredUntil,
            lastWalkTime: lastWalkTime,
            level: item['level'] ?? 1,
            experience: item['experience'] ?? 0,
            statPoints: item['stat_points'] ?? 0,
            battlesWon: item['battles_won'] ?? 0,
            battlesLost: item['battles_lost'] ?? 0,
            defendsWon: item['defends_won'] ?? 0,
            defendsLost: item['defends_lost'] ?? 0,
          ),
        );
      }

      if (mounted) {
        setState(() {
          _cards = loadedCards;
        });
      }
    } catch (e) {
      debugPrint("Failed to fetch Album cards: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _getRarityColor(String rarity) {
    switch (rarity.toLowerCase()) {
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

  @override
  Widget build(BuildContext context) {
    // Реактивная перезагрузка данных при смене языка в настройках
    final String? metadataLang = Supabase.instance.client.auth.currentUser?.userMetadata?['language'] as String?;
    if (metadataLang != _lastLoadedLanguage) {
      _lastLoadedLanguage = metadataLang;
      Future.microtask(() => _loadPropertyData());
    }

    final filteredCards = _cards.where((card) {
      if (_selectedCategory == 'all') return true;
      return card.animalType.toLowerCase() == _selectedCategory;
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 0,
          bottom: TabBar(
            indicatorColor: AppColors.accent,
            labelColor: AppColors.accent,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 13),
            tabs: [
              Tab(text: AppLanguage.translate('animals').toUpperCase()),
              Tab(text: AppLanguage.translate('sectors').toUpperCase()),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Animals
            _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
                : Column(
                    children: [
                      const SizedBox(height: 16),
                      _buildCategorySelector(),
                      const SizedBox(height: 8),
                      Expanded(
                        child: filteredCards.isEmpty
                            ? _buildEmptyState()
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                child: GridView.builder(
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: 0.70,
                                  ),
                                  itemCount: filteredCards.length,
                                  itemBuilder: (context, index) {
                                    final card = filteredCards[index];
                                    final isInjured = card.isInjured;
                                    final cardWidget = FlipCardWidget(
                                      id: card.id,
                                      animalType: card.animalType,
                                      name: card.name,
                                      description: card.description,
                                      traits: card.traits,
                                      cutoutUrl: card.cutoutUrl,
                                      rarityColor: _getRarityColor(card.rarity),
                                      rarityLabel: card.rarity,
                                      charm: card.charm,
                                      speed: card.speed,
                                      might: card.might,
                                      isBird: card.animalType.toLowerCase() == 'bird',
                                      level: card.level,
                                      experience: card.experience,
                                      statPoints: card.statPoints,
                                      battlesWon: card.battlesWon,
                                      battlesLost: card.battlesLost,
                                      defendsWon: card.defendsWon,
                                      defendsLost: card.defendsLost,
                                      lastWalkTime: card.lastWalkTime,
                                    );

                                    if (!isInjured) return cardWidget;

                                    return Stack(
                                      children: [
                                        Opacity(
                                          opacity: 0.5,
                                          child: cardWidget,
                                        ),
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: Colors.black.withOpacity(0.4),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Center(
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.healing_rounded, color: Colors.redAccent, size: 28),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      AppLanguage.translate('injured').toUpperCase(),
                                                      style: const TextStyle(
                                                        fontFamily: 'monospace',
                                                        color: Colors.redAccent,
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    _BuildInjuredCountdown(injuredUntil: card.injuredUntil!),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
            
            // Tab 2: Sectors
            _buildSectorsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildSectorsTab() {
    if (_isSectorsLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent));
    }

    final now = DateTime.now();
    bool canClaim = true;
    String countdownStr = '';
    if (_lastSectorRewardClaim != null) {
      final nextClaimTime = _lastSectorRewardClaim!.add(const Duration(hours: 24));
      final diff = nextClaimTime.difference(now);
      if (!diff.isNegative) {
        canClaim = false;
        final hours = diff.inHours.toString().padLeft(2, '0');
        final minutes = (diff.inMinutes % 60).toString().padLeft(2, '0');
        final seconds = (diff.inSeconds % 60).toString().padLeft(2, '0');
        countdownStr = '$hours:$minutes:$seconds';
      }
    }
    
    return Column(
      children: [
        if (_sectors.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Card(
              margin: EdgeInsets.zero,
              color: AppColors.surface,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: AppColors.accent.withOpacity(0.3), width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLanguage.translate('income_rate').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        fontFamily: 'monospace',
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.monetization_on, color: Colors.amber, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '+${_sectors.length * 10}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.star, color: Colors.purpleAccent, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '+${_sectors.length * 15}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          
        Expanded(
          child: _sectors.isEmpty
              ? _buildEmptySectorsState()
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  itemCount: _sectors.length,
                  itemBuilder: (context, index) {
                    final sector = _sectors[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12.0),
                      color: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: Colors.green.withOpacity(0.3), width: 1),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.grid_goldenratio, color: Colors.green, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Сектор Q: ${sector.q}, R: ${sector.r}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    '🦊 ВЛАДЕЛЕЦ',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Координаты центра: Lat: ${sector.centerLat.toStringAsFixed(4)}, Lon: ${sector.centerLon.toStringAsFixed(4)}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildSectorStatCol(
                                  label: AppLanguage.translate('your_pets'),
                                  value: '${sector.topPetCount}',
                                  icon: Icons.pets,
                                  iconColor: Colors.green,
                                ),
                                _buildSectorStatCol(
                                  label: AppLanguage.translate('competitor_pets'),
                                  value: '${sector.competitorPetCount}',
                                  icon: Icons.flash_on,
                                  iconColor: Colors.redAccent,
                                ),
                                _buildSectorStatCol(
                                  label: 'СУТОЧНЫЙ ДОХОД',
                                  value: '+10 🪙 / +15⭐',
                                  icon: Icons.monetization_on,
                                  iconColor: Colors.amber,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            (() {
                              final now = DateTime.now();
                              bool canClaim = true;
                              String countdownStr = '';
                              if (sector.lastClaimTime != null) {
                                final nextClaimTime = sector.lastClaimTime!.add(const Duration(hours: 24));
                                final diff = nextClaimTime.difference(now);
                                if (!diff.isNegative) {
                                  canClaim = false;
                                  final hours = diff.inHours.toString().padLeft(2, '0');
                                  final minutes = (diff.inMinutes % 60).toString().padLeft(2, '0');
                                  final seconds = (diff.inSeconds % 60).toString().padLeft(2, '0');
                                  countdownStr = '$hours:$minutes:$seconds';
                                }
                              }

                              return Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.surfaceLight,
                                        foregroundColor: AppColors.textPrimary,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        minimumSize: const Size.fromHeight(36),
                                      ),
                                      onPressed: () {
                                        MapScreen.mapCenterTrigger.value = Geographic(lon: sector.centerLon, lat: sector.centerLat);
                                        HomeScreen.selectedIndexNotifier.value = 3;
                                      },
                                      icon: const Icon(Icons.map, size: 14),
                                      label: Text(
                                        AppLanguage.translate('show_on_map').toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'monospace',
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: canClaim ? AppColors.accent : AppColors.surfaceLight.withOpacity(0.5),
                                        foregroundColor: canClaim ? Colors.white : AppColors.textSecondary,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        minimumSize: const Size.fromHeight(36),
                                      ),
                                      onPressed: (canClaim && !_isClaimingReward) ? () => _claimSingleSectorReward(sector) : null,
                                      icon: const Icon(Icons.done_all, size: 14),
                                      label: Text(
                                        canClaim
                                            ? (AppLanguage.currentLanguage.value == 'ru' ? 'СОБРАТЬ' : 'CLAIM')
                                            : countdownStr,
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'monospace',
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }()),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSectorStatCol({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(icon, color: iconColor, size: 14),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptySectorsState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.grid_goldenratio,
              color: AppColors.textSecondary.withOpacity(0.5),
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              AppLanguage.translate('no_sectors_title').toUpperCase(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLanguage.translate('no_sectors_desc'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.menu_book_outlined,
              color: AppColors.textSecondary.withOpacity(0.5),
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              AppLanguage.translate('field_journal').toUpperCase(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLanguage.translate('no_cards_found'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySelector() {
    final categories = ['all', 'cat', 'dog', 'bird'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: categories.map((category) {
          final isSelected = _selectedCategory == category;
          final String labelKey = category == 'all' 
              ? 'all' 
              : (category == 'cat' 
                  ? 'cats' 
                  : (category == 'dog' ? 'dogs' : 'birds'));
          final label = AppLanguage.translate(labelKey);
          
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedCategory = category;
                });
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? AppColors.accent.withOpacity(0.2) 
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppColors.accent : AppColors.textSecondary.withOpacity(0.1),
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? AppColors.accent : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _BuildInjuredCountdown extends StatefulWidget {
  final DateTime injuredUntil;
  const _BuildInjuredCountdown({required this.injuredUntil});

  @override
  State<_BuildInjuredCountdown> createState() => _BuildInjuredCountdownState();
}

class _BuildInjuredCountdownState extends State<_BuildInjuredCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.injuredUntil.toUtc().difference(DateTime.now().toUtc());
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _remaining = widget.injuredUntil.toUtc().difference(DateTime.now().toUtc());
        if (_remaining.isNegative) {
          _timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining.isNegative) {
      return const SizedBox.shrink();
    }
    final int hours = _remaining.inHours;
    final int minutes = _remaining.inMinutes.remainder(60);
    final int seconds = _remaining.inSeconds.remainder(60);
    
    final String hStr = hours.toString().padLeft(2, '0');
    final String mStr = minutes.toString().padLeft(2, '0');
    final String sStr = seconds.toString().padLeft(2, '0');

    return Text(
      '$hStr:$mStr:$sStr',
      style: const TextStyle(
        fontFamily: 'monospace',
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}
