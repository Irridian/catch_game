import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';

/// Slim game header: a level medallion with its XP ring on the left, the
/// player's currencies and settings on the right.
///
/// Replaces the two-row [TopBarHeader] chrome. It listens to the same
/// [TopBarHeader.refreshTrigger] so the screens that bump that counter after a
/// catch, a walk or a battle keep refreshing the numbers.
class GameHeader extends StatefulWidget implements PreferredSizeWidget {
  final VoidCallback? onSettingsTap;

  const GameHeader({super.key, this.onSettingsTap});

  @override
  State<GameHeader> createState() => _GameHeaderState();

  @override
  Size get preferredSize => const Size.fromHeight(60);
}

class _GameHeaderState extends State<GameHeader> {
  int _level = 1;
  int _experience = 0;
  int _grainLures = 0;
  int _meatLures = 0;

  @override
  void initState() {
    super.initState();
    _load();
    TopBarHeader.refreshTrigger.addListener(_load);
  }

  @override
  void dispose() {
    TopBarHeader.refreshTrigger.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;
    try {
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('level, experience, grain_lures, meat_lures')
          .eq('id', user.id)
          .single();
      if (!mounted) return;
      setState(() {

        _level = profile['level'] ?? 1;
        _experience = profile['experience'] ?? 0;
        _grainLures = profile['grain_lures'] ?? 0;
        _meatLures = profile['meat_lures'] ?? 0;
      });
    } catch (e) {
      debugPrint('[GameHeader] Error loading counters: $e');
    }
  }

  /// Same curve the old header used, so the bar agrees with the profile sheet.
  int _xpForLevel(int lvl) {
    if (lvl <= 1) return 0;
    final prev = lvl - 1;
    return 200 * prev + 350 * prev * (prev - 1) ~/ 2;
  }

  double get _levelProgress {
    final from = _xpForLevel(_level);
    final to = _xpForLevel(_level + 1);
    final span = to - from;
    if (span <= 0) return 1;
    return ((_experience - from) / span).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 60,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
          child: Row(
            children: [
              _LevelBadge(level: _level, progress: _levelProgress),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppLanguage.translate('home_stat_level')} $_level',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(
                      width: 96,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: LinearProgressIndicator(
                          value: _levelProgress,
                          minHeight: 3,
                          backgroundColor: AppColors.accent18,
                          valueColor:
                              const AlwaysStoppedAnimation(AppColors.accent),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Lures, not coins: this bar is about what a catch costs, and
              // coins are not spent anywhere on this screen.
              // The lure colours the rest of the game already uses:
              // `map_screen.dart` draws meat orange and grain light green.
              _CurrencyChip(
                icon: Icons.cookie,
                value: '$_meatLures',
                tone: Colors.orangeAccent,
              ),
              const SizedBox(width: 8),
              _CurrencyChip(
                icon: Icons.grain,
                value: '$_grainLures',
                tone: Colors.lightGreen,
              ),
              IconButton(
                onPressed: widget.onSettingsTap,
                icon: const Icon(Icons.settings_rounded,
                    size: 22, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Level number inside its own progress ring.
class _LevelBadge extends StatelessWidget {
  final int level;
  final double progress;

  const _LevelBadge({required this.level, required this.progress});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 2,
              backgroundColor: AppColors.accent18,
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            ),
          ),
          Text(
            '$level',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color tone;

  const _CurrencyChip({
    required this.icon,
    required this.value,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.borderGlass),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 12, color: tone),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
