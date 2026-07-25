import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/localization.dart';
import 'package:game_catch/features/home/home_screen.dart';
import 'package:game_catch/features/fusion/presentation/fusion_screen.dart';

class OnboardingGuideDialog extends StatefulWidget {
  final VoidCallback? onComplete;
  final int initialStep;
  const OnboardingGuideDialog({super.key, this.onComplete, this.initialStep = 0});

  static Future<void> show(BuildContext context, {VoidCallback? onComplete, int initialStep = 0}) async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.65),
      builder: (context) => OnboardingGuideDialog(onComplete: onComplete, initialStep: initialStep),
    );
  }

  @override
  State<OnboardingGuideDialog> createState() => _OnboardingGuideDialogState();
}

class _OnboardingGuideDialogState extends State<OnboardingGuideDialog> {
  late int _currentStep;
  bool _dontShowAgain = true;
  bool _isFusionOpen = false;

  final List<Map<String, dynamic>> _steps = [
    {
      'tabIndex': 3, // Map
      'titleKey': 'onboarding_title_1',
      'descKey': 'onboarding_desc_1',
      'hintKey': 'onboarding_hint_1',
      'icon': Icons.map_rounded,
      'color': Colors.cyanAccent,
    },
    {
      'tabIndex': 0, // Scanner
      'titleKey': 'onboarding_title_2',
      'descKey': 'onboarding_desc_2',
      'hintKey': 'onboarding_hint_2',
      'icon': Icons.camera_alt_rounded,
      'color': Colors.pinkAccent,
    },
    {
      'tabIndex': 1, // Collection
      'titleKey': 'onboarding_title_3',
      'descKey': 'onboarding_desc_3',
      'hintKey': 'onboarding_hint_3',
      'icon': Icons.business_center_rounded,
      'color': Colors.amber,
    },
    {
      'tabIndex': 6, // Fusion Altar Screen in background
      'titleKey': 'onboarding_title_4',
      'descKey': 'onboarding_desc_4',
      'hintKey': 'onboarding_hint_4',
      'icon': Icons.auto_awesome_rounded,
      'color': Colors.purpleAccent,
    },
    {
      'tabIndex': 4, // Walk
      'titleKey': 'onboarding_title_5',
      'descKey': 'onboarding_desc_5',
      'hintKey': 'onboarding_hint_5',
      'icon': Icons.directions_run_rounded,
      'color': Colors.greenAccent,
    },
  ];

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _switchTabForStep(_currentStep);
    });
  }

  void _switchTabForStep(int step) {
    if (step >= 0 && step < _steps.length) {
      final int targetTab = _steps[step]['tabIndex'] as int;
      HomeScreen.selectedIndexNotifier.value = targetTab;
    }
  }

  Future<void> _finishTutorial() async {
    if (_dontShowAgain) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_seen_onboarding', true);
    }
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      widget.onComplete?.call();
      // Return to main hub (index 2)
      HomeScreen.selectedIndexNotifier.value = 2;
    }
  }

  void _nextStep() {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
      _switchTabForStep(_currentStep);
    } else {
      _finishTutorial();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _switchTabForStep(_currentStep);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stepData = _steps[_currentStep];
    final Color stepColor = stepData['color'] as Color;
    final String title = AppLanguage.translate(stepData['titleKey'] as String);
    final String desc = AppLanguage.translate(stepData['descKey'] as String);
    final String hint = AppLanguage.translate(stepData['hintKey'] as String);
    final bool isLast = _currentStep == _steps.length - 1;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Story Progress Bars
          Row(
            children: List.generate(_steps.length, (index) {
              final bool isPassed = index <= _currentStep;
              return Expanded(
                child: Container(
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: isPassed ? stepColor : Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: isPassed
                        ? [
                            BoxShadow(
                              color: stepColor.withOpacity(0.5),
                              blurRadius: 4,
                            )
                          ]
                        : null,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),

          // Main Story Card Container
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF0C1A1A),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: stepColor.withOpacity(0.6),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: stepColor.withOpacity(0.25),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Row (Icon + Step Counter + Close Button)
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: stepColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: stepColor, width: 1.5),
                      ),
                      child: Icon(
                        stepData['icon'] as IconData,
                        color: stepColor,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${AppLanguage.translate("onboarding_step")} ${_currentStep + 1} ${AppLanguage.translate("onboarding_of")} ${_steps.length}',
                            style: TextStyle(
                              fontSize: 11,
                              color: stepColor,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _finishTutorial,
                      icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 22),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                const Divider(color: Colors.white12),
                const SizedBox(height: 12),

                // Description Text
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFFD0E0DF),
                    height: 1.45,
                  ),
                ),

                const SizedBox(height: 16),

                // Interactive Hint Container
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: stepColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: stepColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: stepColor,
                    ),
                  ),
                ),

                // Checkbox on final slide
                if (isLast) ...[
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _dontShowAgain = !_dontShowAgain;
                      });
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: _dontShowAgain,
                            activeColor: Colors.greenAccent,
                            checkColor: Colors.black,
                            onChanged: (val) {
                              setState(() {
                                _dontShowAgain = val ?? true;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppLanguage.translate('dont_show_again'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Action Buttons (Back / Next / Finish)
                Row(
                  children: [
                    if (_currentStep > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white70,
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _prevStep,
                          child: Text(
                            AppLanguage.translate('back'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: stepColor,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 4,
                        ),
                        onPressed: _nextStep,
                        child: Text(
                          isLast
                              ? AppLanguage.translate('finish_tutorial')
                              : AppLanguage.translate('next'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
