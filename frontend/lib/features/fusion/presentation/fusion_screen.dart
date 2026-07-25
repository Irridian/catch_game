import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/silhouette_glow.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';

class FusionScreen extends StatefulWidget {
  final bool isTutorial;
  const FusionScreen({super.key, this.isTutorial = false});

  static Route route({bool isTutorial = false}) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => FusionScreen(isTutorial: isTutorial),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final scale = Tween<double>(begin: 0.95, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        );
        final fade = CurvedAnimation(parent: animation, curve: Curves.easeIn);
        return FadeTransition(opacity: fade, child: ScaleTransition(scale: scale, child: child));
      },
    );
  }

  @override
  State<FusionScreen> createState() => _FusionScreenState();
}

class _FusionScreenState extends State<FusionScreen> {
  bool _isLoading = true;
  bool _isFusing = false;
  int _userLevel = 1;
  int _userCoins = 0;

  List<Pet> _allPets = [];
  Pet? _mainPet;
  final List<Pet> _sacrificedPets = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // 1. Fetch user profile level and coins
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('level, coins')
          .eq('id', user.id)
          .single();

      final int level = profile['level'] ?? 1;
      final int coins = profile['coins'] ?? 0;

      // 2. Fetch pets (excluding birds)
      final language = AppLanguage.currentLanguage.value;
      final petsResponse = await SupabaseConfig.client
          .from('caught_animals')
          .select('''
            id, animal_type, rarity, cutout_photo_url, level, experience, might, speed, charm,
            stat_points, battles_won, battles_lost, defends_won, defends_lost, injured_until,
            caught_animal_translations (name, description, personality_traits, language_code)
          ''')
          .eq('user_id', user.id)
          .inFilter('animal_type', ['cat', 'dog']);

      final List<Pet> loadedPets = [];
      for (final item in petsResponse as List<dynamic>) {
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
        final description = targetTranslation != null ? targetTranslation['description'] ?? '' : '';

        loadedPets.add(
          Pet(
            id: item['id'],
            animalType: item['animal_type'],
            rarity: item['rarity'],
            cutoutUrl: item['cutout_photo_url'] ?? '',
            name: name,
            description: description,
            traits: [],
            dbCharm: item['charm'] as int?,
            dbSpeed: item['speed'] as int?,
            dbMight: item['might'] as int?,
            isBird: false,
            injuredUntil: item['injured_until'] != null ? DateTime.parse(item['injured_until']) : null,
            level: item['level'] ?? 1,
            experience: item['experience'] ?? 0,
            statPoints: item['stat_points'] ?? 0,
          ),
        );
      }

