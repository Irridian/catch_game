import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/core/models/pet.dart';
import 'package:game_catch/core/widgets/silhouette_glow.dart';
import 'package:game_catch/core/widgets/top_bar_header.dart';
import 'package:game_catch/features/map/presentation/widgets/combats_zone_selector.dart';
import 'package:game_catch/features/map/presentation/widgets/combat_log_view.dart';


enum BattlePhase { intro, ready, slider, playerStrike, opponentStrike, nextRound, finished }

class BattleScreen extends StatefulWidget {
  final Pet playerPet;
  final Pet opponentPet;
  final Pet? activeBird;

  const BattleScreen({
    super.key,
    required this.playerPet,
    required this.opponentPet,
    this.activeBird,
  });

  static Route route({
    required Pet playerPet,
    required Pet opponentPet,
    Pet? activeBird,
  }) {
    return MaterialPageRoute(
      builder: (context) => BattleScreen(
        playerPet: playerPet,
        opponentPet: opponentPet,
        activeBird: activeBird,
      ),
    );
  }

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> with TickerProviderStateMixin {
  // HP Stats
  late int _playerMaxHP;
  late int _opponentMaxHP;
  late int _playerHP;
  late int _opponentHP;

  // Modified Fighter Stats (with bird companion boosts)
  late int _playerMight;
  late int _playerSpeed;
  late int _playerCharm;

  // Phase tracker
  BattlePhase _phase = BattlePhase.intro;
  int _round = 1;
  String _combatLog = '';
  String _subLog = '';

  // Timing Slider Animation
  late AnimationController _sliderController;
  double _sliderValue = 0.0;
  bool _sliderGoingForward = true;

  // Combat animations controllers
  late AnimationController _playerAnimController;
  late AnimationController _opponentAnimController;

  // Visual effects
  double _screenShake = 0.0;
  List<_CombatParticle> _particles = [];
  late Timer _particleTimer;

  // Combat buttons states
  bool _isCharmUsed = false;
  bool _isCharmDebuffActive = false;
  double _timingMultiplier = 1.0;
  String _timingFeedback = '';

  // Round turn tracking flags
  bool _playerStruckThisRound = false;
  bool _opponentStruckThisRound = false;

  // Random generator
  final Random _random = Random();

  @override
  void initState() {
    super.initState();

    // 1. Calculate HP from Might
    _playerMaxHP = widget.playerPet.might * 8 + 50;
    _opponentMaxHP = widget.opponentPet.might * 8 + 50;
    _playerHP = _playerMaxHP;
    _opponentHP = _opponentMaxHP;

    // 2. Parse active bird companion boost
    _playerMight = widget.playerPet.might;
    _playerSpeed = widget.playerPet.speed;
    _playerCharm = widget.playerPet.charm;

    if (widget.activeBird != null) {
      final bird = widget.activeBird!;
      double mult = 0.05;
      final r = bird.rarity.toLowerCase();
      if (r.contains('stray')) mult = 0.10;
      if (r.contains('explorer')) mult = 0.20;
      if (r.contains('aristocrat')) mult = 0.35;
      if (r.contains('phantom')) mult = 0.50;

      if (bird.speed >= bird.might && bird.speed >= bird.charm) {
        _playerSpeed = (widget.playerPet.speed * (1.0 + mult)).toInt();
      } else if (bird.charm >= bird.might && bird.charm >= bird.speed) {
        _playerCharm = (widget.playerPet.charm * (1.0 + mult)).toInt();
      } else {
        _playerMight = (widget.playerPet.might * (1.0 + mult)).toInt();
      }
    }

    // 3. Initialize slider animation
    _sliderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _sliderController.addListener(() {
      setState(() {
        _sliderValue = _sliderController.value;
      });
    });

    // 4. Initialize pet action animations
    _playerAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _opponentAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    // 5. Particles loops
    _particleTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!mounted) return;
      setState(() {
        // Update particles life
        for (var p in _particles) {
          p.update();
        }
        _particles.removeWhere((p) => p.life <= 0);

        // Reduce screen shake decay
        if (_screenShake > 0.05) {
          _screenShake *= 0.8;
        } else {
          _screenShake = 0.0;
        }
      });
    });

    // Intro Phase sequence
    _combatLog = AppLanguage.currentLanguage.value == 'ru'
        ? 'ПРИГОТОВЬТЕСЬ К БИТВЕ!'
        : 'GET READY FOR BATTLE!';
    _subLog = '${widget.playerPet.name} VS ${widget.opponentPet.name}';

    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() {
          _phase = BattlePhase.ready;
          _combatLog = AppLanguage.currentLanguage.value == 'ru'
              ? 'РАУНД $_round'
              : 'ROUND $_round';
          _subLog = AppLanguage.currentLanguage.value == 'ru'
              ? 'Кто нанесет удар первым?'
              : 'Who will strike first?';
        });
        
        // Wait 1.5s then start round automatically
        Future.delayed(const Duration(milliseconds: 1200), _determineFirstTurn);
      }
    });
  }

  @override
  void dispose() {
    _sliderController.dispose();
    _playerAnimController.dispose();
    _opponentAnimController.dispose();
    _particleTimer.cancel();
    super.dispose();
  }

  void _triggerScreenShake({double amount = 10.0}) {
    setState(() {
      _screenShake = amount;
    });
  }

  void _spawnParticles(Offset origin, Color color, int count, {bool isHearts = false, bool isSmoke = false}) {
    for (int i = 0; i < count; i++) {
      double angle = _random.nextDouble() * 2 * pi;
      double speed = _random.nextDouble() * 4.0 + 1.0;
      _particles.add(
        _CombatParticle(
          x: origin.dx,
          y: origin.dy,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed - 1.0, // Slight upward drift
          color: color,
          size: _random.nextDouble() * 6.0 + 2.0,
          maxLife: _random.nextInt(30) + 15,
          isHeart: isHearts,
          isSmoke: isSmoke,
        ),
      );
    }
  }

  void _determineFirstTurn() {
    if (_phase == BattlePhase.finished) return;

    // Reset strike flags for the new round
    _playerStruckThisRound = false;
    _opponentStruckThisRound = false;

    // Check Speed + random RNG to decide who strikes first
    double playerRoll = _playerSpeed * 0.7 + _random.nextInt(30);
    double opponentRoll = widget.opponentPet.speed * 0.7 + _random.nextInt(30);

    if (playerRoll >= opponentRoll) {
      _startPlayerTurn();
    } else {
      _startOpponentTurn();
    }
  }

  void _startPlayerTurn() {
    setState(() {
      _phase = BattlePhase.slider;
      _combatLog = AppLanguage.currentLanguage.value == 'ru'
          ? 'ТВОЙ ХОД! ПОПАДИ В ЗЕЛЕНУЮ ЗОНУ'
          : 'YOUR TURN! TARGET GREEN ZONE';
      _subLog = '';
      _sliderController.value = 0.0;
      _sliderController.repeat(reverse: true);
    });
  }

  void _startOpponentTurn() {
    setState(() {
      _phase = BattlePhase.opponentStrike;
      _combatLog = AppLanguage.currentLanguage.value == 'ru'
          ? 'ХОД СОПЕРНИКА...'
          : 'OPPONENT\'S TURN...';
      _subLog = '';
    });
    Future.delayed(const Duration(milliseconds: 1500), _executeOpponentStrike);
  }

  // Action: Timing Strike tap
  void _executePlayerStrikeTap() {
    if (_phase != BattlePhase.slider) return;
    _sliderController.stop();

    // Proximity logic to center (0.5 value)
    double distance = (_sliderValue - 0.5).abs();
    
    setState(() {
      _phase = BattlePhase.playerStrike;
    });

    if (distance <= 0.05) {
      _timingMultiplier = 1.5;
      _timingFeedback = AppLanguage.currentLanguage.value == 'ru' ? 'ИДЕАЛЬНО! 1.5x' : 'PERFECT! 1.5x';
    } else if (distance <= 0.15) {
      _timingMultiplier = 1.2;
      _timingFeedback = AppLanguage.currentLanguage.value == 'ru' ? 'ОТЛИЧНО! 1.2x' : 'GREAT! 1.2x';
    } else if (distance <= 0.3) {
      _timingMultiplier = 1.0;
      _timingFeedback = AppLanguage.currentLanguage.value == 'ru' ? 'ХОРОШО! 1.0x' : 'GOOD! 1.0x';
    } else {
      _timingMultiplier = 0.7;
      _timingFeedback = AppLanguage.currentLanguage.value == 'ru' ? 'ПЛОХО! 0.7x' : 'WEAK! 0.7x';
    }

    _combatLog = _timingFeedback;
    
    // Execute jump forward strike animation after a brief timing showcase pause
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _playerAnimController.forward().then((_) {
        _playerAnimController.reverse();
      });

      // Hit math
      _calculatePlayerDamage();
    });
  }

  void _calculatePlayerDamage() {
    // Attack math formulas
    double baseDamage = _playerMight * 1.5 + _random.nextInt((_playerMight * 0.4).toInt() + 1);
    
    // Crit roll
    double critChance = (_playerCharm * 0.8 + _playerSpeed * 0.3) / 2.5;
    bool isCrit = _random.nextDouble() * 100 < critChance;
    
    // Dodge roll
    double opponentDodgeChance = widget.opponentPet.speed * 0.6 - _playerSpeed * 0.2;
    if (_isCharmDebuffActive) {
      opponentDodgeChance -= 20.0; // Charm debuff reduces dodge chance
    }
    bool isDodged = _random.nextDouble() * 100 < opponentDodgeChance;

    if (isDodged) {
      setState(() {
        _combatLog = AppLanguage.currentLanguage.value == 'ru' ? 'УКЛОНЕНИЕ!' : 'DODGE!';
        _subLog = AppLanguage.currentLanguage.value == 'ru'
            ? '${widget.opponentPet.name} ловко уклонился от удара.'
            : '${widget.opponentPet.name} dodged the strike.';
      });
      _spawnParticles(const Offset(180, 200), Colors.grey.shade400, 15, isSmoke: true);
    } else {
      double finalDamage = baseDamage * _timingMultiplier * (isCrit ? 1.8 : 1.0);
      int damageInt = finalDamage.toInt();
      
      _opponentHP = max(0, _opponentHP - damageInt);
      
      _triggerScreenShake(amount: isCrit ? 15.0 : 8.0);
      _spawnParticles(
        const Offset(180, 200), 
        isCrit ? Colors.yellowAccent : Colors.orangeAccent, 
        isCrit ? 25 : 12
      );

      setState(() {
        _combatLog = isCrit
            ? (AppLanguage.currentLanguage.value == 'ru' ? 'КРИТИЧЕСКИЙ УДАР! -$damageInt' : 'CRITICAL HIT! -$damageInt')
            : '-$damageInt';
        _subLog = AppLanguage.currentLanguage.value == 'ru'
            ? '${widget.playerPet.name} наносит урон противнику.'
            : '${widget.playerPet.name} hits opponent.';
      });
    }

    _checkCombatEndOrNextTurn(isPlayerFinished: true);
  }

  void _executeOpponentStrike() {
    if (_phase == BattlePhase.finished) return;

    _opponentAnimController.forward().then((_) {
      _opponentAnimController.reverse();
    });

    // Hit math for opponent
    double baseDamage = widget.opponentPet.might * 1.4 + _random.nextInt((widget.opponentPet.might * 0.4).toInt() + 1);
    
    // Crit roll
    double critChance = (widget.opponentPet.charm * 0.7 + widget.opponentPet.speed * 0.3) / 2.5;
    bool isCrit = _random.nextDouble() * 100 < critChance;
    
    // Dodge roll
    double playerDodgeChance = _playerSpeed * 0.6 - widget.opponentPet.speed * 0.2;
    bool isDodged = _random.nextDouble() * 100 < playerDodgeChance;

    if (isDodged) {
      setState(() {
        _combatLog = AppLanguage.currentLanguage.value == 'ru' ? 'УКЛОНЕНИЕ!' : 'DODGE!';
        _subLog = AppLanguage.currentLanguage.value == 'ru'
            ? '${widget.playerPet.name} ловко уклонился от удара.'
            : '${widget.playerPet.name} dodged the strike.';
      });
      _spawnParticles(const Offset(180, 480), Colors.grey.shade400, 15, isSmoke: true);
    } else {
      double finalDamage = baseDamage * (isCrit ? 1.8 : 1.0);
      if (_isCharmDebuffActive) {
        finalDamage *= 0.7; // Opponent deals 30% less damage under charm debuff
      }
      int damageInt = finalDamage.toInt();
      
      _playerHP = max(0, _playerHP - damageInt);
      
      _triggerScreenShake(amount: isCrit ? 15.0 : 8.0);
      _spawnParticles(
        const Offset(180, 480), 
        isCrit ? Colors.yellowAccent : Colors.redAccent, 
        isCrit ? 25 : 12
      );

      setState(() {
        _combatLog = isCrit
            ? (AppLanguage.currentLanguage.value == 'ru' ? 'КРИТИЧЕСКИЙ УДАР! -$damageInt' : 'CRITICAL HIT! -$damageInt')
            : '-$damageInt';
        _subLog = AppLanguage.currentLanguage.value == 'ru'
            ? '${widget.opponentPet.name} наносит вам ответный урон.'
            : '${widget.opponentPet.name} strikes back.';
      });
    }

    // Reset charm debuff at end of turn
    _isCharmDebuffActive = false;

    _checkCombatEndOrNextTurn(isPlayerFinished: false);
  }

  void _checkCombatEndOrNextTurn({required bool isPlayerFinished}) {
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (!mounted) return;

      if (_playerHP <= 0 || _opponentHP <= 0) {
        _executeEndBattle();
        return;
      }

      if (isPlayerFinished) {
        _playerStruckThisRound = true;
        if (!_opponentStruckThisRound) {
          _startOpponentTurn();
        } else {
          _goToNextRound();
        }
      } else {
        _opponentStruckThisRound = true;
        if (!_playerStruckThisRound) {
          _startPlayerTurn();
        } else {
          _goToNextRound();
        }
      }
    });
  }

  void _goToNextRound() {
    setState(() {
      _round++;
      _phase = BattlePhase.ready;
      _combatLog = AppLanguage.currentLanguage.value == 'ru'
          ? 'РАУНД $_round'
          : 'ROUND $_round';
      _subLog = '';
    });
    Future.delayed(const Duration(milliseconds: 1200), _determineFirstTurn);
  }

  // Action: Charm button tapped
  void _executeCharmAction() {
    if (_phase != BattlePhase.slider || _isCharmUsed) return;

    _sliderController.stop();

    setState(() {
      _isCharmUsed = true;
      _isCharmDebuffActive = true;
      _phase = BattlePhase.playerStrike;
      _combatLog = AppLanguage.currentLanguage.value == 'ru' ? 'ОБАЯНИЕ!' : 'CHARM!';
      _subLog = AppLanguage.currentLanguage.value == 'ru'
          ? '${widget.playerPet.name} ослепляет противника очарованием.'
          : '${widget.playerPet.name} dazzles opponent with charm.';
    });

    _spawnParticles(const Offset(180, 200), Colors.pinkAccent, 25, isHearts: true);
    _triggerScreenShake(amount: 4.0);

    // Wait and resume to strike phase with 1.2x boost automatically
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      _playerAnimController.forward().then((_) {
        _playerAnimController.reverse();
      });
      
      _timingMultiplier = 1.2; // Charm automatic hit multiplier
      _calculatePlayerDamage();
    });
  }

  Future<void> _executeEndBattle() async {
    setState(() {
      _phase = BattlePhase.finished;
    });

    final bool isWon = _opponentHP <= 0;

    if (isWon) {
      final int expGained = _random.nextInt(41) + 80; // 80 to 120 XP
      int newLevel = widget.playerPet.level;
      int newExp = widget.playerPet.experience + expGained;
      int addedStatPoints = 0;
      
      while (newLevel < 30) {
        final nextXpNeeded = 300 + (newLevel - 1) * 150;
        if (newExp >= nextXpNeeded) {
          newExp -= nextXpNeeded;
          newLevel++;
          addedStatPoints += 3;
        } else {
          break;
        }
      }

      String xpText = AppLanguage.currentLanguage.value == 'ru'
          ? 'Получено +$expGained опыта и +15 монет!'
          : 'Earned +$expGained XP & +15 coins!';
      if (newLevel > widget.playerPet.level) {
        xpText += AppLanguage.currentLanguage.value == 'ru'
            ? '\nНОВЫЙ УРОВЕНЬ: $newLevel (+${addedStatPoints} очков!)'
            : '\nLEVEL UP: $newLevel (+${addedStatPoints} stat points!)';
      }

      setState(() {
        _combatLog = AppLanguage.currentLanguage.value == 'ru' ? 'ПОБЕДА!' : 'VICTORY!';
        _subLog = xpText;
      });
      _spawnParticles(const Offset(180, 300), Colors.yellowAccent, 40);
      
      // Award real coins and XP in database
      try {
        final user = SupabaseConfig.client.auth.currentUser;
        if (user != null) {
          // 1. Update Coins in profiles
          final profile = await SupabaseConfig.client
              .from('profiles')
              .select('coins')
              .eq('id', user.id)
              .single();
          final currentCoins = profile['coins'] ?? 100;
          await SupabaseConfig.client
              .from('profiles')
              .update({'coins': currentCoins + 15})
              .eq('id', user.id);

          // 2. Update Pet Level & XP & battles_won in caught_animals
          await SupabaseConfig.client
              .from('caught_animals')
              .update({
                'level': newLevel,
                'experience': newExp,
                'stat_points': widget.playerPet.statPoints + addedStatPoints,
                'battles_won': widget.playerPet.battlesWon + 1,
              })
              .eq('id', widget.playerPet.id);
              
          // 2b. Increment defends_lost for the opponent pet via RPC
          try {
            await SupabaseConfig.client.rpc(
              'increment_opponent_defends',
              params: {'p_pet_id': widget.opponentPet.id, 'p_is_win': false},
            );
          } catch (err) {
            debugPrint('Failed to update opponent defends_lost: $err');
          }

          // 3. Trigger header refresh
          TopBarHeader.refreshTrigger.value++;
          debugPrint('Combat Victory: Awarded +15 coins & +$expGained XP to pet ${widget.playerPet.id}');
        }
      } catch (e) {
        debugPrint('Failed to save victory rewards: $e');
      }
    } else {
      setState(() {
        _combatLog = AppLanguage.currentLanguage.value == 'ru' ? 'ПОРАЖЕНИЕ' : 'DEFEAT';
        _subLog = AppLanguage.currentLanguage.value == 'ru'
            ? '${widget.playerPet.name} ранен и отправлен на лечение (24 часа).'
            : '${widget.playerPet.name} is injured and locked for 24 hours.';
      });
      _spawnParticles(const Offset(180, 480), Colors.redAccent, 40);

      // Save injured_until and battles_lost in Database!
      try {
        final user = SupabaseConfig.client.auth.currentUser;
        if (user != null) {
          final injuredTime = DateTime.now().toUtc().add(const Duration(hours: 24)).toIso8601String();
          await SupabaseConfig.client
              .from('caught_animals')
              .update({
                'injured_until': injuredTime,
                'battles_lost': widget.playerPet.battlesLost + 1,
              })
              .eq('id', widget.playerPet.id);
          debugPrint('Pet ${widget.playerPet.id} marked as injured until $injuredTime (UTC)');

          // Increment defends_won for the opponent pet via RPC
          try {
            await SupabaseConfig.client.rpc(
              'increment_opponent_defends',
              params: {'p_pet_id': widget.opponentPet.id, 'p_is_win': true},
            );
          } catch (err) {
            debugPrint('Failed to update opponent defends_won: $err');
          }
        }
      } catch (e) {
        debugPrint('Failed to save pet injured state: $e');
      }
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

  @override
  Widget build(BuildContext context) {
    final opponentColor = _getRarityColor(widget.opponentPet.rarity);
    final playerColor = _getRarityColor(widget.playerPet.rarity);

    // Compute animated translation for strikes
    final double playerAnimVal = _playerAnimController.value;
    final double opponentAnimVal = _opponentAnimController.value;

    final double shakeX = _screenShake > 0 ? (_random.nextDouble() * 2 - 1) * _screenShake : 0.0;
    final double shakeY = _screenShake > 0 ? (_random.nextDouble() * 2 - 1) * _screenShake : 0.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Transform.translate(
        offset: Offset(shakeX, shakeY),
        child: Stack(
          children: [
            // Background Arena Gradient
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF0F1E1A),
                      Color(0xFF070B0A),
                    ],
                  ),
                ),
              ),
            ),

            // Particle System layer
            Positioned.fill(
              child: CustomPaint(
                painter: _BattleParticlesPainter(particles: _particles),
              ),
            ),

            // Main UI
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. SLEEK UNIFIED PREMIUM HUD (TOP)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 4.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        color: AppColors.surface.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.06), width: 1),
                      ),
                      child: Row(
                        children: [
                          // Left side: Player Pet
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: playerColor, width: 1),
                                      ),
                                      child: ClipOval(
                                        child: SilhouetteGlow(
                                          imageUrl: widget.playerPet.cutoutUrl,
                                          glowColor: playerColor,
                                          padding: 1.0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              widget.playerPet.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.white),
                                            ),
                                          ),
                                          if (widget.activeBird != null) ...[
                                            const SizedBox(width: 4),
                                            const Icon(Icons.air, size: 10, color: AppColors.accent),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                _buildHPBar(_playerHP, _playerMaxHP, playerColor),
                              ],
                            ),
                          ),

                          // Center: VS indicator
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: Colors.black.withOpacity(0.4),
                                border: Border.all(color: Colors.amber.withOpacity(0.2), width: 0.8),
                              ),
                              child: const Text(
                                'VS',
                                style: TextStyle(
                                  color: Colors.amber,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ),

                          // Right side: Opponent Pet
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        widget.opponentPet.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.end,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: opponentColor, width: 1),
                                      ),
                                      child: ClipOval(
                                        child: SilhouetteGlow(
                                          imageUrl: widget.opponentPet.cutoutUrl,
                                          glowColor: opponentColor,
                                          padding: 1.0,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                _buildHPBar(_opponentHP, _opponentMaxHP, opponentColor, isRightAligned: true),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. ARENA IN THE MIDDLE (Side-by-Side Verses Layout)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          // Player avatar (Left)
                          Transform.translate(
                            offset: Offset(playerAnimVal * 50, 0), // Lunge right on strike
                            child: Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: playerColor.withOpacity(0.35),
                                    blurRadius: 20,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: SilhouetteGlow(
                                imageUrl: widget.playerPet.cutoutUrl,
                                glowColor: playerColor,
                                padding: 3.0,
                              ),
                            ),
                          ),

                          // VS Badge in center
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.amber.withOpacity(0.5)),
                            ),
                            child: const Text(
                              'VS',
                              style: TextStyle(
                                color: Colors.amber,
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),

                          // Opponent avatar (Right)
                          Transform.translate(
                            offset: Offset(-opponentAnimVal * 50, 0), // Lunge left on strike
                            child: Hero(
                              tag: 'opponent_pet_${widget.opponentPet.id}',
                              child: Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: opponentColor.withOpacity(0.35),
                                      blurRadius: 20,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: SilhouetteGlow(
                                  imageUrl: widget.opponentPet.cutoutUrl,
                                  glowColor: opponentColor,
                                  padding: 3.0,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4. COMBAT ACTION PANEL (BOTTOM CONTROLS)
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    color: AppColors.surface,
                    child: _buildActionPanel(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHPBar(int current, int maxHP, Color color, {bool isRightAligned = false}) {
    final double fraction = (current / maxHP).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: isRightAligned ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 4,
            backgroundColor: Colors.white.withOpacity(0.08),
            valueColor: AlwaysStoppedAnimation<Color>(
              fraction > 0.4 ? color : Colors.redAccent,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '$current / $maxHP',
          style: const TextStyle(
            fontSize: 8,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  // Combat Log List
  final List<String> _combatLogList = [];

  void _handleCombatsTurnSubmit(BodyZone attackZone, List<BodyZone> blockZones) {
    setState(() {
      _phase = BattlePhase.playerStrike;
    });

    // Animate attack
    _playerAnimController.forward().then((_) {
      _playerAnimController.reverse();
    });

    // Simple deterministic Combats round execution logic
    final opponentZones = BodyZone.values.toList()..shuffle();
    final opponentAttack = opponentZones.first;
    final opponentBlocks = opponentZones.sublist(1, 3);

    // Player attack calculation
    int playerDmg = max(10, _playerMight + _random.nextInt(15));
    bool opponentBlocked = opponentBlocks.contains(attackZone);
    if (opponentBlocked) playerDmg = (playerDmg * 0.3).toInt();

    // Opponent attack calculation
    int opponentDmg = max(10, widget.opponentPet.might + _random.nextInt(15));
    bool playerBlocked = blockZones.contains(opponentAttack);
    if (playerBlocked) opponentDmg = (opponentDmg * 0.3).toInt();

    setState(() {
      _opponentHP = max(0, _opponentHP - playerDmg);
      _playerHP = max(0, _playerHP - opponentDmg);

      final pLog = opponentBlocked 
          ? '🛡️ Противник заблокировал удар в ${attackZone.label} (-$playerDmg HP)' 
          : '⚔️ Вы нанесли удар в ${attackZone.label} (-$playerDmg HP)';
      final oLog = playerBlocked
          ? '🛡️ Вы заблокировали удар в ${opponentAttack.label} (-$opponentDmg HP)'
          : '💥 Противник ударил в ${opponentAttack.label} (-$opponentDmg HP)';

      _combatLogList.add(pLog);
      _combatLogList.add(oLog);
    });

    _spawnParticles(const Offset(180, 200), Colors.amberAccent, 15);
    _triggerScreenShake(amount: 6.0);

    if (_playerHP <= 0 || _opponentHP <= 0) {
      _executeEndBattle();
    } else {
      Future.delayed(const Duration(milliseconds: 1000), () {
        if (mounted) {
          setState(() {
            _round++;
            _phase = BattlePhase.ready;
          });
        }
      });
    }
  }

  Widget _buildActionPanel() {
    if (_phase == BattlePhase.finished) {
      final bool isWon = _opponentHP <= 0;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isWon 
                ? (AppLanguage.currentLanguage.value == 'ru' ? '+15 МОНЕТ / ПОБЕДА!' : '+15 COINS / VICTORY!')
                : (AppLanguage.currentLanguage.value == 'ru' ? 'РАНЕН: ТРЕБУЕТСЯ ОТДЫХ' : 'INJURED: REQUIRES RECOVERY'),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isWon ? Colors.greenAccent : Colors.redAccent,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppLanguage.currentLanguage.value == 'ru' ? 'ВЕРНУТЬСЯ НА КАРТУ' : 'RETURN TO MAP',
              style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CombatLogView(logs: _combatLogList),
        const SizedBox(height: 10),
        CombatsZoneSelector(
          onSubmitTurn: _handleCombatsTurnSubmit,
          turnTimeoutSeconds: 10,
          roundNumber: _round,
        ),

      ],
    );
  }
}


// Custom painter for spark / particle details
class _BattleParticlesPainter extends CustomPainter {
  final List<_CombatParticle> particles;

  _BattleParticlesPainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      double alphaFraction = (p.life / p.maxLife).clamp(0.0, 1.0);
      paint.color = p.color.withOpacity(alphaFraction);

      if (p.isHeart) {
        // Draw small heart
        final path = Path();
        double w = p.size * 2;
        double h = p.size * 2;
        double x = p.x - w / 2;
        double y = p.y - h / 2;

        path.moveTo(x + w / 2, y + h / 5);
        path.cubicTo(x + w / 14, y, x, y + h / 3, x + w / 2, y + h);
        path.cubicTo(x + w, y + h / 3, x + w * 13 / 14, y, x + w / 2, y + h / 5);
        canvas.drawPath(path, paint);
      } else if (p.isSmoke) {
        // Draw puff circle
        canvas.drawCircle(Offset(p.x, p.y), p.size * 1.5, paint);
      } else {
        // Draw standard hit spark (star or diamond)
        canvas.drawCircle(Offset(p.x, p.y), p.size, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _CombatParticle {
  double x;
  double y;
  final double vx;
  final double vy;
  final Color color;
  final double size;
  int life;
  final int maxLife;
  final bool isHeart;
  final bool isSmoke;

  _CombatParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.size,
    required this.maxLife,
    this.isHeart = false,
    this.isSmoke = false,
  }) : life = maxLife;

  void update() {
    x += vx;
    y += vy;
    life--;
  }
}
