import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/pet_stage.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';

class PetDetailScreen extends StatefulWidget {
  final Pet pet;

  const PetDetailScreen({super.key, required this.pet});

  static Route route(Pet pet) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => PetDetailScreen(pet: pet),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final scale = Tween<double>(begin: 0.92, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        );
        final fade = CurvedAnimation(parent: animation, curve: Curves.easeIn);
        return FadeTransition(
          opacity: fade,
          child: ScaleTransition(
            scale: scale,
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<PetDetailScreen> createState() => _PetDetailScreenState();
}

class _Kpi {
  final IconData icon;
  final String label;
  final String value;

  /// Reserved for cells that carry a verdict rather than a plain figure.
  final Color? tint;

  // ignore: unused_element_parameter
  const _Kpi(this.icon, this.label, this.value, {this.tint});
}

class _PetDetailScreenState extends State<PetDetailScreen> {
  late int _level;
  late int _experience;
  late int _statPoints;
  late int _might;
  late int _speed;
  late int _charm;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _level = widget.pet.level;
    _experience = widget.pet.experience;
    _statPoints = widget.pet.statPoints;
    _might = widget.pet.might;
    _speed = widget.pet.speed;
    _charm = widget.pet.charm;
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

  @override
  Widget build(BuildContext context) {
    final Color rarityColor = _getRarityColor(widget.pet.rarity);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Content
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Top header spacing
                const SliverToBoxAdapter(
                  child: SizedBox(height: 56),
                ),
                
                // The same lit stage Home uses for the latest catch, lit in
                // this pet's own rarity colour instead of the app accent.
                SliverToBoxAdapter(
                  child: PetStage(
                    url: widget.pet.cutoutUrl,
                    tone: rarityColor,
                    animateCage: true,
                  ),
                ),
                
                // Pet Info Details
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Name and Type
                        Center(
                          child: Text(
                            widget.pet.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        
                        // Rarity, walk readiness and the XP bar all live inside
                        // the KPI card now, the way the reference groups a
                        // book's badges, figures and progress in one panel.
                        _buildKpiStrip(),
                        const SizedBox(height: 20),

                        // Battle Statistics (New!)
                        _buildBattleStatistics(),
                        const SizedBox(height: 28),
                        
                        // Characteristics Section (only for Ground Pets: Cats & Dogs)
                        if (!widget.pet.isBird) ...[
                          Text(
                            AppLanguage.translate('details'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _statTile(
                                    AppLanguage.translate('charm'),
                                    _charm,
                                    Colors.pinkAccent,
                                    Icons.favorite_rounded,
                                    onIncrement: _statPoints > 0
                                        ? () => setState(() {
                                              _charm++;
                                              _statPoints--;
                                            })
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _statTile(
                                    AppLanguage.translate('speed'),
                                    _speed,
                                    Colors.cyanAccent,
                                    Icons.bolt_rounded,
                                    onIncrement: _statPoints > 0
                                        ? () => setState(() {
                                              _speed++;
                                              _statPoints--;
                                            })
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _statTile(
                                    AppLanguage.translate('might'),
                                    _might,
                                    Colors.orangeAccent,
                                    Icons.fitness_center_rounded,
                                    onIncrement: _statPoints > 0
                                        ? () => setState(() {
                                              _might++;
                                              _statPoints--;
                                            })
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_statPoints > 0) ...[
                            const SizedBox(height: 12),
                            _buildAvailablePointsBanner(),
                          ],
                        ] else ...[
                          _buildAerialSupportBonus(rarityColor),
                        ],

                        // Save upgrades button (New!)
                        if (_statPoints < widget.pet.statPoints) ...[
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.greenAccent,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _isSaving ? null : _saveUpgrades,
                            icon: _isSaving 
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                                : const Icon(Icons.save_rounded, size: 18),
                            label: Text(
                              AppLanguage.currentLanguage.value == 'ru' ? 'Сохранить улучшения' : 'Save Upgrades',
                            ),
                          ),
                        ],
                        
                        const SizedBox(height: 28),
                        
                        // Description
                        if (widget.pet.description.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.textSecondary.withOpacity(0.05),
                              ),
                            ),
                            child: Text(
                              widget.pet.description,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                height: 1.5,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                        
                        // Traits / Tags
                        if (widget.pet.traits.isNotEmpty) ...[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: widget.pet.traits.map((trait) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLight,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: rarityColor.withOpacity(0.2),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  trait,
                                  style: TextStyle(
                                    color: rarityColor.withOpacity(0.9),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Back Button
          Positioned(
            top: 20,
            left: 16,
            child: SafeArea(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface.withOpacity(0.8),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.textSecondary.withOpacity(0.2),
                  ),
                ),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Mirrors the reference card exactly: badges across the top, the figures in
  /// the middle, and the progress bar with its two readings at the foot.
  Widget _buildKpiStrip() {
    final battles = widget.pet.battlesWon +
        widget.pet.battlesLost +
        widget.pet.defendsWon +
        widget.pet.defendsLost;
    final wins = widget.pet.battlesWon + widget.pet.defendsWon;
    final winRate = battles > 0 ? (wins / battles * 100).round() : 0;
    final needed = widget.pet.experienceNeeded;
    final rarityColor = _getRarityColor(widget.pet.rarity);

    return _kpiCard(
      header: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: rarityColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: rarityColor.withValues(alpha: 0.5)),
            ),
            child: Text(
              AppLanguage.translate(widget.pet.rarity.toLowerCase()),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: rarityColor,
              ),
            ),
          ),
          Flexible(child: _buildWalkCooldownStatus()),
        ],
      ),
      cells: [
        _Kpi(Icons.military_tech_rounded,
            AppLanguage.translate('home_stat_level'), '$_level'),
        _Kpi(Icons.bolt_rounded, 'XP', '$_experience'),
        _Kpi(Icons.shield_rounded, AppLanguage.translate('battles'), '$battles'),
        _Kpi(Icons.emoji_events_rounded, AppLanguage.translate('win_rate'),
            battles > 0 ? '$winRate%' : '—'),
      ],
      footer: _kpiFooter(
        value: needed > 0 ? _experience / needed : 0,
        left: '$_experience / $needed XP',
        right: '${needed > 0 ? (_experience / needed * 100).round() : 0}%',
      ),
    );
  }

  /// The Booklytics KPI card: one dark panel, and inside it a strip of bare
  /// cells — figure on top, small muted caption under it, split by hairlines.
  /// The cells carry no fill or border of their own; the card is the container.
  Widget _kpiCard({
    Widget? header,
    required List<_Kpi> cells,

    /// Replaces the cell strip when a section needs its own middle.
    Widget? body,
    Widget? footer,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderGlass),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (header != null) ...[header, const SizedBox(height: 16)],
          if (body != null)
            body
          else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cells.length; i++)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: i == 0
                          ? null
                          : const BoxDecoration(
                              border: Border(
                                left:
                                    BorderSide(color: AppColors.borderGlass),
                              ),
                            ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            cells[i].value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                              color: cells[i].tint ?? AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            cells[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 16), footer],
        ],
      ),
    );
  }

  /// The card's foot: a full-width bar with its two readings underneath, the
  /// way the reference puts pages read against the total.
  Widget _kpiFooter({
    required double value,
    required String left,
    required String right,
    Color? tint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: AppColors.background,
            valueColor:
                AlwaysStoppedAnimation<Color>(tint ?? AppColors.accent),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(left,
                style:
                    const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            Text(right,
                style:
                    const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ],
        ),
      ],
    );
  }