      if (mounted) {
        setState(() {
          _userLevel = level;
          _userCoins = coins;
          _allPets = loadedPets;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[FusionScreen] Error loading data: $e');
      if (mounted) setState(() => _isLoading = false);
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

  void _onPetSelected(Pet pet) {
    if (_mainPet == null) {
      // Set main pet if not selected
      if (pet.rarity.toLowerCase() == 'phantom') {
        _showSnackBar(AppLanguage.currentLanguage.value == 'ru'
            ? 'Питомцы ранга Фантом уже имеют максимальную редкость!'
            : 'Phantom rank pets are already at maximum rarity!');
        return;
      }
      setState(() {
        _mainPet = pet;
        _sacrificedPets.clear();
      });
    } else if (_mainPet!.id == pet.id) {
      // Unselect main pet
      setState(() {
        _mainPet = null;
        _sacrificedPets.clear();
      });
    } else {
      // Toggle sacrifice selection
      if (_sacrificedPets.any((p) => p.id == pet.id)) {
        setState(() {
          _sacrificedPets.removeWhere((p) => p.id == pet.id);
        });
      } else {
        if (_sacrificedPets.length >= 4) {
          _showSnackBar(AppLanguage.currentLanguage.value == 'ru'
              ? 'Уже выбрано 4 пожертвованных питомца!'
              : 'Already selected 4 sacrificed pets!');
          return;
        }
        if (pet.animalType != _mainPet!.animalType) {
          _showSnackBar(AppLanguage.currentLanguage.value == 'ru'
              ? 'Все питомцы должны быть одного вида (${_mainPet!.animalType == "cat" ? "Кошки" : "Собаки"})!'
              : 'All pets must be of the same animal type!');
          return;
        }
        if (pet.rarity.toLowerCase() != _mainPet!.rarity.toLowerCase()) {
          _showSnackBar(AppLanguage.currentLanguage.value == 'ru'
              ? 'Все питомцы должны быть одного ранга редкости!'
              : 'All pets must have the same rarity rank!');
          return;
        }
        setState(() {
          _sacrificedPets.add(pet);
        });
      }
    }
  }

  Future<void> _executeFusion() async {
    if (_mainPet == null || _sacrificedPets.length != 4) return;
    if (_userCoins < 1000) {
      _showSnackBar(AppLanguage.currentLanguage.value == 'ru'
          ? 'Недостаточно монет! Необходимо 1000 монет.'
          : 'Insufficient coins! 1000 coins required.');
      return;
    }

    setState(() => _isFusing = true);

    try {
      final sacrificedIds = _sacrificedPets.map((p) => p.id).toList();
      final response = await SupabaseConfig.client.rpc('fuse_pets', params: {
        'p_main_pet_id': _mainPet!.id,
        'p_sacrificed_pet_ids': sacrificedIds,
      });

      debugPrint('[FusionScreen] RPC response: $response');

      TopBarHeader.refreshTrigger.value++;

      if (mounted) {
        _showSuccessDialog(response);
      }
    } catch (e) {
      debugPrint('[FusionScreen] RPC error: $e');
      if (mounted) {
        setState(() => _isFusing = false);
        _showSnackBar(AppLanguage.currentLanguage.value == 'ru'
            ? 'Ошибка слияния: $e'
            : 'Fusion failed: $e');
      }
    }
  }

  void _showSuccessDialog(dynamic result) {
    final String newRarity = result != null && result['new_rarity'] != null ? result['new_rarity'] : 'stray';
    final int newMight = result != null && result['might'] != null ? result['might'] : 0;
    final int newSpeed = result != null && result['speed'] != null ? result['speed'] : 0;
    final int newCharm = result != null && result['charm'] != null ? result['charm'] : 0;

    final Color color = _getRarityColor(newRarity);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: color, width: 2),
          ),
          title: Center(
            child: Text(
              '✨ ${AppLanguage.translate("fuse_pets").toUpperCase()} ✨',
              style: TextStyle(
                fontFamily: 'monospace',
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 120,
                width: 120,
                child: SilhouetteGlow(
                  imageUrl: _mainPet!.cutoutUrl,
                  glowColor: color,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _mainPet!.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color, width: 1.5),
                ),
                child: Text(
                  AppLanguage.translate(newRarity.toLowerCase()).toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildDialogStat('MIGHT', newMight, Colors.orangeAccent),
                  _buildDialogStat('SPEED', newSpeed, Colors.cyanAccent),
                  _buildDialogStat('CHARM', newCharm, Colors.pinkAccent),
                ],
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                minimumSize: const Size.fromHeight(44),
              ),
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _mainPet = null;
                  _sacrificedPets.clear();
                  _isFusing = false;
                });
                _loadData();
              },
              child: const Text('ОТЛИЧНО!', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDialogStat(String label, int value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 9, fontFamily: 'monospace', color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text('$value', style: TextStyle(fontSize: 16, fontFamily: 'monospace', fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  String _selectedFilterType = 'all'; // 'all', 'cat', 'dog'

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.accent, width: 1.5),
          ),
          title: Row(
            children: [
              const Icon(Icons.help_outline, color: AppColors.accent, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppLanguage.translate('fusion_guide_title'),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            AppLanguage.translate('fusion_guide_desc'),
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'OK',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLevelLocked = !widget.isTutorial && _userLevel < 8;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppLanguage.translate('fusion_altar').toUpperCase(),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.accent,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent.withOpacity(0.2),
                foregroundColor: Colors.purpleAccent,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Colors.purpleAccent, width: 1.2),
                ),
              ),
              onPressed: _showHelpDialog,
              icon: const Icon(Icons.help_outline, size: 18),
              label: Text(
                AppLanguage.translate('help').toUpperCase(),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
          : isLevelLocked
              ? _buildLevelLockedView()
              : _buildFusionContent(),
    );
  }

  Widget _buildLevelLockedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.purpleAccent.withOpacity(0.1),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.purpleAccent.withOpacity(0.4), width: 2),
              ),
              child: const Icon(Icons.lock_clock, size: 64, color: Colors.purpleAccent),
            ),
            const SizedBox(height: 24),
            Text(
              AppLanguage.translate('fusion_altar').toUpperCase(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppLanguage.translate('fusion_req_level'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.textSecondary.withOpacity(0.2)),
              ),
              child: Text(
                '${AppLanguage.translate("your_level")}: $_userLevel / 8',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFusionContent() {
    List<Pet> availablePets = _allPets;

    // Filter by tag if selected and no main pet yet
    if (_selectedFilterType != 'all') {
      availablePets = availablePets.where((p) => p.animalType == _selectedFilterType).toList();
    }

    // Filter by main pet species & rarity if main pet is selected
    if (_mainPet != null) {
      availablePets = availablePets
          .where((p) =>
              p.animalType == _mainPet!.animalType &&
              p.rarity.toLowerCase() == _mainPet!.rarity.toLowerCase())
          .toList();
    }

    final bool isReadyToFuse = _mainPet != null && _sacrificedPets.length == 4;

    return Column(
      children: [
        // 5 Fusion Slots Block
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.accent.withOpacity(0.15))),
          ),
          child: Column(
            children: [
              Text(
                _mainPet == null
                    ? AppLanguage.translate('select_main_pet').toUpperCase()
                    : '${AppLanguage.translate('select_sacrifices').toUpperCase()} (${_sacrificedPets.length}/4)',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accent,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 16),
              
              // 5 Slots Row (Main Pet in center or 1st slot)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Main Pet Slot (Golden border)
                  _buildMainPetSlot(),
                  const SizedBox(width: 12),
                  const Text('+', style: TextStyle(color: Colors.amber, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 12),
                  
                  // 4 Sacrificed Slots
                  ...List.generate(4, (index) {
                    final Pet? sacPet = index < _sacrificedPets.length ? _sacrificedPets[index] : null;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6.0),
                      child: _buildSacrificeSlot(sacPet, index),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 16),

              // Fusion Action Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isReadyToFuse ? Colors.purpleAccent : AppColors.surfaceLight,
                  foregroundColor: isReadyToFuse ? Colors.white : AppColors.textSecondary,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  side: isReadyToFuse ? const BorderSide(color: Colors.purpleAccent, width: 1.5) : null,
                ),
                onPressed: (isReadyToFuse && !_isFusing) ? _executeFusion : null,
                icon: _isFusing
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  '${AppLanguage.translate("fuse_pets").toUpperCase()} (1000 ${AppLanguage.translate("coins_suffix")})',
                  style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),

        // Filter Chips Row (ALL, CATS 🐱, DOGS 🐶)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              _buildFilterChip('all', AppLanguage.translate('all')),
              const SizedBox(width: 8),
              _buildFilterChip('cat', '🐱 ${AppLanguage.translate('cats')}'),
              const SizedBox(width: 8),
              _buildFilterChip('dog', '🐶 ${AppLanguage.translate('dogs')}'),
            ],
          ),
        ),

        // Title for selection grid & Scroll Hint Indicator
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    '${AppLanguage.translate("available_pets")} (${availablePets.length})',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (availablePets.length > 1) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.accent.withOpacity(0.3), width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.swipe_left_rounded, color: AppColors.accent, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            AppLanguage.currentLanguage.value == 'ru' ? 'ЛИСТАЙТЕ' : 'SWIPE',
                            style: const TextStyle(
                              fontSize: 9,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              color: AppColors.accent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              if (_mainPet != null)
                GestureDetector(
                  onTap: () => setState(() { _mainPet = null; _sacrificedPets.clear(); }),
                  child: Text(
                    AppLanguage.translate('reset').toUpperCase(),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),

        // Horizontal scrollable list of available pets with large cards and right-edge peek hint
        SizedBox(
          height: 280,
          child: availablePets.isEmpty
              ? Center(
                  child: Text(
                    AppLanguage.translate('no_matching_fusion_pets'),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : Stack(
                  children: [
                    ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 32, 0),
                      scrollDirection: Axis.horizontal,
                      itemCount: availablePets.length,
                      itemBuilder: (context, index) {
                        final pet = availablePets[index];
                        final bool isMain = _mainPet?.id == pet.id;
                        final bool isSacrificed = _sacrificedPets.any((p) => p.id == pet.id);
                        final Color color = _getRarityColor(pet.rarity);

                    return GestureDetector(
                      onTap: () => _onPetSelected(pet),
                      child: Container(
                        width: 200,
                        margin: const EdgeInsets.only(right: 14),
                        decoration: BoxDecoration(
                          color: (isMain || isSacrificed) ? color.withOpacity(0.18) : AppColors.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isMain ? Colors.amber : (isSacrificed ? color : AppColors.textSecondary.withOpacity(0.15)),
                            width: isMain ? 2.5 : (isSacrificed ? 2.0 : 1.2),
                          ),
                          boxShadow: (isMain || isSacrificed)
                              ? [BoxShadow(color: color.withOpacity(0.25), blurRadius: 12, spreadRadius: 1)]
                              : [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 4))],
                        ),
                        child: Stack(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(14.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // Large cutout image with silhouette glow
                                  Expanded(
                                    child: Center(
                                      child: pet.cutoutUrl.isNotEmpty
                                          ? SilhouetteGlow(
                                              imageUrl: pet.cutoutUrl,
                                              glowColor: color,
                                              padding: 4.0,
                                            )
                                          : Icon(Icons.pets, color: color, size: 64),
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  // Pet Info Box
                                  Column(
                                    children: [
                                      Text(
                                        pet.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: color.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: color.withOpacity(0.4), width: 1),
                                        ),
                                        child: Text(
                                          AppLanguage.translate(pet.rarity.toLowerCase()).toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontFamily: 'monospace',
                                            color: color,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),

                                      // Mini Stat summary
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                                        children: [
                                          _buildMiniStat('M', pet.might, Colors.orangeAccent),
                                          _buildMiniStat('S', pet.speed, Colors.cyanAccent),
                                          _buildMiniStat('C', pet.charm, Colors.pinkAccent),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Main Pet Badge (Star)
                            if (isMain)
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.amber,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.star, size: 12, color: Colors.black),
                                      const SizedBox(width: 4),
                                      Text(
                                        AppLanguage.translate('main_slot').toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontFamily: 'monospace',
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                            // Sacrifice Checkmark Badge
                            if (isSacrificed)
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                                  ),
                                  child: const Icon(Icons.check, size: 14, color: Colors.black),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                // Subtle gradient overlay on right edge to hint more items
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 32,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.background.withOpacity(0.0),
                            AppColors.background.withOpacity(0.9),
                          ],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildMainPetSlot() {
    if (_mainPet == null) {
      return Container(
        width: 64,
        height: 72,
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.amber.withOpacity(0.6), width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add, color: Colors.amber, size: 24),
            const SizedBox(height: 2),
            Text(AppLanguage.translate('main_slot').toUpperCase(), style: const TextStyle(fontSize: 8, fontFamily: 'monospace', color: Colors.amber, fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    final Color color = _getRarityColor(_mainPet!.rarity);

    return Container(
      width: 64,
      height: 72,
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber, width: 2),
        boxShadow: [BoxShadow(color: Colors.amber.withOpacity(0.3), blurRadius: 8)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 40,
            child: SilhouetteGlow(imageUrl: _mainPet!.cutoutUrl, glowColor: color, padding: 2.0),
          ),
          Text(_mainPet!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildSacrificeSlot(Pet? pet, int index) {
    if (pet == null) {
      return Container(
        width: 54,
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.textSecondary.withOpacity(0.2), width: 1.0),
        ),
        child: Center(
          child: Text('${index + 1}', style: TextStyle(color: AppColors.textSecondary.withOpacity(0.4), fontFamily: 'monospace', fontWeight: FontWeight.bold)),
        ),
      );
    }

    final Color color = _getRarityColor(pet.rarity);

    return Container(
      width: 54,
      height: 64,
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 36,
            child: SilhouetteGlow(imageUrl: pet.cutoutUrl, glowColor: color, padding: 2.0),
          ),
          Text(pet.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 8, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final bool isSelected = _selectedFilterType == filterKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilterType = filterKey;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accent.withOpacity(0.2) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.accent : AppColors.textSecondary.withOpacity(0.2),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            color: isSelected ? AppColors.accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildMiniStat(String label, int value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          '$value',
          style: const TextStyle(
            fontSize: 11,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
