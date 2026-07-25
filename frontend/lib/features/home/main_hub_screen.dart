import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/features/album/presentation/screens/pet_detail_screen.dart';
import 'package:game_catch/features/home/home_screen.dart';
import 'package:game_catch/features/fusion/presentation/fusion_screen.dart';
import 'package:game_catch/features/home/widgets/onboarding_guide_dialog.dart';
import 'package:game_catch/core/widgets/pet_stage.dart';
import 'package:game_catch/features/home/widgets/squad_views.dart';

/// Home is a stage, not a dashboard.
///
/// The newest catch stands centred on a lit platform with no frame around it —
/// the cutout's own silhouette is the composition. Everything below is a quiet
/// row: one primary action, then sections introduced by a caption and a
/// chevron. Level and currency live in the top bar and are not repeated here.
class MainHubScreen extends StatefulWidget {
  final bool isActive;
  const MainHubScreen({super.key, this.isActive = false});

  @override
  State<MainHubScreen> createState() => _MainHubScreenState();
}

class _MainHubScreenState extends State<MainHubScreen> {
  static const Duration _payoutInterval = Duration(hours: 24);

  bool _isLoading = true;
  bool _claiming = false;

  int _meatLures = 0;
  int _level = 1;
  int _coins = 0;
  DateTime? _lastClaim;
  int _sectorsHeld = 0;
  List<Map<String, dynamic>> _pets = const [];
  SquadSort _sort = SquadSort.rarity;
  bool _sortAsc = false;
  SquadView _view = SquadView.list;

  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _loadData();
    _restoreSquadStyle();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _restoreSquadStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final view = prefs.getInt('squad_view');
    if (view != null && view >= 0 && view < SquadView.values.length && mounted) {
      setState(() => _view = SquadView.values[view]);
    }
    final sort = prefs.getInt('squad_sort');
    final asc = prefs.getBool('squad_sort_asc');
    if (mounted && (sort != null || asc != null)) {
      setState(() {
        if (sort != null && sort >= 0 && sort < SquadSort.values.length) {
          _sort = SquadSort.values[sort];
        }
        if (asc != null) _sortAsc = asc;
      });
    }
  }

  @override
  void didUpdateWidget(covariant MainHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _loadData();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;
    if (mounted) setState(() => _isLoading = true);

    try {
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select(
            'meat_lures, last_sector_reward_claim, level, coins',
          )
          .eq('id', user.id)
          .single();

      final pets = await SupabaseConfig.client
          .from('caught_animals')
          .select(
            'id, animal_type, rarity, level, experience, might, speed, charm, '
            'stat_points, cutout_photo_url, injured_until, '
            'walk_buff_type, walk_buff_value, walk_buff_until, created_at, '
            'caught_animal_translations (name, description, personality_traits, language_code)',
          )
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final sectors = await SupabaseConfig.client
          .from('v_sectors')
          .select('q')
          .eq('top_user_id', user.id)
          .gt('top_pet_count', 3)
          .eq('is_tie', false);

      if (!mounted) return;
      setState(() {
        _meatLures = profile['meat_lures'] ?? 0;
        _level = profile['level'] ?? 1;
        _coins = profile['coins'] ?? 0;
        _lastClaim = _parseTime(profile['last_sector_reward_claim']);
        _pets = List<Map<String, dynamic>>.from(pets as List);
        _sectorsHeld = (sectors as List).length;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[Home] Error loading data: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  DateTime? _parseTime(dynamic raw) =>
      raw is String ? DateTime.tryParse(raw)?.toLocal() : null;

  Pet _petFrom(Map<String, dynamic> item) {
    final language = AppLanguage.currentLanguage.value;
    final translations = item['caught_animal_translations'] as List<dynamic>?;
    dynamic translation;
    if (translations != null && translations.isNotEmpty) {
      translation = translations.firstWhere(
        (t) => t['language_code'] == language,
        orElse: () => translations.first,
      );
    }
    final type = item['animal_type'] as String? ?? 'cat';

    return Pet(
      id: item['id'],
      animalType: type,
      rarity: item['rarity'] ?? 'foundling',
      cutoutUrl: item['cutout_photo_url'] ?? '',
      name: translation?['name'] ?? AppLanguage.translate(type),
      description: translation?['description'] ?? '',
      traits: const [],
      dbCharm: item['charm'] as int?,
      dbSpeed: item['speed'] as int?,
      dbMight: item['might'] as int?,
      dbWalkBuffValue: item['walk_buff_value'] as int?,
      isBird: type == 'bird',
      injuredUntil: _parseTime(item['injured_until']),
      level: item['level'] ?? 1,
      experience: item['experience'] ?? 0,
      statPoints: item['stat_points'] ?? 0,
    );
  }

  void _openPet(Map<String, dynamic> item) {
    Navigator.push(context, PetDetailScreen.route(_petFrom(item)))
        .then((_) => _loadData());
  }

  Future<void> _claimSectorIncome() async {
    setState(() => _claiming = true);
    try {
      final result = await SupabaseConfig.client.rpc('claim_sector_rewards');
      final map = result is Map ? result : <String, dynamic>{};
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('+${map['coins_gained'] ?? 0}')),
        );
      }
      await _loadData();
    } catch (e) {
      debugPrint('[Home] Claim failed: $e');
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  // ── Derived state ──────────────────────────────────────────────────────────

  Duration get _untilPayout {
    if (_lastClaim == null) return Duration.zero;
    final left = _lastClaim!.add(_payoutInterval).difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get _incomeReady => _sectorsHeld > 0 && _untilPayout == Duration.zero;

  /// `claim_sector_rewards` pays 10 coins and 15 XP per held sector per day.
  int get _pendingCoins => _sectorsHeld * 10;
  int get _pendingXp => _sectorsHeld * 15;

  /// `fuse_pets` needs level 8, 1000 coins and five pets of one type and
  /// rarity. Showing the entry before that is showing a trap.
  bool get _fusionAvailable {
    if (_level < 8 || _coins < 1000) return false;
    final groups = <String, int>{};
    for (final p in _pets) {
      if (p['animal_type'] == 'bird') continue;
      final key = '${p['animal_type']}_${p['rarity']}';
      groups[key] = (groups[key] ?? 0) + 1;
      if (groups[key]! >= 5) return true;
    }
    return false;
  }

  bool _isInjured(Map<String, dynamic> pet) {
    final until = _parseTime(pet['injured_until']);
    return until != null && until.isAfter(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final latest = _pets.isNotEmpty ? _pets.first : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned.fill(child: _content(latest)),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _StageTuner(),
          ),
        ],
      ),
    );
  }

  Widget _content(Map<String, dynamic>? latest) {
    return RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.accent,
        backgroundColor: AppColors.surface,
        child: ListView(
          // The nav bar is translucent and the body runs beneath it, so the
          // list has to clear the bar plus its raised centre.
          padding: const EdgeInsets.only(bottom: 110),
          children: [
            if (latest != null)
              _HeroStage(
                pet: latest,
                onTap: () => _openPet(latest),
                caughtAgo: _caughtAgo(latest),
              )
            else
              const _EmptyStage(),

            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _catchButton(),
            ),

            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _SectionHeader(
                title: AppLanguage.translate('home_income_title'),
                onTap: () => _goTo(3),
              ),
            ),
            const SizedBox(height: 10),
            _incomeChips(),

            if (_pets.isNotEmpty) ...[
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _SectionHeader(
                  title: AppLanguage.translate('home_squad'),
                  onTap: () => _goTo(1),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _sortButton(),
                      const SizedBox(width: 10),
                      SquadViewToggle(current: _view, onPick: _pickView),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _squadStrip(),
            ],

            const SizedBox(height: 26),
            Center(
              child: GestureDetector(
                onTap: () => OnboardingGuideDialog.show(context),
                child: Text(
                  AppLanguage.translate('view_tutorial'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.textFaint,
                  ),
                ),
              ),
            ),
            if (_fusionAvailable) ...[
              const SizedBox(height: 14),
              Center(
                child: GestureDetector(
                  onTap: () => Navigator.push(context, FusionScreen.route())
                      .then((_) => _loadData()),
                  child: Text(
                    AppLanguage.translate('home_fusion_ready'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.accent35,
                    ),
                  ),
                ),
              ),
            ],
            // Room for the floating tuner panel.
            const SizedBox(height: 320),
          ],
        ),
      );
  }

  void _goTo(int index) => HomeScreen.selectedIndexNotifier.value = index;

  String _caughtAgo(Map<String, dynamic> pet) {
    final caught = DateTime.tryParse('${pet['created_at']}')?.toLocal();
    if (caught == null) return '';
    return '${AppLanguage.translate('home_caught_ago')} '
        '${_fmt(DateTime.now().difference(caught))} '
        '${AppLanguage.translate('home_ago')}';
  }

  /// Primary action: a plain rectangle, two lines, the only filled surface.
  Widget _catchButton() {
    final canCatch = _meatLures > 0;

    final ink = canCatch ? AppColors.background : AppColors.textMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The lures sit on the button because the button is what spends them —
        // one pip goes dark per catch. Three is the ceiling: the backend grants
        // `meat_lures: 3` and the refill timer stops once you hold three.
        _TapScale(
          onTap: () => _goTo(0),
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: canCatch ? AppColors.accent : AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            // The label stays optically centred on the button; the pips are
            // pinned to the edge so they never push it off centre.
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_camera_rounded, size: 20, color: ink),
                    const SizedBox(width: 10),
                    Text(
                      AppLanguage.translate('home_catch_cta'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ],
                ),
                // The price of a tap, stated on the control that charges it.
                Positioned(
                  right: 0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '-1',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.cookie, size: 17, color: ink),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A scrollable row of value chips — what the sectors are worth right now.
  Widget _incomeChips() {
    final chips = <Widget>[];

    if (_sectorsHeld == 0) {
      chips.add(
        _ValueChip(
          icon: Icons.hexagon_outlined,
          label: AppLanguage.translate('home_income_none'),
          tone: AppColors.textMuted,
          wide: true,
        ),
      );
    } else if (_incomeReady) {
      chips.addAll([
        _ValueChip(
          icon: Icons.monetization_on_rounded,
          label: '+$_pendingCoins',
          tone: AppColors.accent,
        ),
        _ValueChip(
          icon: Icons.auto_graph_rounded,
          label: '+$_pendingXp XP',
          tone: AppColors.success,
        ),
        _ClaimChip(busy: _claiming, onTap: _claimSectorIncome),
      ]);
    } else {
      chips.addAll([
        _ValueChip(
          icon: Icons.hexagon_outlined,
          label: '$_sectorsHeld',
          tone: AppColors.accent,
        ),
        _ValueChip(
          icon: Icons.schedule_rounded,
          label: _fmt(_untilPayout),
          tone: AppColors.textSecondary,
        ),
        _ValueChip(
          icon: Icons.monetization_on_rounded,
          label: '+$_pendingCoins',
          tone: AppColors.textMuted,
        ),
      ]);
    }

    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) => chips[i],
      ),
    );
  }

  Widget _squadStrip() {
    // The whole collection is shown; order is the user's choice. `_pets` itself
    // stays in catch order — the hero above is specifically the latest catch,
    // so it must not follow this sort.
    final shown = _sortedSquad();
    final spacing = squadSpacing(_view);

    return GridView.builder(
      // Part of Home's own scroll: the squad must never scroll sideways.
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: squadPadding(_view)),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: squadColumns(_view),
        childAspectRatio: squadAspect(_view),
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
      ),
      itemCount: shown.length,
      itemBuilder: (context, i) => SquadCard(
        view: _view,
        pet: shown[i],
        name: petName(shown[i]),
        featured: i == 0,
        injured: _isInjured(shown[i]),
        onTap: () => _openPet(shown[i]),
      ),
    );
  }

  Future<void> _pickView(SquadView view) async {
    setState(() => _view = view);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('squad_view', view.index);
  }

  List<Map<String, dynamic>> _sortedSquad() {
    final list = [..._pets];
    int byDate(Map a, Map b) =>
        '${b['created_at']}'.compareTo('${a['created_at']}');
    int byRarity(Map a, Map b) => rarityRank(b['rarity'] as String?)
        .compareTo(rarityRank(a['rarity'] as String?));
    int byLevel(Map a, Map b) =>
        ((b['level'] ?? 1) as int).compareTo((a['level'] ?? 1) as int);

    switch (_sort) {
      // Ties are broken by the next most useful key, so the order never looks
      // arbitrary inside a group of equals.
      case SquadSort.rarity:
        list.sort((a, b) {
          final r = byRarity(a, b);
          if (r != 0) return r;
          final l = byLevel(a, b);
          return l != 0 ? l : byDate(a, b);
        });
      case SquadSort.level:
        list.sort((a, b) {
          final l = byLevel(a, b);
          if (l != 0) return l;
          final r = byRarity(a, b);
          return r != 0 ? r : byDate(a, b);
        });
      case SquadSort.recent:
        list.sort(byDate);
      case SquadSort.name:
        list.sort((a, b) => petName(a)
            .toLowerCase()
            .compareTo(petName(b).toLowerCase()));
    }
    // Every comparator above is written "best first"; direction just reverses.
    final flipped = _sort == SquadSort.name ? !_sortAsc : _sortAsc;
    return flipped ? list.reversed.toList() : list;
  }

  Future<void> _pickSort(SquadSort sort, {bool flipIfSame = false}) async {
    setState(() {
      if (flipIfSame && sort == _sort) {
        _sortAsc = !_sortAsc;
      } else {
        _sort = sort;
        // Each key has an obvious "best first": rarest, highest, newest — but
        // A→Z for a name.
        _sortAsc = sort == SquadSort.name;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('squad_sort', _sort.index);
    await prefs.setBool('squad_sort_asc', _sortAsc);
  }

  /// The control the user sees: current sort plus its direction, one tap to
  /// change. A row of chips spends the whole width on options that are almost
  /// never touched, and cannot express direction at all.
  Widget _sortButton() {
    return GestureDetector(
      onTap: _openSortSheet,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _sortAsc ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 13,
            color: AppColors.textMuted,
          ),
          const SizedBox(width: 4),
          Text(
            AppLanguage.translate(squadSortKeys[_sort]!),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSortSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      barrierColor: AppColors.background.withValues(alpha: 0.6),
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: StatefulBuilder(
          builder: (sheetContext, setSheetState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppLanguage.translate('home_sort_title').toUpperCase(),
                    style: AppText.kicker
                        .copyWith(fontSize: 11, letterSpacing: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ...SquadSort.values.map((sort) {
                final active = sort == _sort;
                return ListTile(
                  dense: true,
                  title: Text(
                    AppLanguage.translate(squadSortKeys[sort]!),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active
                          ? AppColors.accent
                          : AppColors.textPrimary,
                    ),
                  ),
                  // Tapping the active row flips the direction instead of
                  // re-selecting it, so both live in one gesture.
                  trailing: active
                      ? Icon(
                          _sortAsc
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded,
                          size: 18,
                          color: AppColors.accent,
                        )
                      : null,
                  onTap: () {
                    _pickSort(sort, flipIfSame: true);
                    setSheetState(() {});
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
  String _fmt(Duration d) {
    if (d.inMinutes < 1) return '<1m';
    if (d.inHours < 1) return '${d.inMinutes}m';
    if (d.inHours < 24) return '${d.inHours}h ${d.inMinutes % 60}m';
    return '${d.inDays}d ${d.inHours % 24}h';
  }
}

// ── Shared helpers ───────────────────────────────────────────────────────────

Color rarityColor(String? rarity) => AppColors.forRarity(rarity);

/// How Your Squad is ordered.
enum SquadSort { rarity, level, recent, name }

const Map<SquadSort, String> squadSortKeys = {
  SquadSort.rarity: 'home_sort_rarity',
  SquadSort.level: 'home_sort_level',
  SquadSort.recent: 'home_sort_recent',
  SquadSort.name: 'home_sort_name',
};

/// Tier order, rarest highest. Matches the drop table in `roll_rarity`.
int rarityRank(String? rarity) {
  switch (rarity) {
    case 'phantom':
      return 4;
    case 'aristocrat':
      return 3;
    case 'explorer':
      return 2;
    case 'stray':
      return 1;
    default:
      return 0;
  }
}

String petName(Map<String, dynamic> pet) {
  final translations = pet['caught_animal_translations'] as List<dynamic>?;
  if (translations != null && translations.isNotEmpty) {
    final match = translations.firstWhere(
      (t) => t['language_code'] == AppLanguage.currentLanguage.value,
      orElse: () => translations.first,
    );
    final name = match['name'] as String?;
    if (name != null && name.isNotEmpty) return name;
  }
  return AppLanguage.translate(pet['animal_type'] as String? ?? 'cat');
}

// ── The stage ────────────────────────────────────────────────────────────────

/// The newest catch, standing on a lit platform. No card, no frame: the
/// silhouette of the animal is the composition, and the ellipse plus the
/// perspective grid give it a floor to stand on.
/// TEMPORARY: live-tunable stage proportions. Drive them from the panel at the
/// bottom of Home, then bake the chosen numbers in as defaults and delete both
/// this class and `_StageTuner`.
/// with [StageParams] once the numbers are chosen.
class _StageTuner extends StatefulWidget {
  const _StageTuner();

  @override
  State<_StageTuner> createState() => _StageTunerState();
}

class _StageTunerState extends State<_StageTuner> {
  // Collapsed by default: open, the panel covers Your Squad and everything
  // below it, which makes the rest of Home impossible to review.
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _toggle() async {
    setState(() => _open = !_open);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${stageTuningKey}_open', _open);
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final open = prefs.getBool('${stageTuningKey}_open');
    if (open != null && mounted) setState(() => _open = open);
    final raw = prefs.getString(stageTuningKey);
    if (raw == null) return;
    try {
      stageTuning.value =
          StageParams.fromMap(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(stageTuningKey);
    }
  }

  Future<void> _save(String dump) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      stageTuningKey,
      jsonEncode(stageTuning.value.toMap()),
    );
    await Clipboard.setData(ClipboardData(text: dump));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saved. Values copied to clipboard.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(stageTuningKey);
    stageTuning.value = const StageParams();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<StageParams>(
      valueListenable: stageTuning,
      builder: (context, p, _) {
        Widget row(
          String label,
          double value,
          double min,
          double max,
          StageParams Function(double) apply,
        ) {
          return SizedBox(
            height: 26,
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: Text(label,
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textSecondary)),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 2,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    child: Slider(
                      value: value.clamp(min, max),
                      min: min,
                      max: max,
                      activeColor: AppColors.accent,
                      inactiveColor: AppColors.accent18,
                      onChanged: (v) => stageTuning.value = apply(v),
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    value.toStringAsFixed(value.abs() >= 20 ? 0 : 2),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        Widget toggle(String label, bool value, ValueChanged<bool> apply) {
          return SizedBox(
            height: 26,
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: Text(label,
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textSecondary)),
                ),
                Transform.scale(
                  scale: 0.7,
                  alignment: Alignment.centerLeft,
                  child: Switch(
                    value: value,
                    activeThumbColor: AppColors.accent,
                    onChanged: apply,
                  ),
                ),
              ],
            ),
          );
        }

        final dump = 'stageHeight: ${p.stageHeight.toStringAsFixed(0)}, '
            'ringWidth: ${p.ringWidth.toStringAsFixed(3)}, '
            'ringFlatten: ${p.ringFlatten.toStringAsFixed(3)}, '
            'ringY: ${p.ringY.toStringAsFixed(3)}, '
            'subjectScale: ${p.subjectScale.toStringAsFixed(2)}, '
            'subjectDrop: ${p.subjectDrop.toStringAsFixed(2)}, '
            'gridOpacity: ${p.gridOpacity.toStringAsFixed(2)}, '
            'gridDepth: ${p.gridDepth.toStringAsFixed(0)}, '
            'gridSpread: ${p.gridSpread.toStringAsFixed(2)}, '
            'gridGlow: ${p.gridGlow.toStringAsFixed(2)}, '
            'ringDepth: ${p.ringDepth.toStringAsFixed(1)}, '
            'glow: ${p.glow.toStringAsFixed(2)}, '
            'haloStrength: ${p.haloStrength.toStringAsFixed(2)}, '
            'maskCage: ${p.maskCage}';

        return Container(
          decoration: const BoxDecoration(
            color: Color(0xF20E1D2C),
            border: Border(top: BorderSide(color: AppColors.borderGlass)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: _toggle,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            _open
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_up_rounded,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text('STAGE TUNER',
                              style:
                                  AppText.kicker.copyWith(letterSpacing: 1.4)),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _clear,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                      child: Text('reset',
                          style: TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _save(dump),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 5, horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.accent18,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(color: AppColors.borderGlass),
                      ),
                      child: const Text('Save as Defaults',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent,
                          )),
                    ),
                  ),
                ],
              ),
              if (_open) ...[
                row('height', p.stageHeight, 160, 420,
                    (v) => p.copyWith(stageHeight: v)),
                row('ring width', p.ringWidth, 0.2, 1.1,
                    (v) => p.copyWith(ringWidth: v)),
                row('ring flat', p.ringFlatten, 0.08, 0.6,
                    (v) => p.copyWith(ringFlatten: v)),
                row('ring Y', p.ringY, 0.3, 1.0, (v) => p.copyWith(ringY: v)),
                row('pet size', p.subjectScale, 0.8, 6,
                    (v) => p.copyWith(subjectScale: v)),
                row('pet drop', p.subjectDrop, -0.6, 1.2,
                    (v) => p.copyWith(subjectDrop: v)),
                row('grid alpha', p.gridOpacity, 0, 1,
                    (v) => p.copyWith(gridOpacity: v)),
                row('cage height', p.gridDepth, 20, 300,
                    (v) => p.copyWith(gridDepth: v)),
                row('cage taper', p.gridSpread, 0, 0.6,
                    (v) => p.copyWith(gridSpread: v)),
                row('cage glow', p.gridGlow, 0, 1.2,
                    (v) => p.copyWith(gridGlow: v)),
                row('ring depth', p.ringDepth, 0, 20,
                    (v) => p.copyWith(ringDepth: v)),
                row('floor glow', p.glow, 0, 1, (v) => p.copyWith(glow: v)),
                row('halo', p.haloStrength, 0, 1.5,
                    (v) => p.copyWith(haloStrength: v)),
                toggle('mask cage', p.maskCage,
                    (v) => stageTuning.value = p.copyWith(maskCage: v)),
                const SizedBox(height: 6),
                SelectableText(
                  dump,
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1.4,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HeroStage extends StatelessWidget {
  final Map<String, dynamic> pet;
  final String caughtAgo;
  final VoidCallback onTap;

  const _HeroStage({
    required this.pet,
    required this.caughtAgo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final url = pet['cutout_photo_url'] as String?;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          // Home's stage is the app's accent; a pet's own profile shows the
          // same stage in that pet's rarity colour.
          PetStage(url: url, tone: AppColors.accent),
          const SizedBox(height: 6),
          Text(
            AppLanguage.translate('home_last_catch').toUpperCase(),
            style: AppText.kicker.copyWith(fontSize: 12, letterSpacing: 1.4),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              petName(pet),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                height: 1.15,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppLanguage.translate(pet['rarity'] as String? ?? 'foundling'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: rarityColor(pet['rarity'] as String?),
            ),
          ),
          if (caughtAgo.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(caughtAgo, style: AppText.meta.copyWith(fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

/// The hero photo, framed on the subject rather than shown whole.
///
/// The stored cutouts are not clean portraits: they carry transparent margins
/// of arbitrary size and often a hard straight edge where background removal
/// clipped the frame. Fitting the whole file (`contain`) puts every one of
/// those defects on the largest surface of the app. Cropping to the head and
/// chest with `cover`, then dissolving the bottom edge into the platform light,
/// hides the artefacts and gives every animal the same framing.
/// Resolved cutout: the decoded image plus the bounding box of its opaque
/// pixels. Cutouts arrive with arbitrary transparent margins, so laying them
/// the same pixels.

class _EmptyStage extends StatelessWidget {
  const _EmptyStage();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const PetStage(url: null, tone: AppColors.accent),
        const SizedBox(height: 6),
        Text(
          AppLanguage.translate('home_start_here').toUpperCase(),
          style: AppText.kicker.copyWith(fontSize: 12, letterSpacing: 1.4),
        ),
        const SizedBox(height: 8),
        Text(
          AppLanguage.translate('home_first_catch'),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Text(
            AppLanguage.translate('home_first_catch_sub'),
            textAlign: TextAlign.center,
            style: AppText.body,
          ),
        ),
      ],
    );
  }
}

// ── Sections ─────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  /// Sits between the caption and the chevron, and keeps its own taps.
  final Widget? trailing;

  const _SectionHeader({
    required this.title,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Text(
              title.toUpperCase(),
              style: AppText.kicker.copyWith(fontSize: 12, letterSpacing: 1.2),
            ),
          ),
        ),
        if (trailing != null) ...[
          trailing!,
          const SizedBox(width: 10),
        ],
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: const Icon(Icons.chevron_right_rounded,
              size: 20, color: AppColors.textFaint),
        ),
      ],
    );
  }
}

class _ValueChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color tone;
  final bool wide;

  const _ValueChip({
    required this.icon,
    required this.label,
    required this.tone,
    this.wide = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: wide ? 300 : 220),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderGlass),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 15, color: tone),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: wide ? 12.5 : 16,
                fontWeight: wide ? FontWeight.w500 : FontWeight.w700,
                color: wide ? AppColors.textMuted : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClaimChip extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;

  const _ClaimChip({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _TapScale(
      onTap: busy ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            AppLanguage.translate('home_claim'),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.background,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.yr-tap-tile:active { transform: scale(0.96) }`.
class _TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _TapScale({required this.child, this.onTap});

  @override
  State<_TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<_TapScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}