  Widget _buildWalkCooldownStatus() {
    final currentUser = SupabaseConfig.client.auth.currentUser;
    final bool isOwnPet = widget.pet.userId == null || widget.pet.userId == currentUser?.id;
    if (!isOwnPet) {
      return const SizedBox.shrink();
    }

    final DateTime? injuredUntil = widget.pet.injuredUntil;
    final bool isInjured = injuredUntil != null && injuredUntil.isAfter(DateTime.now());

    if (isInjured) {
      final int remainingSec = injuredUntil.difference(DateTime.now()).inSeconds;
      final int mins = remainingSec ~/ 60;
      final int secs = remainingSec % 60;
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.redAccent.withOpacity(0.15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.redAccent, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.healing, color: Colors.redAccent, size: 18),
              const SizedBox(width: 8),
              Text(
                '🤕 ТРАВМА: ${mins}м ${secs}с',
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final DateTime? lastWalkTime = widget.pet.lastWalkTime;
    final bool isResting = widget.pet.isResting;

    if (isResting && lastWalkTime != null) {
      final Duration restDurationLeft = const Duration(hours: 24) - DateTime.now().toUtc().difference(lastWalkTime.toUtc());
      if (!restDurationLeft.isNegative) {
        final int hours = restDurationLeft.inHours;
        final int mins = restDurationLeft.inMinutes % 60;
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.orangeAccent.withOpacity(0.15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.orangeAccent, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_outlined, color: Colors.orangeAccent, size: 18),
              const SizedBox(width: 8),
              Text(
                '⏳ ОТДЫХАЕТ: ${hours}ч ${mins}м',
                style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ),
      );
      }
    }

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.accent.withOpacity(0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.accent, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.directions_walk, color: AppColors.accent, size: 18),
            SizedBox(width: 8),
            Text(
              'Готов к прогулке',
              style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAerialSupportBonus(Color rarityColor) {
    const boostIcon = Icons.air_rounded;
    const boostColor = Colors.cyanAccent;

    final int buffVal = widget.pet.birdBuffValue;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.05),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.air, size: 16, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                AppLanguage.translate('tactical_air_support'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: boostColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: boostColor.withOpacity(0.3)),
                ),
                child: const Icon(boostIcon, color: boostColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppLanguage.translate('squad_buff').toUpperCase()} +$buffVal%',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: boostColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppLanguage.currentLanguage.value == 'ru'
                          ? 'Пассивное усиление наземных питомцев в бою (+1%–15% по рангу).'
                          : 'Passive bonus to ground squad in combat (+1%–15% by rank).',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The full battle record — the win-rate dial plus the offence and defence
  /// breakdown — laid out in KPI cards instead of the old bordered panel.
  Widget _buildBattleStatistics() {
    final isRu = AppLanguage.currentLanguage.value == 'ru';
    final total = widget.pet.battlesWon +
        widget.pet.battlesLost +
        widget.pet.defendsWon +
        widget.pet.defendsLost;
    final wins = widget.pet.battlesWon + widget.pet.defendsWon;
    final rate = total > 0 ? wins / total : 0.0;
    final verdict = total == 0
        ? AppColors.textFaint
        : rate >= 0.5
            ? AppColors.success
            : AppColors.error;

    return _kpiCard(
      header: Row(
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.accent, size: 18),
          const SizedBox(width: 8),
          Text(
            isRu ? 'Статистика боёв' : 'Battle Statistics',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
      cells: const [],
      body: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _battleSide(
                icon: Icons.flash_on_rounded,
                title: isRu ? 'Атака' : 'Offense',
                won: widget.pet.battlesWon,
                lost: widget.pet.battlesLost,
                wonLabel: isRu ? 'побед' : 'won',
                lostLabel: isRu ? 'пораж.' : 'lost',
              ),
            ),
            const VerticalDivider(
              width: 25,
              thickness: 1,
              color: AppColors.borderGlass,
            ),
            Expanded(
              child: _battleSide(
                icon: Icons.security_rounded,
                title: isRu ? 'Оборона' : 'Defense',
                won: widget.pet.defendsWon,
                lost: widget.pet.defendsLost,
                wonLabel: isRu ? 'отраж.' : 'saved',
                lostLabel: isRu ? 'пробито' : 'failed',
              ),
            ),
          ],
        ),
      ),
      footer: _kpiFooter(
        value: rate,
        left: '$wins ${isRu ? 'из' : 'of'} $total ${isRu ? 'побед' : 'wins'}',
        right: total == 0 ? '—' : '${(rate * 100).round()}%',
        tint: verdict,
      ),
    );
  }

  /// A characteristic as a tile: icon, the figure, its name, and a track for
  /// how far it is along the 100 ceiling. The increment sits on the tile so it
  /// only appears where there is a point to spend.
  Widget _statTile(String name, int value, Color color, IconData icon,
      {VoidCallback? onIncrement}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderGlass),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              if (onIncrement != null)
                Positioned(
                  right: -14,
                  top: -6,
                  child: GestureDetector(
                    onTap: onIncrement,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add,
                          size: 10, color: AppColors.background),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: value / 100,
              minHeight: 4,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  /// One half of the battle card: heading, the pair of figures, and a bar whose
  /// green share is the wins — the losses are the track behind it.
  Widget _battleSide({
    required IconData icon,
    required String title,
    required int won,
    required int lost,
    required String wonLabel,
    required String lostLabel,
  }) {
    final total = won + lost;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.textMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('$won',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: AppColors.success,
                )),
            const Text('  ·  ',
                style: TextStyle(fontSize: 13, color: AppColors.textFaint)),
            Text('$lost',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: AppColors.error,
                )),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          '$wonLabel · $lostLabel',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppColors.textFaint),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: LinearProgressIndicator(
            value: total > 0 ? won / total : 0,
            minHeight: 4,
            backgroundColor: AppColors.error.withValues(alpha: 0.35),
            valueColor: const AlwaysStoppedAnimation(AppColors.success),
          ),
        ),
      ],
    );
  }

  Widget _buildAvailablePointsBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.greenAccent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.3), width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.add_circle, color: Colors.greenAccent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLanguage.currentLanguage.value == 'ru'
                  ? 'ДОСТУПНЫ ОЧКИ ХАРАКТЕРИСТИК: $_statPoints'
                  : 'AVAILABLE STAT POINTS: $_statPoints',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.greenAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveUpgrades() async {
    setState(() => _isSaving = true);
    try {
      await SupabaseConfig.client
          .from('caught_animals')
          .update({
            'might': _might,
            'speed': _speed,
            'charm': _charm,
            'stat_points': _statPoints,
          })
          .eq('id', widget.pet.id);

      TopBarHeader.refreshTrigger.value++;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLanguage.currentLanguage.value == 'ru'
                ? 'Характеристики питомца успешно сохранены!'
                : 'Pet stats saved successfully!'),
            backgroundColor: Colors.green.shade800,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('[PetDetailScreen] Failed to save stats: $e');
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLanguage.currentLanguage.value == 'ru'
                ? 'Ошибка при сохранении!'
                : 'Error saving stats!'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
}

