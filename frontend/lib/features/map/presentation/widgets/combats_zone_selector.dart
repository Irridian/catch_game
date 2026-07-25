import 'dart:async';
import 'package:flutter/material.dart';

enum BodyZone {
  head('Голова', '🗣️'),
  chest('Грудь', '🛡️'),
  frontPaws('Пер. лапы', '🐾'),
  backPaws('Зад. лапы', '🦵'),
  tail('Хвост', '🐈');

  final String label;
  final String icon;
  const BodyZone(this.label, this.icon);

  String get jsonValue {
    switch (this) {
      case BodyZone.head:
        return 'HEAD';
      case BodyZone.chest:
        return 'CHEST';
      case BodyZone.frontPaws:
        return 'FRONT_PAWS';
      case BodyZone.backPaws:
        return 'BACK_PAWS';
      case BodyZone.tail:
        return 'TAIL';
    }
  }
}

class CombatsZoneSelector extends StatefulWidget {
  final Function(BodyZone attackZone, List<BodyZone> blockZones) onSubmitTurn;
  final int turnTimeoutSeconds;
  final int roundNumber;

  const CombatsZoneSelector({
    Key? key,
    required this.onSubmitTurn,
    this.turnTimeoutSeconds = 10,
    this.roundNumber = 1,
  }) : super(key: key);

  @override
  State<CombatsZoneSelector> createState() => _CombatsZoneSelectorState();
}

class _CombatsZoneSelectorState extends State<CombatsZoneSelector> {
  BodyZone? _attackZone;
  final Set<BodyZone> _blockZones = {};
  late int _secondsLeft;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant CombatsZoneSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.roundNumber != widget.roundNumber) {
      setState(() {
        _attackZone = null;
        _blockZones.clear();
      });
      _startTimer();
    }
  }

  void _startTimer() {

    _secondsLeft = widget.turnTimeoutSeconds;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft > 1) {
        setState(() {
          _secondsLeft--;
        });
      } else {
        _timer?.cancel();
        _autoSubmit();
      }
    });
  }

  void _autoSubmit() {
    // Fill missing choices randomly if timeout expires
    final available = BodyZone.values.toList();
    available.shuffle();

    final attack = _attackZone ?? available.first;
    final blocks = _blockZones.toList();
    for (var zone in available) {
      if (blocks.length < 2) {
        if (!blocks.contains(zone)) {
          blocks.add(zone);
        }
      }
    }

    widget.onSubmitTurn(attack, blocks);
  }

  void _toggleBlock(BodyZone zone) {
    setState(() {
      if (_blockZones.contains(zone)) {
        _blockZones.remove(zone);
      } else {
        if (_blockZones.length >= 2) {
          _blockZones.remove(_blockZones.first);
        }
        _blockZones.add(zone);
      }
    });
  }

  void _submitIfReady() {
    if (_attackZone != null && _blockZones.length == 2) {
      _timer?.cancel();
      widget.onSubmitTurn(_attackZone!, _blockZones.toList());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool canSubmit = _attackZone != null && _blockZones.length == 2;
    final double timerProgress = _secondsLeft / widget.turnTimeoutSeconds;

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2C).withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.amber.withOpacity(0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Timer bar
          Row(
            children: [
              const Icon(Icons.timer, color: Colors.amber, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: timerProgress,
                    backgroundColor: Colors.grey[800],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _secondsLeft <= 3 ? Colors.redAccent : Colors.amber,
                    ),
                    minHeight: 8,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${_secondsLeft}s',
                style: TextStyle(
                  color: _secondsLeft <= 3 ? Colors.redAccent : Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Instruction header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '🔴 Атака (${_attackZone == null ? '0/1' : '1/1'})',
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Text(
                '🔵 Блок (${_blockZones.length}/2)',
                style: const TextStyle(
                  color: Colors.lightBlueAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Zone selection list
          Column(
            children: BodyZone.values.map((zone) {
              final bool isAttack = _attackZone == zone;
              final bool isBlock = _blockZones.contains(zone);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    // Attack toggle button
                    InkWell(
                      onTap: () {
                        setState(() {
                          _attackZone = isAttack ? null : zone;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isAttack ? Colors.redAccent : Colors.white10,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isAttack ? Colors.red : Colors.white24,
                          ),
                        ),
                        child: Text(
                          'УДАР',
                          style: TextStyle(
                            color: isAttack ? Colors.white : Colors.white54,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Zone Name & Icon
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Text(zone.icon, style: const TextStyle(fontSize: 16)),
                            const SizedBox(width: 8),
                            Text(
                              zone.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Block toggle button
                    InkWell(
                      onTap: () => _toggleBlock(zone),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isBlock ? Colors.lightBlueAccent : Colors.white10,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isBlock ? Colors.lightBlue : Colors.white24,
                          ),
                        ),
                        child: Text(
                          'БЛОК',
                          style: TextStyle(
                            color: isBlock ? Colors.black : Colors.white54,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // Submit action button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: canSubmit ? _submitIfReady : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                disabledBackgroundColor: Colors.grey[800],
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                canSubmit ? 'ПОДТВЕРДИТЬ ХОД' : 'Выберите 1 Удар и 2 Блока',
                style: TextStyle(
                  color: canSubmit ? Colors.black : Colors.white38,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
