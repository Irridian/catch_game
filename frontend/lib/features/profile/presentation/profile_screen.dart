import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/features/settings/presentation/settings_screen.dart';
import 'package:game_catch/features/album/presentation/screens/pet_detail_screen.dart';
import 'package:game_catch/features/fusion/presentation/fusion_screen.dart';

class ProfileScreen extends StatefulWidget {
  final bool isActive;
  const ProfileScreen({super.key, this.isActive = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoading = true;
  
  // User data
  String _avatar = '🦊';
  String _username = 'Seeker';
  String _memberSince = 'June 2023';
  int _level = 1;
  int _experience = 0;
  int _coins = 0;

  // Stats
  double _totalDistanceKm = 0.0;
  int _totalCaughtCount = 0;
  List<dynamic> _pets = [];

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadProfileData();
    }
  }

  Future<void> _loadProfileData() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;

    if (mounted) setState(() => _isLoading = true);

    // 1. Fetch metadata
    final meta = user.userMetadata;
    final String fallbackName = user.email != null && user.email!.contains('@') ? user.email!.split('@').first : 'Explorer';
    if (meta != null) {
      _avatar = meta['avatar'] ?? '🦊';
      _username = meta['display_name'] ?? meta['full_name'] ?? meta['username'] ?? fallbackName;
    } else {
      _username = fallbackName;
    }

    try {
      // 2. Fetch Profile level, coins, experience, created_at
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('level, experience, coins, created_at')
          .eq('id', user.id)
          .single();

      final int level = profile['level'] ?? 1;
      final int experience = profile['experience'] ?? 0;
      final int coins = profile['coins'] ?? 0;
      
      final DateTime createdAt = profile['created_at'] != null 
          ? DateTime.parse(profile['created_at']).toLocal() 
          : DateTime.now();
      
      final List<String> months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December'
      ];
      final String memberSinceStr = '${months[createdAt.month - 1]} ${createdAt.year}';

      // 3. Fetch cumulative walks distance & last walk times
      final walksResponse = await SupabaseConfig.client
          .from('walks')
          .select('pet_id, distance_meters, start_time')
          .eq('user_id', user.id)
          .order('start_time', ascending: false);

      double totalDistMeters = 0.0;
      final Map<String, DateTime> petLastWalkMap = {};
      if (walksResponse != null) {
        for (final walk in walksResponse as List<dynamic>) {
          totalDistMeters += ((walk['distance_meters'] ?? 0.0) as num).toDouble();
          final pId = walk['pet_id']?.toString();
          final sTime = walk['start_time'] != null ? DateTime.tryParse(walk['start_time']) : null;
          if (pId != null && sTime != null && !petLastWalkMap.containsKey(pId)) {
            petLastWalkMap[pId] = sTime;
          }
        }
      }

      // 4. Fetch pets count and items list
      final language = AppLanguage.currentLanguage.value;
      final petsResponse = await SupabaseConfig.client
          .from('caught_animals')
          .select('''
            id, animal_type, rarity, cutout_photo_url, level, experience, might, speed, charm,
            stat_points, battles_won, battles_lost, defends_won, defends_lost, injured_until,
            caught_animal_translations (name, description, personality_traits, language_code)
          ''')
          .eq('user_id', user.id);

