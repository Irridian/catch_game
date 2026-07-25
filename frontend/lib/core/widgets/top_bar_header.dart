import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/features/settings/presentation/settings_screen.dart';
import 'package:game_catch/features/home/home_screen.dart';

class TopBarHeader extends StatefulWidget implements PreferredSizeWidget {
  final VoidCallback? onSettingsTap;

  const TopBarHeader({super.key, this.onSettingsTap});

  @override
  State<TopBarHeader> createState() => _TopBarHeaderState();

  @override
  Size get preferredSize => const Size.fromHeight(88);

  // Global static notifier to refresh the header counters
  static final ValueNotifier<int> refreshTrigger = ValueNotifier<int>(0);
}

class _TopBarHeaderState extends State<TopBarHeader> {
  int _coins = 0;
  int _petCount = 0;
  int _maxPets = 3;
  int _battlesFoughtToday = 0;
  int _maxBattlesLimit = 3;
  int _level = 1;
  int _experience = 0;
  String _avatar = '🦊';
  String _username = 'Seeker';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHeaderData();
    TopBarHeader.refreshTrigger.addListener(_loadHeaderData);
  }

  @override
  void dispose() {
    TopBarHeader.refreshTrigger.removeListener(_loadHeaderData);
    super.dispose();
  }

  Future<void> _loadHeaderData() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;

    // Load username and avatar from Auth Metadata
    final meta = user.userMetadata;
    final String fallbackName = user.email != null && user.email!.contains('@') ? user.email!.split('@').first : 'Explorer';
    if (meta != null) {
      setState(() {
        _avatar = meta['avatar'] ?? '🦊';
        _username = meta['display_name'] ?? meta['full_name'] ?? meta['username'] ?? fallbackName;
      });
    } else {
      setState(() {
        _username = fallbackName;
      });
    }

    try {
      // 1. Fetch Profile counters
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('coins, max_pets_limit, battles_fought_today, max_battles_limit, last_battle_reset_time, level, experience')
          .eq('id', user.id)
          .single();

      int coins = profile['coins'] ?? 0;
      int maxPets = profile['max_pets_limit'] ?? 3;
      int battlesFought = profile['battles_fought_today'] ?? 0;
      int maxBattles = profile['max_battles_limit'] ?? 3;
      int level = profile['level'] ?? 1;
      int experience = profile['experience'] ?? 0;

      // Check daily reset of battles limit
      final lastResetStr = profile['last_battle_reset_time'] as String?;
      final now = DateTime.now();
      if (lastResetStr != null) {
        final lastReset = DateTime.parse(lastResetStr).toLocal();
        final localNow = now.toLocal();
        if (lastReset.year != localNow.year ||
            lastReset.month != localNow.month ||
            lastReset.day != localNow.day) {
          // Reset battles count in Supabase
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

      // 2. Count caught cats and dogs (non-birds)
      final countResponse = await SupabaseConfig.client
          .from('caught_animals')
          .select('id')
          .eq('user_id', user.id)
          .inFilter('animal_type', ['cat', 'dog']);

      if (mounted) {
        setState(() {
          _coins = coins;
          _maxPets = maxPets;
          _battlesFoughtToday = battlesFought;
          _maxBattlesLimit = maxBattles;
          _level = level;
          _experience = experience;
          _petCount = (countResponse as List).length;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[TopBarHeader] Error loading header counters: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  int _getXpForLevel(int lvl) {
    if (lvl <= 1) return 0;
    final int prevLvl = lvl - 1;
    return 200 * prevLvl + 350 * prevLvl * (prevLvl - 1) ~/ 2;
  }

  void _showProfileDialog() {
    final int prevLvlThreshold = _getXpForLevel(_level);
    final int nextLvlThreshold = _getXpForLevel(_level + 1);
    final int relativeXp = _experience - prevLvlThreshold;
    final int levelSpan = nextLvlThreshold - prevLvlThreshold;
    final double progress = levelSpan > 0 ? (relativeXp / levelSpan).clamp(0.0, 1.0) : 1.0;
    final isRu = AppLanguage.currentLanguage.value == 'ru';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            decoration: const BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.amber, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.amber.withOpacity(0.4),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _avatar,
                          style: const TextStyle(fontSize: 34),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      _username,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Center(
                    child: Text(
                      isRu ? 'Ранг: Искатель Питомцев' : 'Rank: Pet Seeker',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Level Progress Bar under Rank
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Level $_level',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber,
                                fontFamily: 'monospace',
                              ),
                            ),
                            Text(
                              '$relativeXp / $levelSpan XP',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor: Colors.white10,
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.amber),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  const Divider(color: AppColors.surfaceLight),
                  const SizedBox(height: 10),

                  // Coins, Squad, Battles stats row (matching top menu icons)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Coins
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFE0A800),
                                border: Border.all(color: const Color(0xFFFFF2A1), width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.amber.withOpacity(0.3),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFF8C6800), width: 2),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 20,
                              child: Center(
                                child: Text(
                                  '$_coins',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    fontFamily: 'monospace',
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            SizedBox(
                              height: 28,
                              child: Text(
                                isRu ? 'Монеты' : 'Coins',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 2. Squad Slots
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D2547),
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF194079), width: 1.5),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.pets_rounded,
                                  color: Colors.deepOrangeAccent,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 20,
                              child: Center(
                                child: Text(
                                  '$_petCount/$_maxPets',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    fontFamily: 'monospace',
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            SizedBox(
                              height: 28,
                              child: Text(
                                isRu ? 'Слоты отряда' : 'Squad Slots',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 3. Battles Today
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFF421512),
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF782520), width: 1.5),
                              ),
                              child: const Center(
                                child: Text(
                                  '⚔️',
                                  style: TextStyle(fontSize: 16, height: 1.1),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 20,
                              child: Center(
                                child: Text(
                                  '$_battlesFoughtToday/$_maxBattlesLimit',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFFFD59E),
                                    fontFamily: 'monospace',
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            SizedBox(
                              height: 28,
                              child: Text(
                                isRu ? 'Битвы сегодня' : 'Battles Today',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // PROMINENT BUTTON: GO TO PROFILE
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 4,
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      HomeScreen.selectedIndexNotifier.value = 5; // Navigate to Profile tab
                    },
                    icon: const Icon(Icons.person_rounded, size: 20),
                    label: Text(
                      isRu ? 'ПЕРЕЙТИ В ПРОФИЛЬ' : 'GO TO PROFILE',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF071212),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withOpacity(0.05),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 1. Avatar + Level Pill (PINNED TO LEFT EDGE)
            GestureDetector(
              onTap: _showProfileDialog,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1F1E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Avatar with orange glowing border
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black,
                        border: Border.all(color: Colors.amber, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.amber.withOpacity(0.5),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _avatar,
                          style: const TextStyle(fontSize: 14, height: 1.1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Level $_level',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontFamily: 'monospace',
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Middle 3 Pills (CENTERED IN THE MIDDLE)
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 2. Coins Pill
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HomeScreen.selectedIndexNotifier.value = 5; // Profile tab
                        },
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F1F1E),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.1),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Golden Coin Icon
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFE0A800),
                                  border: Border.all(color: const Color(0xFFFFF2A1), width: 2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.amber.withOpacity(0.3),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: const Color(0xFF8C6800), width: 1.5),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$_coins',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  fontFamily: 'monospace',
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),

                      // 3. Squad / Pet Slots Pill (Dark Blue)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HomeScreen.selectedIndexNotifier.value = 2; // Property tab
                        },
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D2547),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF194079),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.pets_rounded,
                                color: Colors.deepOrangeAccent,
                                size: 14,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '$_petCount/$_maxPets',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  fontFamily: 'monospace',
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),

                      // 4. Battles Limit Pill (Dark Red)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HomeScreen.selectedIndexNotifier.value = 3; // Map tab
                        },
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF421512),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF782520),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text(
                                '⚔️',
                                style: TextStyle(fontSize: 13, height: 1.1),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$_battlesFoughtToday/$_maxBattlesLimit',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFFFD59E),
                                  fontFamily: 'monospace',
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 5. Settings Square Button (PINNED TO RIGHT EDGE)
            GestureDetector(
              onTap: () {
                if (widget.onSettingsTap != null) {
                  widget.onSettingsTap!();
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const SettingsScreen()),
                  );
                }
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF122422),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: Color(0xFF8AA8A5),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
