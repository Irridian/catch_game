import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/features/home/main_hub_screen.dart';
import 'package:game_catch/features/camera/presentation/camera_screen.dart';
import 'package:game_catch/features/album/presentation/album_screen.dart';
import 'package:game_catch/features/map/presentation/map_screen.dart';
import 'package:game_catch/features/settings/presentation/settings_screen.dart';
import 'package:game_catch/features/walk/presentation/walk_screen.dart';
import 'package:game_catch/features/profile/presentation/profile_screen.dart';
import 'package:game_catch/features/fusion/presentation/fusion_screen.dart';
import 'package:game_catch/features/home/widgets/onboarding_guide_dialog.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  // Global static notifier to switch tabs programmatically (Default to 2: Main Hub in center)
  static final ValueNotifier<int> selectedIndexNotifier = ValueNotifier<int>(2);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    HomeScreen.selectedIndexNotifier.addListener(_onIndexChanged);
    _checkFirstLaunchOnboarding();
  }

  Future<void> _checkFirstLaunchOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool hasSeen = prefs.getBool('has_seen_onboarding') ?? false;
      if (!hasSeen && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            OnboardingGuideDialog.show(context);
          }
        });
      }
    } catch (e) {
      debugPrint('[HomeScreen] Error checking onboarding status: $e');
    }
  }

  @override
  void dispose() {
    HomeScreen.selectedIndexNotifier.removeListener(_onIndexChanged);
    super.dispose();
  }

  void _onIndexChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onItemTapped(int index) {
    HomeScreen.selectedIndexNotifier.value = index;
  }

  @override
  Widget build(BuildContext context) {
    final int selectedIndex = HomeScreen.selectedIndexNotifier.value;
    final isRu = AppLanguage.currentLanguage.value == 'ru';

    final screens = [
      CameraScreen(isActive: selectedIndex == 0),
      AlbumScreen(isActive: selectedIndex == 1),
      MainHubScreen(isActive: selectedIndex == 2),
      MapScreen(isActive: selectedIndex == 3),
      WalkScreen(isActive: selectedIndex == 4),
      ProfileScreen(isActive: selectedIndex == 5),
      const FusionScreen(isTutorial: true),
    ];

    return Scaffold(
      appBar: TopBarHeader(
        onSettingsTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const SettingsScreen()),
          );
        },
      ),
      body: IndexedStack(
        index: selectedIndex.clamp(0, screens.length - 1),
        children: screens,
      ),
      bottomNavigationBar: SizedBox(
        height: 85,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            // Dark Navigation Bar Container
            Container(
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF071212),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withOpacity(0.08),
                    width: 1,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 0. Scanner (Leftmost)
                    _buildNavItem(
                      index: 0,
                      selectedIndex: selectedIndex,
                      icon: Icons.camera_alt_outlined,
                      activeIcon: Icons.camera_alt_rounded,
                      label: isRu ? 'Сканер' : 'Scan',
                      activeColor: Colors.pinkAccent,
                    ),

                    // 1. Property (Collection)
                    _buildNavItem(
                      index: 1,
                      selectedIndex: selectedIndex,
                      icon: Icons.business_center_outlined,
                      activeIcon: Icons.business_center_rounded,
                      label: isRu ? 'Имущество' : 'Collection',
                      activeColor: Colors.amber,
                    ),

                    // Placeholder spacing for centered floating Hub button
                    const Expanded(child: SizedBox()),

                    // 3. Map
                    _buildNavItem(
                      index: 3,
                      selectedIndex: selectedIndex,
                      icon: Icons.map_outlined,
                      activeIcon: Icons.map_rounded,
                      label: isRu ? 'Карта' : 'Map',
                      activeColor: Colors.cyanAccent,
                    ),

                    // 4. Walk Mode
                    _buildNavItem(
                      index: 4,
                      selectedIndex: selectedIndex,
                      icon: Icons.directions_run_outlined,
                      activeIcon: Icons.directions_run_rounded,
                      label: isRu ? 'Прогулка' : 'Walk',
                      activeColor: Colors.greenAccent,
                    ),
                  ],
                ),
              ),
            ),

            // Floating Hero HUB Button (+30% larger, size 60x60, no overflow)
            Positioned(
              top: -12,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _onItemTapped(2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: selectedIndex == 2
                            ? const LinearGradient(
                                colors: [Color(0xFF00F2FE), Color(0xFF4FACFE)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : LinearGradient(
                                colors: [
                                  const Color(0xFF1E3C72),
                                  const Color(0xFF2A5298),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        border: Border.all(
                          color: selectedIndex == 2
                              ? Colors.white
                              : Colors.cyanAccent.withOpacity(0.5),
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: selectedIndex == 2
                                ? const Color(0xFF00F2FE).withOpacity(0.5)
                                : Colors.cyanAccent.withOpacity(0.2),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Icon(
                          Icons.home_rounded,
                          color: selectedIndex == 2 ? Colors.black : Colors.cyanAccent,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isRu ? 'Хаб' : 'Hub',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: selectedIndex == 2
                            ? const Color(0xFF00F2FE)
                            : Colors.cyanAccent.withOpacity(0.8),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required int selectedIndex,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required Color activeColor,
  }) {
    final bool isSelected = selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onItemTapped(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? activeColor : const Color(0xFF6B8784),
              size: 22,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? activeColor : const Color(0xFF6B8784),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