      final petsList = (petsResponse as List<dynamic>).map((item) {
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
            : (item['animal_type'] == 'cat' ? 'Кошка' : 'Собака');
        final description = targetTranslation != null
            ? targetTranslation['description'] ?? ''
            : '';
        final traitsData = targetTranslation != null
            ? targetTranslation['personality_traits'] as Map<String, dynamic>?
            : null;
        final List<String> traits = (traitsData?['traits'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ?? [];
        final DateTime? injuredUntil = item['injured_until'] != null ? DateTime.parse(item['injured_until']) : null;
        final DateTime? lastWalkTime = petLastWalkMap[item['id']?.toString()];

        return {
          'id': item['id'],
          'animal_type': item['animal_type'],
          'rarity': item['rarity'],
          'cutout_url': item['cutout_photo_url'],
          'name': name,
          'level': item['level'] ?? 1,
          'might': item['might'],
          'speed': item['speed'],
          'charm': item['charm'],
          'experience': item['experience'] ?? 0,
          'description': description,
          'traits': traits,
          'stat_points': item['stat_points'] ?? 0,
          'battles_won': item['battles_won'] ?? 0,
          'battles_lost': item['battles_lost'] ?? 0,
          'defends_won': item['defends_won'] ?? 0,
          'defends_lost': item['defends_lost'] ?? 0,
          'injured_until': injuredUntil,
          'last_walk_time': lastWalkTime,
        };
      }).toList();

      if (mounted) {
        setState(() {
          _level = level;
          _experience = experience;
          _coins = coins;
          _memberSince = memberSinceStr;
          _totalDistanceKm = totalDistMeters / 1000.0;
          _totalCaughtCount = petsList.length;
          _pets = petsList;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[ProfileScreen] Error loading profile: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Next level threshold helper
  int _getXpForLevel(int lvl) {
    if (lvl <= 1) return 0;
    final int prevLvl = lvl - 1;
    return 200 * prevLvl + 350 * prevLvl * (prevLvl - 1) ~/ 2;
  }

  void _showEditProfileDialog() {
    final TextEditingController nameController = TextEditingController(text: _username);
    final List<String> avatars = ['🦊', '🐼', '🐨', '🐯', '🐸'];
    String selectedAvatar = _avatar;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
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
                  Text(
                    AppLanguage.translate('edit_profile'),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Nickname Input Field
                  TextField(
                    controller: nameController,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: AppLanguage.translate('your_nickname'),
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

                  Text(
                    AppLanguage.translate('choose_avatar'),
                    style: const TextStyle(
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
                      final bool isSelected = emoji == selectedAvatar;
                      return GestureDetector(
                        onTap: () {
                          setModalState(() {
                            selectedAvatar = emoji;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.accent.withOpacity(0.2) : AppColors.surfaceLight,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? AppColors.accent : AppColors.textSecondary.withOpacity(0.2),
                              width: isSelected ? 2 : 1,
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
                  const SizedBox(height: 24),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () async {
                      final newName = nameController.text.trim();
                      if (newName.isNotEmpty) {
                        try {
                          await SupabaseConfig.client.auth.updateUser(
                            UserAttributes(data: {
                              'display_name': newName,
                              'avatar': selectedAvatar,
                            }),
                          );
                          _loadProfileData();
                        } catch (e) {
                          debugPrint('Error updating profile: $e');
                        }
                      }
                      Navigator.pop(context);
                    },
                    child: Text(AppLanguage.translate('save_changes'), style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final int prevLvlThreshold = _getXpForLevel(_level);
    final int nextLvlThreshold = _getXpForLevel(_level + 1);
    final int relativeXp = _experience - prevLvlThreshold;
    final int levelSpan = nextLvlThreshold - prevLvlThreshold;
    final double progress = levelSpan > 0 ? (relativeXp / levelSpan).clamp(0.0, 1.0) : 1.0;

    return Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              
              // Avatar circle with golden LEVEL badge (Clickable to Edit)
              GestureDetector(
                onTap: _showEditProfileDialog,
                child: Center(
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Colors.cyanAccent, Colors.greenAccent],
                          ),
                        ),
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              _avatar,
                              style: const TextStyle(fontSize: 54),
                            ),
                          ),
                        ),
                      ),
                      
                      // Golden LEVEL badge overlay
                      Positioned(
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.4),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: Text(
                            'LEVEL $_level',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Username with Edit Pencil Button
              Center(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _username,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_note, color: AppColors.accent, size: 24),
                          onPressed: _showEditProfileDialog,
                          tooltip: AppLanguage.translate('edit_name'),
                        ),
                      ],
                    ),
                    Text(
                      '${AppLanguage.translate('member_since')} $_memberSince',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Pet Fusion Altar Prominent Banner
              GestureDetector(
                onTap: () {
                  Navigator.push(context, FusionScreen.route()).then((_) => _loadProfileData());
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.purple.shade900,
                        AppColors.surface,
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.purpleAccent,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.purpleAccent.withOpacity(0.25),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.purpleAccent.withOpacity(0.25),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.auto_awesome, color: Colors.purpleAccent, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguage.translate('fusion_altar').toUpperCase(),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.purpleAccent,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppLanguage.currentLanguage.value == 'ru'
                                  ? 'Объединяйте питомцев для повышения редкости (с 8 ур.)'
                                  : 'Fuse 5 pets to upgrade rarity rank (Lvl 8+)',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.purpleAccent),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Achievements widget card
              Card(
                margin: EdgeInsets.zero,
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: AppColors.accent.withOpacity(0.15)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.cyanAccent.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.emoji_events, color: Colors.cyanAccent, size: 28),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguage.translate('achievements'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_totalCaughtCount ~/ 5} ${AppLanguage.translate('master_trophies_unlocked')}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${_totalCaughtCount ~/ 5}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Featured Badges section title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppLanguage.translate('featured_badges'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Text(
                    AppLanguage.translate('view_all'),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accent, letterSpacing: 0.5),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Badges carousel
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildBadgeCard(AppLanguage.translate('cat_lover'), '🐱', Colors.orangeAccent),
                    _buildBadgeCard(AppLanguage.translate('early_bird'), '☀️', Colors.yellowAccent),
                    _buildBadgeCard(AppLanguage.translate('long_walker'), '🛣️', Colors.cyanAccent),
                    _buildBadgeCard(AppLanguage.translate('explorer'), '🧭', Colors.greenAccent),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // User Companion Pets Section (substituted for Friends)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${AppLanguage.translate('my_companions')} (${_pets.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // List of companion card details
              _pets.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        AppLanguage.translate('no_cards_found'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _pets.length,
                      itemBuilder: (context, index) {
                        final pet = _pets[index];
                        final String animalType = pet['animal_type'];
                        final String rarity = pet['rarity'];
                        final petIcon = animalType == 'cat' ? '🐱' : '🐶';
                        final Color rarityColor = rarity == 'foundling' ? Colors.grey :
                                                 (rarity == 'stray' ? Colors.green :
                                                 (rarity == 'explorer' ? Colors.blue :
                                                 (rarity == 'aristocrat' ? Colors.purple : Colors.orange)));
                        
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          color: AppColors.surface,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              final petModel = Pet(
                                id: pet['id'],
                                name: pet['name'],
                                description: pet['description'],
                                traits: pet['traits'],
                                cutoutUrl: pet['cutout_url'],
                                rarity: pet['rarity'],
                                dbCharm: pet['charm'],
                                dbSpeed: pet['speed'],
                                dbMight: pet['might'],
                                isBird: pet['animal_type'].toString().toLowerCase() == 'bird',
                                animalType: pet['animal_type'],
                                level: pet['level'],
                                experience: pet['experience'],
                                statPoints: pet['stat_points'],
                                battlesWon: pet['battles_won'],
                                battlesLost: pet['battles_lost'],
                                defendsWon: pet['defends_won'],
                                defendsLost: pet['defends_lost'],
                                injuredUntil: pet['injured_until'],
                                lastWalkTime: pet['last_walk_time'],
                              );
                              Navigator.push(
                                context,
                                PetDetailScreen.route(petModel),
                              ).then((_) => _loadProfileData());
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Row(
                                children: [
                                  // Pet Image / cutout avatar
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: rarityColor.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: rarityColor.withOpacity(0.3), width: 1.5),
                                    ),
                                    child: Center(
                                      child: pet['cutout_url'] != null && (pet['cutout_url'] as String).isNotEmpty
                                          ? Image.network(pet['cutout_url'], fit: BoxFit.contain)
                                          : Text(petIcon, style: const TextStyle(fontSize: 22)),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          pet['name'],
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          rarity.toUpperCase(),
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: rarityColor, letterSpacing: 0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  
                                  // Level Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceLight,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Level ${pet['level']}',
                                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),

              const SizedBox(height: 28),

              // Sign Out Button
              OutlinedButton.icon(
                onPressed: () async {
                  await SupabaseConfig.client.auth.signOut();
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: Colors.redAccent.withOpacity(0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  backgroundColor: Colors.redAccent.withOpacity(0.1),
                ),
                icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                label: Text(
                  AppLanguage.currentLanguage.value == 'ru' ? 'ВЫЙТИ ИЗ АККАУНТА' : 'SIGN OUT',
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),

              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 20),
              Text(
                label,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeCard(String label, String icon, Color tintColor) {
    return Container(
      width: 90,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tintColor.withOpacity(0.2)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(icon, style: const TextStyle(fontSize: 28)),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
