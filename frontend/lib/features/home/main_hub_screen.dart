import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/features/home/home_screen.dart';
import 'package:game_catch/features/fusion/presentation/fusion_screen.dart';
import 'package:game_catch/features/home/widgets/onboarding_guide_dialog.dart';

class MainHubScreen extends StatefulWidget {
  final bool isActive;
  const MainHubScreen({super.key, this.isActive = false});

  @override
  State<MainHubScreen> createState() => _MainHubScreenState();
}

class _MainHubScreenState extends State<MainHubScreen> {
  bool _isLoading = true;
  String _avatar = '🦊';
  String _username = 'Seeker';
  int _level = 1;
  int _experience = 0;
  int _coins = 0;
  int _petCount = 0;
  int _maxPets = 3;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant MainHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;

    if (mounted) setState(() => _isLoading = true);

    final meta = user.userMetadata;
    final String fallbackName = user.email != null && user.email!.contains('@')
        ? user.email!.split('@').first
        : 'Explorer';

    if (meta != null) {
      _avatar = meta['avatar'] ?? '🦊';
      _username = meta['display_name'] ?? meta['full_name'] ?? meta['username'] ?? fallbackName;
    } else {
      _username = fallbackName;
    }

    try {
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('coins, max_pets_limit, level, experience')
          .eq('id', user.id)
          .single();

      final countResponse = await SupabaseConfig.client
          .from('caught_animals')
          .select('id')
          .eq('user_id', user.id)
          .inFilter('animal_type', ['cat', 'dog']);

      if (mounted) {
        setState(() {
          _coins = profile['coins'] ?? 0;
          _maxPets = profile['max_pets_limit'] ?? 3;
          _level = profile['level'] ?? 1;
          _experience = profile['experience'] ?? 0;
          _petCount = (countResponse as List).length;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[MainHubScreen] Error loading hub data: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _navigateToTab(int index) {
    HomeScreen.selectedIndexNotifier.value = index;
  }

  @override
  Widget build(BuildContext context) {
    final isRu = AppLanguage.currentLanguage.value == 'ru';

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Welcome Hero Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.surface,
                    AppColors.surfaceLight,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.accent.withOpacity(0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accent.withOpacity(0.15),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Avatar Circle
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.accent, width: 2),
                    ),
                    child: Center(
                      child: Text(
                        _avatar,
                        style: const TextStyle(fontSize: 32),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Player Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isRu ? 'С возвращением!' : 'Welcome back!',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _username,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.amber.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.amber, width: 1),
                              ),
                              child: Text(
                                'LVL $_level',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.amber,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.cyanAccent.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.cyanAccent, width: 1),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.monetization_on, color: Colors.amber, size: 13),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$_coins',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // PRIMARY GAME ACTION: MAP BANNER
            GestureDetector(
              onTap: () => _navigateToTab(3), // Switch to Map Tab (index 3)
              child: Container(
                height: 160,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF1E3C72),
                      Color(0xFF2A5298),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.cyanAccent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.cyanAccent.withOpacity(0.3),
                      blurRadius: 15,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -10,
                      bottom: -10,
                      child: Icon(
                        Icons.map_rounded,
                        size: 130,
                        color: Colors.white.withOpacity(0.15),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isRu ? 'Интерактивная Карта Мира' : 'Interactive Game Map',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isRu
                              ? 'Захватывай секторы, ищи питомцев и сражайся на карте'
                              : 'Claim sectors, find pets, and battle on the map',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Section Header
            Row(
              children: [
                Text(
                  isRu ? 'Быстрый доступ' : 'Quick Actions',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Single-row Cards for Quick Actions
            _buildActionCard(
              title: isRu ? 'Сканер' : 'Scanner',
              subtitle: isRu ? 'Распознавание и ловля реальных животных' : 'Recognize & catch real animals',
              icon: Icons.camera_alt_rounded,
              color: Colors.pinkAccent,
              onTap: () => _navigateToTab(0), // Scanner is index 0
            ),
            const SizedBox(height: 12),

            _buildActionCard(
              title: isRu ? 'Имущество' : 'Collection',
              subtitle: isRu ? 'Отряд, прокачка и слияние питомцев ($_petCount/$_maxPets)' : 'Pets squad, stats & fusion ($_petCount/$_maxPets)',
              icon: Icons.business_center_rounded,
              color: Colors.amber,
              onTap: () => _navigateToTab(1), // Property is index 1
            ),
            const SizedBox(height: 12),

            _buildActionCard(
              title: isRu ? 'Прогулка' : 'Walk Mode',
              subtitle: isRu ? 'Выгуливай питомцев за опыт и монеты' : 'Walk pets to earn experience & coins',
              icon: Icons.directions_run_rounded,
              color: Colors.greenAccent,
              onTap: () => _navigateToTab(4), // Walk Mode is index 4
            ),
            const SizedBox(height: 12),

            _buildActionCard(
              title: isRu ? 'Алтарь слияния' : 'Fusion Altar',
              subtitle: isRu ? 'Скрещивание питомцев и повышение редкости' : 'Pet fusion & rarity upgrade',
              icon: Icons.auto_awesome_rounded,
              color: Colors.purpleAccent,
              onTap: () {
                Navigator.push(context, FusionScreen.route()).then((_) => _loadData());
              },
            ),
            const SizedBox(height: 12),

            _buildActionCard(
              title: isRu ? 'Профиль' : 'Profile',
              subtitle: isRu ? 'Настройки аккаунта, статистика и статус' : 'Account settings, stats & status',
              icon: Icons.person_rounded,
              color: Colors.lightBlueAccent,
              onTap: () => _navigateToTab(5), // Profile is index 5
            ),
            const SizedBox(height: 12),

            _buildActionCard(
              title: AppLanguage.translate('view_tutorial'),
              subtitle: AppLanguage.translate('view_tutorial_desc'),
              icon: Icons.school_rounded,
              color: Colors.orangeAccent,
              onTap: () {
                OnboardingGuideDialog.show(context);
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: color.withOpacity(0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary.withOpacity(0.5),
            ),
          ],
        ),
      ),
    );
  }
}
