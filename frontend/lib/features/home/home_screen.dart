import 'dart:ui' as ui;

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
import 'package:game_catch/core/widgets/game_header.dart';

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
    final double bottomInset = MediaQuery.of(context).padding.bottom;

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
      // The bar is glass, so the content has to run underneath it — otherwise
      // there is nothing behind the blur and it reads as a flat slab.
      extendBody: true,
      appBar: GameHeader(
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
      // Ported from Booklytics' `#mobile-nav`: 64px plus the gesture inset,
      // translucent over a 20px blur, and a hairline tinted with the accent at
      // 12% rather than a grey border. The centre button overhangs the bar by
      // 22px, so the box that holds it is that much taller.
      bottomNavigationBar: SizedBox(
        height: 86 + bottomInset,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 64 + bottomInset,
              child: ClipRect(
                child: BackdropFilter(
                  // Blur cost scales with sigma, and this one re-reads the
                  // scrolling content behind it every frame. 8 keeps the glass
                  // legible at a fraction of 20's raster time.
                  filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.background.withValues(alpha: 0.92),
                      border: Border(
                        top: BorderSide(
                          color: AppColors.accent.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        children: [
                          _buildNavItem(
                            index: 0,
                            selectedIndex: selectedIndex,
                            icon: Icons.camera_alt_outlined,
                            activeIcon: Icons.camera_alt_rounded,
                            label: AppLanguage.translate('nav_scan'),
                          ),
                          _buildNavItem(
                            index: 1,
                            selectedIndex: selectedIndex,
                            icon: Icons.pets_outlined,
                            activeIcon: Icons.pets_rounded,
                            label: AppLanguage.translate('nav_pets'),
                          ),
                          const Expanded(child: SizedBox()),
                          _buildNavItem(
                            index: 3,
                            selectedIndex: selectedIndex,
                            icon: Icons.map_outlined,
                            activeIcon: Icons.map_rounded,
                            label: AppLanguage.translate('nav_map'),
                          ),
                          _buildNavItem(
                            index: 4,
                            selectedIndex: selectedIndex,
                            icon: Icons.directions_run_outlined,
                            activeIcon: Icons.directions_run_rounded,
                            label: AppLanguage.translate('nav_walk'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // The raised centre: a rounded slab with a gradient face, not a
            // flat filled circle.
            Positioned(
              bottom: 16 + bottomInset,
              left: 0,
              right: 0,
              child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _onItemTapped(2),
                  // No BackdropFilter of its own: the bar underneath already
                  // blurs, and a second live blur costs a full extra offscreen
                  // pass on every scrolled frame.
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                        width: 76,
                        height: 70,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.accent.withValues(alpha: 0.60),
                              AppColors.accent.withValues(alpha: 0.32),
                            ],
                          ),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.38),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x52000000),
                              blurRadius: 22,
                              offset: Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.home_rounded,
                                color: AppColors.textPrimary, size: 26),
                            const SizedBox(height: 3),
                            Text(
                              AppLanguage.translate('nav_home').toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ),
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
  }) {
    final bool isSelected = selectedIndex == index;
    // Inactive items sit at 40% of the text colour, not at a solid muted grey:
    // that is what lets the active one read as lit rather than merely tinted.
    final Color color = isSelected
        ? AppColors.accent
        : AppColors.textPrimary.withValues(alpha: 0.4);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onItemTapped(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isSelected ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
