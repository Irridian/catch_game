import 'dart:async';
import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/silhouette_glow.dart';
import 'package:game_catch/features/map/presentation/screens/battle_screen.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';

// Import opponent format from MapScreen
// opponent type mapping
class _OpponentPetData {
  final String id;
  final String animalType;
  final String rarity;
  final String cutoutUrl;
  final String name;
  final int charm;
  final int speed;
  final int might;

  _OpponentPetData({
    required this.id,
    required this.animalType,
    required this.rarity,
    required this.cutoutUrl,
    required this.name,
    required this.charm,
    required this.speed,
    required this.might,
  });
}

class PetSelectionBottomSheet extends StatefulWidget {
  final dynamic opponent; // MapScreen sighting representation

  const PetSelectionBottomSheet({super.key, required this.opponent});

  @override
  State<PetSelectionBottomSheet> createState() => _PetSelectionBottomSheetState();
}

class _PetSelectionBottomSheetState extends State<PetSelectionBottomSheet> {
  List<Pet> _myPets = [];
  Pet? _activeBird;
  Pet? _selectedPet;
  bool _isLoading = true;
  int _battlesFoughtToday = 0;
  int _maxBattlesLimit = 3;

  @override
  void initState() {
    super.initState();
    _loadFighters();
  }

  Future<void> _loadFighters() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // 0. Load battles limit info
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('battles_fought_today, max_battles_limit, last_battle_reset_time')
          .eq('id', user.id)
          .single();

      int battlesFought = profile['battles_fought_today'] ?? 0;
      int maxBattles = profile['max_battles_limit'] ?? 3;

      // Check daily reset
      final lastResetStr = profile['last_battle_reset_time'] as String?;
      final now = DateTime.now();
      if (lastResetStr != null) {
        final lastReset = DateTime.parse(lastResetStr).toLocal();
        final localNow = now.toLocal();
        if (lastReset.year != localNow.year ||
            lastReset.month != localNow.month ||
            lastReset.day != localNow.day) {
          await SupabaseConfig.client
              .from('profiles')
              .update({
                'battles_fought_today': 0,
                'last_battle_reset_time': now.toUtc().toIso8601String(),
              })
              .eq('id', user.id);
          battlesFought = 0;
        }
      }

      if (mounted) {
        setState(() {
          _battlesFoughtToday = battlesFought;
          _maxBattlesLimit = maxBattles;
        });
      }

      // 0.5 Load pet last walks
      final Map<String, DateTime> petLastWalkMap = {};
      try {
        final walksResponse = await SupabaseConfig.client
            .from('walks')
            .select('pet_id, start_time')
            .eq('user_id', user.id)
            .order('start_time', ascending: false);

        for (final walk in walksResponse as List<dynamic>) {
          final pId = walk['pet_id']?.toString();
          final sTimeStr = walk['start_time'] as String?;
          final sTime = sTimeStr != null ? DateTime.tryParse(sTimeStr) : null;
          if (pId != null && sTime != null && !petLastWalkMap.containsKey(pId)) {
            petLastWalkMap[pId] = sTime;
          }
        }
      } catch (e) {
        debugPrint('[PetSelectionBottomSheet] Error loading walks: $e');
      }

      // 1. Load active bird companion
      final birdResponse = await SupabaseConfig.client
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
          .eq('animal_type', 'bird')
          .limit(1);

      if (birdResponse.isNotEmpty) {
        final item = birdResponse.first;
        final translations = item['caught_animal_translations'] as List;
        final name = translations.isNotEmpty ? translations.first['name'] ?? 'Bird' : 'Bird';
        
        _activeBird = Pet(
          id: item['id'],
          animalType: item['animal_type'],
          rarity: item['rarity'],
          cutoutUrl: item['cutout_photo_url'] ?? '',
          name: name,
          description: '',
          traits: [],
          dbCharm: item['charm'] as int?,
          dbSpeed: item['speed'] as int?,
          dbMight: item['might'] as int?,
          isBird: true,
          injuredUntil: item['injured_until'] != null ? DateTime.parse(item['injured_until']) : null,
          lastWalkTime: petLastWalkMap[item['id']?.toString()],
          level: item['level'] ?? 1,
          experience: item['experience'] ?? 0,
          statPoints: item['stat_points'] ?? 0,
          battlesWon: item['battles_won'] ?? 0,
          battlesLost: item['battles_lost'] ?? 0,
          defendsWon: item['defends_won'] ?? 0,
          defendsLost: item['defends_lost'] ?? 0,
        );
      }

