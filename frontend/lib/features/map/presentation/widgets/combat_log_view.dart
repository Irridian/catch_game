import 'package:flutter/material.dart';

class CombatLogView extends StatelessWidget {
  final List<String> logs;

  const CombatLogView({
    Key? key,
    required this.logs,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 110,
      padding: const EdgeInsets.all(10.0),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24, width: 1),
      ),
      child: logs.isEmpty
          ? const Center(
              child: Text(
                'Бой начался! Сделайте ваш первый ход.',
                style: const TextStyle(color: Colors.white54, fontSize: 12, fontStyle: FontStyle.italic),
              ),
            )
          : ListView.builder(
              reverse: true,
              itemCount: logs.length,
              itemBuilder: (context, index) {
                final logText = logs[logs.length - 1 - index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Text(
                    logText,
                    style: TextStyle(
                      fontSize: 12,
                      color: _getLogColor(logText),
                      height: 1.3,
                    ),
                  ),
                );
              },
            ),
    );
  }

  Color _getLogColor(String logText) {
    if (logText.contains('КРИТИЧЕСКИЙ')) return Colors.orangeAccent;
    if (logText.contains('финт')) return Colors.purpleAccent;
    if (logText.contains('увернулся')) return Colors.cyanAccent;
    if (logText.contains('заблокировал')) return Colors.lightBlueAccent;
    return Colors.white70;
  }
}
