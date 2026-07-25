import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/silhouette_glow.dart';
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
          // Background subtle gradient
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.background,
                    rarityColor.withOpacity(0.04),
                    AppColors.background,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          
          // Content
          SafeArea(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Top header spacing
                const SliverToBoxAdapter(
                  child: SizedBox(height: 56),
                ),
                
                // Interactive Pet Image
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: InteractivePetImage(
                      petId: widget.pet.id,
                      cutoutUrl: widget.pet.cutoutUrl,
                      rarityColor: rarityColor,
                      animalType: widget.pet.animalType,
                      isBird: widget.pet.isBird,
                    ),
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
                        
                        // Rarity Badge
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: rarityColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: rarityColor.withOpacity(0.7), width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: rarityColor.withOpacity(0.2),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: Text(
                              AppLanguage.translate(widget.pet.rarity.toLowerCase()).toUpperCase(),
                              style: TextStyle(
                                color: rarityColor,
                                fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  letterSpacing: 1.5,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),

                        // Walk Readiness Cooldown Status Badge
                        _buildWalkCooldownStatus(),
                        const SizedBox(height: 24),

                        // Experience Progress Bar (New!)
                        _buildExperienceProgress(),
                        const SizedBox(height: 24),

                        // Battle Statistics (New!)
                        _buildBattleStatistics(),
                        const SizedBox(height: 28),
                        
                        // Characteristics Section (only for Ground Pets: Cats & Dogs)
                        if (!widget.pet.isBird) ...[
                          Text(
                            AppLanguage.translate('details').toUpperCase(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              color: AppColors.textSecondary,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const Divider(color: AppColors.surfaceLight, height: 16, thickness: 1),
                          const SizedBox(height: 8),

                          // Stat Points Available Banner
                          if (_statPoints > 0) ...[
                            _buildAvailablePointsBanner(),
                            const SizedBox(height: 16),
                          ],
                          
                          // Characteristics Bars
                          _buildStatBar(
                            AppLanguage.translate('charm'),
                            _charm,
                            Colors.pinkAccent,
                            onIncrement: _statPoints > 0 
                                ? () => setState(() { _charm++; _statPoints--; }) 
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _buildStatBar(
                            AppLanguage.translate('speed'),
                            _speed,
                            Colors.cyanAccent,
                            onIncrement: _statPoints > 0 
                                ? () => setState(() { _speed++; _statPoints--; }) 
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _buildStatBar(
                            AppLanguage.translate('might'),
                            _might,
                            Colors.orangeAccent,
                            onIncrement: _statPoints > 0 
                                ? () => setState(() { _might++; _statPoints--; }) 
                                : null,
                          ),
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
                              AppLanguage.currentLanguage.value == 'ru' ? 'СОХРАНИТЬ УЛУЧШЕНИЯ' : 'SAVE UPGRADES',
                              style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold),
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
              '✅ ГОТОВ К ПРОГУЛКЕ',
              style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBar(String name, int value, Color color, {VoidCallback? onIncrement}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              name,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$value / 100',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontFamily: 'monospace',
                  ),
                ),
                if (onIncrement != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onIncrement,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.greenAccent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, size: 10, color: Colors.black),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: value / 100,
            minHeight: 6,
            backgroundColor: AppColors.surfaceLight,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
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
                AppLanguage.translate('tactical_air_support').toUpperCase(),
                style: const TextStyle(
                  fontFamily: 'monospace',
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
                        fontFamily: 'monospace',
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

  Widget _buildExperienceProgress() {
    final double fraction = (_experience / widget.pet.experienceNeeded).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.stars_rounded, color: Colors.amber, size: 20),
            const SizedBox(width: 8),
            Text(
              '${AppLanguage.currentLanguage.value == 'ru' ? 'УРОВЕНЬ' : 'LEVEL'} $_level',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.amber,
              ),
            ),
            const Spacer(),
            Text(
              '$_experience / ${widget.pet.experienceNeeded} XP',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _showLevelSystemPopup,
              child: const Icon(
                Icons.info_outline_rounded,
                color: AppColors.textSecondary,
                size: 18,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            backgroundColor: AppColors.surface,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.amber),
          ),
        ),
      ],
    );
  }

  Widget _buildBattleStatistics() {
    final totalBattles = widget.pet.battlesWon + widget.pet.battlesLost;
    final totalDefends = widget.pet.defendsWon + widget.pet.defendsLost;
    final totalAll = totalBattles + totalDefends;
    final winsAll = widget.pet.battlesWon + widget.pet.defendsWon;
    final double winRate = totalAll > 0 ? (winsAll / totalAll) * 100 : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.textSecondary.withOpacity(0.05),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              const Icon(Icons.shield_outlined, color: AppColors.accent, size: 20),
              const SizedBox(width: 8),
              Text(
                AppLanguage.currentLanguage.value == 'ru'
                    ? 'БАТАЛЬНАЯ СТАТИСТИКА'
                    : 'BATTLE STATISTICS',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accent,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main Stats Row
          Row(
            children: [
              // Win Rate Radial Gauge
              Container(
                width: 76,
                height: 76,
                margin: const EdgeInsets.only(right: 20),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: CircularProgressIndicator(
                        value: totalAll > 0 ? (winsAll / totalAll) : 0.0,
                        backgroundColor: AppColors.background,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          totalAll == 0 
                              ? Colors.grey 
                              : winRate >= 50.0 ? Colors.greenAccent : Colors.redAccent
                        ),
                        strokeWidth: 6,
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          totalAll == 0 ? '-' : '${winRate.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          AppLanguage.currentLanguage.value == 'ru' ? 'ПОБЕДЫ' : 'WIN RATE',
                          style: TextStyle(
                            fontSize: 6.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary.withOpacity(0.8),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Offense and Defense Stats columns
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // Offense Column (Attack)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.flash_on, color: Colors.orangeAccent, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                AppLanguage.currentLanguage.value == 'ru' ? 'Атака' : 'Offense',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${AppLanguage.currentLanguage.value == 'ru' ? 'Побед' : 'Won'}: ${widget.pet.battlesWon}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Colors.greenAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${AppLanguage.currentLanguage.value == 'ru' ? 'Пораж' : 'Lost'}: ${widget.pet.battlesLost}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Container(
                      width: 1,
                      height: 48,
                      color: AppColors.textSecondary.withOpacity(0.1),
                    ),
                    const SizedBox(width: 12),

                    // Defense Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.security, color: Colors.cyanAccent, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                AppLanguage.currentLanguage.value == 'ru' ? 'Оборона' : 'Defense',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${AppLanguage.currentLanguage.value == 'ru' ? 'Отражено' : 'Saved'}: ${widget.pet.defendsWon}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Colors.greenAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${AppLanguage.currentLanguage.value == 'ru' ? 'Пробито' : 'Failed'}: ${widget.pet.defendsLost}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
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
                fontFamily: 'monospace',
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

  void _showLevelSystemPopup() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.accent, width: 0.5),
          ),
          title: Text(
            AppLanguage.currentLanguage.value == 'ru' ? 'СИСТЕМА ПРОКАЧКИ' : 'LEVELING SYSTEM',
            style: const TextStyle(
              fontFamily: 'monospace',
              color: AppColors.accent,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            AppLanguage.currentLanguage.value == 'ru'
                ? '• Максимальный уровень: 30.\n'
                  '• Каждый новый уровень требует больше опыта (+150 XP за уровень).\n'
                  '• Повышение уровня дает 3 Очка Характеристик.\n'
                  '• Очки характеристик распределяются вручную кнопкой "+" у шкал статов.'
                : '• Maximum level cap: 30.\n'
                  '• Experience needed increases by 150 XP per level.\n'
                  '• Every level up awards 3 Stat Points.\n'
                  '• Use the "+" buttons to manually assign points and boost stats.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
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

class InteractivePetImage extends StatefulWidget {
  final String petId;
  final String cutoutUrl;
  final Color rarityColor;
  final String animalType;
  final bool isBird;

  const InteractivePetImage({
    super.key,
    required this.petId,
    required this.cutoutUrl,
    required this.rarityColor,
    required this.animalType,
    required this.isBird,
  });

  @override
  State<InteractivePetImage> createState() => _InteractivePetImageState();
}

class _InteractivePetImageState extends State<InteractivePetImage> {
  double _rotationX = 0;
  double _rotationY = 0;
  bool _isPanning = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (_) {
        setState(() {
          _isPanning = true;
        });
      },
      onPanUpdate: (details) {
        setState(() {
          // Calculate rotation change based on pan speed and direction
          _rotationY += details.delta.dx * 0.004;
          _rotationX -= details.delta.dy * 0.004;
          
          // Clamp values to prevent extreme tilt
          _rotationX = _rotationX.clamp(-0.4, 0.4);
          _rotationY = _rotationY.clamp(-0.4, 0.4);
        });
      },
      onPanEnd: (_) {
        setState(() {
          _isPanning = false;
          _rotationX = 0;
          _rotationY = 0;
        });
      },
      onDoubleTap: () {
        setState(() {
          _rotationX = 0;
          _rotationY = 0;
        });
      },
      child: AnimatedContainer(
        duration: _isPanning ? Duration.zero : const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001) // perspective
          ..rotateX(_rotationX)
          ..rotateY(_rotationY),
        transformAlignment: Alignment.center,
        child: Container(
          width: double.infinity,
          height: 320,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: widget.rarityColor.withOpacity(0.4),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.rarityColor.withOpacity(0.2),
                blurRadius: 30,
                spreadRadius: 2,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                // Inner radial lighting matching rarity color
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          widget.rarityColor.withOpacity(0.15),
                          Colors.transparent,
                        ],
                        radius: 0.8,
                      ),
                    ),
                  ),
                ),
                
                // Main Cutout Image with Silhouette Glow Outline
                Center(
                  child: Hero(
                    tag: 'pet_image_${widget.petId}',
                    child: Padding(
                      padding: const EdgeInsets.all(28.0),
                      child: SilhouetteGlow(
                        imageUrl: widget.cutoutUrl,
                        glowColor: widget.rarityColor,
                      ),
                    ),
                  ),
                ),
                
                // Animal Type Badge
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.background.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.textSecondary.withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.isBird ? Icons.air : Icons.pets,
                          size: 12,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppLanguage.translate(
                            widget.animalType.toLowerCase() == 'cat' 
                                ? 'cats' 
                                : (widget.animalType.toLowerCase() == 'dog' ? 'dogs' : 'birds')
                          ).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            color: AppColors.textPrimary,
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
    );
  }
}