      // 2. Load cats and dogs
      final petsResponse = await SupabaseConfig.client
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
          .inFilter('animal_type', ['cat', 'dog']);

      final List<dynamic> data = petsResponse;
      _myPets = [];
      for (final item in data) {
        final translations = item['caught_animal_translations'] as List<dynamic>?;
        final String name = (translations != null && translations.isNotEmpty) 
            ? translations.first['name'] ?? 'Pet' 
            : 'Pet';
        
        _myPets.add(
          Pet(
            id: item['id'],
            animalType: item['animal_type'],
            rarity: item['rarity'],
            cutoutUrl: item['cutout_photo_url'] ?? '',
            name: name,
            description: '',
            traits: [],
            dbCharm: item['charm'] as int?,
            dbSpeed: item['speed'] as int?,
            dbMight: item['might'] as int?,
            isBird: false,
            injuredUntil: item['injured_until'] != null ? DateTime.parse(item['injured_until']) : null,
            lastWalkTime: petLastWalkMap[item['id']?.toString()],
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
    } catch (e) {
      debugPrint('[PetSelectionBottomSheet] Error loading fighters: $e');
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
        // Pre-select first non-injured pet if available
        final available = _myPets.where((p) => !p.isInjured).toList();
        if (available.isNotEmpty) {
          _selectedPet = available.first;
        }
      });
    }
  }

  // Calculate boost based on active bird rarity
  double _getBirdBoostMultiplier() {
    if (_activeBird == null) return 0.0;
    final r = _activeBird!.rarity.toLowerCase();
    if (r.contains('stray')) return 0.10;
    if (r.contains('explorer')) return 0.20;
    if (r.contains('aristocrat')) return 0.35;
    if (r.contains('phantom')) return 0.50;
    return 0.05; // Foundling
  }

  String _getBirdBoostType() {
    if (_activeBird == null) return '';
    final b = _activeBird!;
    if (b.speed >= b.might && b.speed >= b.charm) return 'SPEED';
    if (b.charm >= b.might && b.charm >= b.speed) return 'CHARM';
    return 'MIGHT';
  }

  @override
  Widget build(BuildContext context) {
    // Map opponent fields
    final opponent = _OpponentPetData(
      id: widget.opponent.id,
      animalType: widget.opponent.animalType,
      rarity: widget.opponent.rarity,
      cutoutUrl: widget.opponent.cutoutUrl,
      name: widget.opponent.name,
      charm: widget.opponent.charm,
      speed: widget.opponent.speed,
      might: widget.opponent.might,
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.9,
      minChildSize: 0.5,
      builder: (context, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 20,
                offset: Offset(0, -5),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.textSecondary.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppLanguage.translate('choose_fighter').toUpperCase() == 'CHOOSE_FIGHTER'
                        ? (AppLanguage.currentLanguage.value == 'ru' ? 'ВЫБЕРИТЕ БОЙЦА' : 'CHOOSE FIGHTER')
                        : AppLanguage.translate('choose_fighter').toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(color: AppColors.surfaceLight),
              
              if (_isLoading)
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.accent),
                  ),
                )
              else if (_myPets.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      AppLanguage.translate('no_cards_found'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    controller: controller,
                    children: [
                      // Active companion boost banner (if any)
                      if (_activeBird != null) ...[
                        _buildBirdCompanionBanner(),
                        const SizedBox(height: 16),
                      ],
                      
                      // Opponent summary header
                      _buildOpponentSummary(opponent),
                      const SizedBox(height: 20),

                      // Selection list title
                      Text(
                        (AppLanguage.currentLanguage.value == 'ru' ? 'ВАШ ОТРЯД' : 'YOUR SQUAD') + ' (${_myPets.length})',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Horizontal/vertical fighters list
                      Container(
                        height: 110,
                        margin: const EdgeInsets.only(bottom: 24),
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _myPets.length,
                          itemBuilder: (context, index) {
                            final pet = _myPets[index];
                            final isSelected = _selectedPet?.id == pet.id;
                            final isInjured = pet.isInjured;
                            
                            return GestureDetector(
                              onTap: isInjured ? null : () => setState(() => _selectedPet = pet),
                              child: Container(
                                width: 90,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  color: isSelected 
                                      ? AppColors.accent.withOpacity(0.15) 
                                      : AppColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected 
                                        ? AppColors.accent 
                                        : AppColors.textSecondary.withOpacity(0.1),
                                    width: isSelected ? 2.0 : 1.0,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    Opacity(
                                      opacity: isInjured ? 0.4 : 1.0,
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: 48,
                                            height: 48,
                                            child: SilhouetteGlow(
                                              imageUrl: pet.cutoutUrl,
                                              glowColor: isSelected ? AppColors.accent : Colors.white24,
                                              padding: 2.0,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                            child: Text(
                                              pet.name,
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isInjured)
                                      Positioned.fill(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.black45,
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          child: Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.healing, color: Colors.redAccent, size: 16),
                                                const SizedBox(height: 2),
                                                Text(
                                                  AppLanguage.translate('injured').toUpperCase(),
                                                  style: const TextStyle(
                                                    color: Colors.redAccent,
                                                    fontSize: 8,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      
                      // Stat comparison & selection confirmation
                      if (_selectedPet != null) ...[
                        _buildStatComparison(_selectedPet!, opponent),
                        const SizedBox(height: 16),

                        // Limit reached Warning Banner
                        if (_battlesFoughtToday >= _maxBattlesLimit) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    AppLanguage.currentLanguage.value == 'ru'
                                        ? 'Достигнут ежедневный лимит битв! Попробуйте завтра.'
                                        : 'Daily battles limit reached! Try again tomorrow.',
                                    style: const TextStyle(
                                      color: Colors.redAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: _battlesFoughtToday >= _maxBattlesLimit
                              ? null
                              : () async {
                                  final navigator = Navigator.of(context);
                                  // 1. Increment battles_fought_today in Database
                                  try {
                                    final user = SupabaseConfig.client.auth.currentUser;
                                    if (user != null) {
                                      await SupabaseConfig.client
                                          .from('profiles')
                                          .update({
                                            'battles_fought_today': _battlesFoughtToday + 1,
                                          })
                                          .eq('id', user.id);
                                    }
                                  } catch (e) {
                                    debugPrint('[PetSelectionBottomSheet] Failed to increment battles: $e');
                                  }

                                  // 2. Trigger header refresh
                                  TopBarHeader.refreshTrigger.value++;

                                  navigator.pop(); // Close selection sheet
                                  navigator.push(
                                    BattleScreen.route(
                                      playerPet: _selectedPet!,
                                      opponentPet: Pet(
                                        id: opponent.id,
                                        animalType: opponent.animalType,
                                        rarity: opponent.rarity,
                                        cutoutUrl: opponent.cutoutUrl,
                                        name: opponent.name,
                                        description: '',
                                        traits: [],
                                        dbCharm: opponent.charm,
                                        dbSpeed: opponent.speed,
                                        dbMight: opponent.might,
                                        isBird: false,
                                      ),
                                      activeBird: _activeBird,
                                    ),
                                  );
                                },
                          icon: const Icon(Icons.flash_on),
                          label: Text(
                            AppLanguage.currentLanguage.value == 'ru' ? 'НАЧАТЬ БОЙ' : 'START BATTLE',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBirdCompanionBanner() {
    final double mult = _getBirdBoostMultiplier();
    final String type = _getBirdBoostType();
    final int percent = (mult * 100).toInt();

    final Color boostColor = type == 'MIGHT'
        ? Colors.orangeAccent
        : (type == 'SPEED' ? Colors.cyanAccent : Colors.pinkAccent);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accent.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.air, color: AppColors.accent, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppLanguage.translate('tactical_air_support').toUpperCase()}: ${_activeBird!.name}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 2),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    children: [
                      TextSpan(
                        text: AppLanguage.currentLanguage.value == 'ru'
                            ? 'Спутник дает пассивный бонус '
                            : 'Companion grants a passive ',
                      ),
                      TextSpan(
                        text: '+$percent% ${AppLanguage.translate(type.toLowerCase()).toUpperCase()}',
                        style: TextStyle(fontWeight: FontWeight.bold, color: boostColor),
                      ),
                      TextSpan(
                        text: AppLanguage.currentLanguage.value == 'ru'
                            ? ' к урону бойца в бою.'
                            : ' combat buff to your fighter.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpponentSummary(_OpponentPetData opponent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.textSecondary.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SilhouetteGlow(
              imageUrl: opponent.cutoutUrl,
              glowColor: Colors.redAccent,
              padding: 2.0,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLanguage.currentLanguage.value == 'ru' ? 'СОПЕРНИК' : 'OPPONENT',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  opponent.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          // Short stats indicator
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('MIGHT: ${opponent.might}', style: const TextStyle(fontSize: 9, fontFamily: 'monospace', color: Colors.orangeAccent)),
              Text('SPEED: ${opponent.speed}', style: const TextStyle(fontSize: 9, fontFamily: 'monospace', color: Colors.cyanAccent)),
              Text('CHARM: ${opponent.charm}', style: const TextStyle(fontSize: 9, fontFamily: 'monospace', color: Colors.pinkAccent)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatComparison(Pet myPet, _OpponentPetData opponent) {
    // Check if bird provides a boost
    final double mult = _getBirdBoostMultiplier();
    final String type = _getBirdBoostType();

    // Stats calculations with bird boost
    int boostedMight = myPet.might;
    int boostedSpeed = myPet.speed;
    int boostedCharm = myPet.charm;

    if (mult > 0.0) {
      if (type == 'MIGHT') boostedMight = (myPet.might * (1.0 + mult)).toInt();
      if (type == 'SPEED') boostedSpeed = (myPet.speed * (1.0 + mult)).toInt();
      if (type == 'CHARM') boostedCharm = (myPet.charm * (1.0 + mult)).toInt();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accent.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLanguage.currentLanguage.value == 'ru' ? 'СРАВНЕНИЕ СТАТОВ' : 'STATS COMPARISON',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          
          _buildStatCompareRow(
            label: AppLanguage.translate('might'),
            playerVal: myPet.might,
            playerBoostVal: boostedMight,
            opponentVal: opponent.might,
            color: Colors.orangeAccent,
          ),
          const SizedBox(height: 8),
          _buildStatCompareRow(
            label: AppLanguage.translate('speed'),
            playerVal: myPet.speed,
            playerBoostVal: boostedSpeed,
            opponentVal: opponent.speed,
            color: Colors.cyanAccent,
          ),
          const SizedBox(height: 8),
          _buildStatCompareRow(
            label: AppLanguage.translate('charm'),
            playerVal: myPet.charm,
            playerBoostVal: boostedCharm,
            opponentVal: opponent.charm,
            color: Colors.pinkAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildStatCompareRow({
    required String label,
    required int playerVal,
    required int playerBoostVal,
    required int opponentVal,
    required Color color,
  }) {
    final bool isBoosted = playerBoostVal > playerVal;
    final int effectiveVal = playerBoostVal;
    
    final bool isBetter = effectiveVal > opponentVal;
    final bool isEqual = effectiveVal == opponentVal;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
          ),
        ),
        
        // Player Value
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                playerVal.toString(),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              if (isBoosted) ...[
                const SizedBox(width: 2),
                Text(
                  ' (+${playerBoostVal - playerVal})',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.greenAccent),
                ),
              ],
            ],
          ),
        ),

        // Comparison indicator icon
        Icon(
          isEqual 
              ? Icons.remove 
              : (isBetter ? Icons.arrow_upward : Icons.arrow_downward),
          color: isEqual 
              ? Colors.grey 
              : (isBetter ? Colors.greenAccent : Colors.redAccent),
          size: 14,
        ),
        const SizedBox(width: 8),

        // Opponent Value
        Expanded(
          child: Text(
            opponentVal.toString(),
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70),
          ),
        ),
      ],
    );
  }
}
