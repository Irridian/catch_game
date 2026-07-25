import 'dart:math';
import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/silhouette_glow.dart';
import 'package:game_catch/features/album/presentation/screens/pet_detail_screen.dart';
import 'package:game_catch/features/album/presentation/widgets/pulsating_help_icon.dart';

class FlipCardWidget extends StatefulWidget {
  final String? id;
  final String? animalType;
  final String name;
  final String description;
  final List<String> traits;
  final String cutoutUrl;
  final Color rarityColor;
  final String rarityLabel;
  final int charm;
  final int speed;
  final int might;
  final bool isBird;
  final int level;
  final int experience;
  final int statPoints;
  final int battlesWon;
  final int battlesLost;
  final int defendsWon;
  final int defendsLost;
  final DateTime? lastWalkTime;

  const FlipCardWidget({
    super.key,
    this.id,
    this.animalType,
    required this.name,
    required this.description,
    required this.traits,
    required this.cutoutUrl,
    required this.rarityColor,
    required this.rarityLabel,
    required this.charm,
    required this.speed,
    required this.might,
    this.isBird = false,
    this.level = 1,
    this.experience = 0,
    this.statPoints = 0,
    this.battlesWon = 0,
    this.battlesLost = 0,
    this.defendsWon = 0,
    this.defendsLost = 0,
    this.lastWalkTime,
  });

  @override
  State<FlipCardWidget> createState() => _FlipCardWidgetState();
}

class _FlipCardWidgetState extends State<FlipCardWidget> {
  bool _displayFront = true;
  double _angle = 0.0;

  void _flipCard() {
    setState(() {
      _angle = _displayFront ? pi : 0.0;
      _displayFront = !_displayFront;
    });
  }

