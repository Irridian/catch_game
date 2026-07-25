import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/widgets/app_dialog.dart';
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
      'motif': HeroMotif.hexMap,
    },
    {
      'tabIndex': 0, // Scanner
      'titleKey': 'onboarding_title_2',
      'descKey': 'onboarding_desc_2',
      'hintKey': 'onboarding_hint_2',
      'icon': Icons.camera_alt_rounded,
      'motif': HeroMotif.scanner,
    },
    {
      'tabIndex': 1, // Collection
      'titleKey': 'onboarding_title_3',
      'descKey': 'onboarding_desc_3',
      'hintKey': 'onboarding_hint_3',
      'icon': Icons.business_center_rounded,
      'motif': HeroMotif.cards,
    },
    {
      'tabIndex': 6, // Fusion Altar Screen in background
      'titleKey': 'onboarding_title_4',
      'descKey': 'onboarding_desc_4',
      'hintKey': 'onboarding_hint_4',
      'icon': Icons.auto_awesome_rounded,
      'motif': HeroMotif.fusion,
    },
    {
      'tabIndex': 4, // Walk
      'titleKey': 'onboarding_title_5',
      'descKey': 'onboarding_desc_5',
      'hintKey': 'onboarding_hint_5',
      'icon': Icons.directions_run_rounded,
      'motif': HeroMotif.trail,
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
    final String title = AppLanguage.translate(stepData['titleKey'] as String);
    final String desc = AppLanguage.translate(stepData['descKey'] as String);
    final String hint = AppLanguage.translate(stepData['hintKey'] as String);
    final bool isLast = _currentStep == _steps.length - 1;

    return AppDialog(
      icon: stepData['icon'] as IconData,
      motif: stepData['motif'] as HeroMotif?,
      heroStylePicker: true,
      title: title,
      subtitle:
          '${AppLanguage.translate("onboarding_step")} ${_currentStep + 1} ${AppLanguage.translate("onboarding_of")} ${_steps.length}',
      onClose: _finishTutorial,
      stepCount: _steps.length,
      currentStep: _currentStep,
      actions: [
        if (_currentStep > 0) ...[
          OutlinedButton(
            onPressed: _prevStep,
            child: Text(AppLanguage.translate('back')),
          ),
          const SizedBox(width: AppSpacing.x2 + 2),
        ],
        Expanded(
          flex: 2,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: ElevatedButton(
              onPressed: _nextStep,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      isLast
                          ? AppLanguage.translate('finish_tutorial')
                          : AppLanguage.translate('next'),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.x1 + 2),
                  Icon(
                    isLast
                        ? Icons.sports_esports_rounded
                        : Icons.arrow_right_alt_rounded,
                    size: isLast ? 17 : 19,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(desc, textAlign: TextAlign.center, style: AppText.body),
          const SizedBox(height: AppSpacing.x3),
          AppDialogHint(hint),
          if (isLast) ...[
            const SizedBox(height: AppSpacing.x3),
            InkWell(
              onTap: () => setState(() => _dontShowAgain = !_dontShowAgain),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.x1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: _dontShowAgain,
                        onChanged: (val) =>
                            setState(() => _dontShowAgain = val ?? true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.x2),
                    Text(
                      AppLanguage.translate('dont_show_again'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