  @override
  Widget build(BuildContext context) {
    final showHelpButton = widget.id != null && widget.animalType != null;

    Widget cardContent = GestureDetector(
      onTap: _flipCard,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: _angle),
        duration: const Duration(milliseconds: 600),
        builder: (context, val, child) {
          // Определяем, какую сторону карточки рендерить
          final bool isFront = val < (pi / 2);
          
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001) // Перспектива 3D
              ..rotateY(val),
            child: isFront 
              ? _buildFrontCard() 
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(pi), // Поворачиваем контент обратно, чтобы он не был отзеркален
                  child: widget.isBird ? _buildBirdBackCard() : _buildBackCard(),
                ),
          );
        },
      ),
    );

    if (!showHelpButton) {
      return cardContent;
    }

    return Stack(
      children: [
        cardContent,
        Positioned(
          top: 10,
          right: 10,
          child: PulsatingHelpIcon(
            glowColor: widget.rarityColor,
            onTap: () {
              final pet = Pet(
                id: widget.id!,
                name: widget.name,
                description: widget.description,
                traits: widget.traits,
                cutoutUrl: widget.cutoutUrl,
                rarity: widget.rarityLabel,
                dbCharm: widget.charm,
                dbSpeed: widget.speed,
                dbMight: widget.might,
                isBird: widget.isBird,
                animalType: widget.animalType!,
                level: widget.level,
                experience: widget.experience,
                statPoints: widget.statPoints,
                battlesWon: widget.battlesWon,
                battlesLost: widget.battlesLost,
                defendsWon: widget.defendsWon,
                defendsLost: widget.defendsLost,
                lastWalkTime: widget.lastWalkTime,
              );
              Navigator.push(
                context,
                PetDetailScreen.route(pet),
              );
            },
          ),
        ),
      ],
    );
  }

  // Лицевая сторона карточки (Cutout фото кота/собаки/птицы + Имя)
  Widget _buildFrontCard() {
    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: widget.rarityColor.withOpacity(0.5),
            width: 1.5,
          ),
          gradient: LinearGradient(
            colors: [
              AppColors.surface,
              widget.rarityColor.withOpacity(0.05),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Изображение с красивой анимированной обводкой силуэта
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                child: Container(
                  color: AppColors.surfaceLight,
                  padding: const EdgeInsets.all(12),
                  child: SilhouetteGlow(
                    imageUrl: widget.cutoutUrl,
                    glowColor: widget.rarityColor,
                  ),
                ),
              ),
            ),
            // Информация внизу
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: widget.rarityColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          AppLanguage.translate(widget.rarityLabel.toLowerCase()).toUpperCase(),
                          style: TextStyle(
                            color: widget.rarityColor,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (widget.isBird)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.accent.withOpacity(0.3), width: 0.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.air, size: 8, color: AppColors.accent),
                              const SizedBox(width: 2),
                              Text(
                                AppLanguage.translate('companion').toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.accent,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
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
    );
  }

  // Обратная сторона карточки (Статы + Описание + Теги)
  Widget _buildBackCard() {
    return Card(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: widget.rarityColor.withOpacity(0.3),
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // 1. Характеристики (Stats)
            Column(
              children: [
                _buildStatBar(AppLanguage.translate('charm'), widget.charm, Colors.pinkAccent),
                const SizedBox(height: 8),
                _buildStatBar(AppLanguage.translate('speed'), widget.speed, Colors.cyanAccent),
                const SizedBox(height: 8),
                _buildStatBar(AppLanguage.translate('might'), widget.might, Colors.orangeAccent),
              ],
            ),
            
            // 2. Описание
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Text(
                widget.description,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

            // 3. Теги (Traits)
            Wrap(
              spacing: 4,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: widget.traits.map((trait) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: widget.rarityColor.withOpacity(0.15)),
                  ),
                  child: Text(
                    trait,
                    style: TextStyle(
                      color: widget.rarityColor.withOpacity(0.8),
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBar(String name, int value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              name,
              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
            ),
            Text(
              '$value',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: value / 100,
            minHeight: 4,
            backgroundColor: AppColors.surfaceLight,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildBirdBackCard() {
    // Вычисляем тип бонуса на основе максимальной характеристики
    String boostType = 'MIGHT';
    IconData boostIcon = Icons.flash_on;
    Color boostColor = Colors.orangeAccent;
    
    if (widget.speed >= widget.might && widget.speed >= widget.charm) {
      boostType = 'SPEED';
      boostIcon = Icons.offline_bolt_rounded;
      boostColor = Colors.cyanAccent;
    } else if (widget.charm >= widget.might && widget.charm >= widget.speed) {
      boostType = 'CHARM';
      boostIcon = Icons.auto_awesome;
      boostColor = Colors.pinkAccent;
    }

    // Вычисляем процент на основе редкости
    String percent = '+5%';
    final rarityLower = widget.rarityLabel.toLowerCase();
    if (rarityLower.contains('stray')) {
      percent = '+10%';
    } else if (rarityLower.contains('explorer')) {
      percent = '+20%';
    } else if (rarityLower.contains('aristocrat')) {
      percent = '+35%';
    } else if (rarityLower.contains('phantom')) {
      percent = '+50%';
    }

    return Card(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: widget.rarityColor.withOpacity(0.3),
            width: 1.5,
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.background,
              widget.rarityColor.withOpacity(0.05),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Заголовок поддержки с воздуха
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.air, size: 10, color: AppColors.accent),
                    const SizedBox(width: 4),
                    Text(
                      AppLanguage.translate('tactical_air_support').toUpperCase(),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accent,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                
                // Иконка баффа
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: boostColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                    border: Border.all(color: boostColor.withOpacity(0.3), width: 1),
                  ),
                  child: Icon(
                    boostIcon,
                    color: boostColor,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 4),
                
                // Процент баффа
                Text(
                  percent,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: boostColor,
                    shadows: [
                      Shadow(
                        color: boostColor.withOpacity(0.4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                Text(
                  AppLanguage.translate('${boostType.toLowerCase()}_boost').toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            
            // Локализованное описание бонуса
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.textSecondary.withOpacity(0.05)),
              ),
              child: Text(
                AppLanguage.currentLanguage.value == 'ru'
                    ? 'Активен в бою: Дает $percent к характеристике ${AppLanguage.translate(boostType.toLowerCase()).toUpperCase()} для наземных отрядов.'
                    : 'Equipped: Grants $percent ${AppLanguage.translate(boostType.toLowerCase()).toUpperCase()} bonus to your ground squad in battle.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 8.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
