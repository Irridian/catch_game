import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/localization.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _vibrationFeedback = true;
  bool _saveLocalPhotos = false;
  bool _showRawMlLogs = true;

  final List<String> _avatars = ['🦊', '🐼', '🐨', '🐯', '🐸'];

  final Map<String, Map<String, String>> _languages = const {
    'en': {'flag': '🇬🇧', 'name': 'English'},
    'ru': {'flag': '🇷🇺', 'name': 'Русский'},
    'fr': {'flag': '🇫🇷', 'name': 'Français'},
    'de': {'flag': '🇩🇪', 'name': 'Deutsch'},
    'es': {'flag': '🇪🇸', 'name': 'Español'},
  };

  void _updateAvatar(String emoji) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final existingData = Map<String, dynamic>.from(user?.userMetadata ?? {});
      existingData['avatar'] = emoji;

      await Supabase.instance.client.auth.updateUser(
        UserAttributes(data: existingData),
      );
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Avatar updated to $emoji!'),
            backgroundColor: AppColors.surface,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      debugPrint('Failed to save avatar: $e');
    }
  }

  void _updateLanguage(String langCode) async {
    try {
      AppLanguage.updateLanguage(langCode);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Language updated to ${_languages[langCode]?['name']}!'),
            backgroundColor: AppColors.surface,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      debugPrint('Failed to save language: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final String currentAvatar = user?.userMetadata?['avatar'] as String? ?? '🦊';
    final String currentLanguage = AppLanguage.currentLanguage.value;
    final String userId = user?.id ?? 'Not logged in';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          AppLanguage.translate('settings'),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Выбор языка
              Text(
                AppLanguage.translate('choose_language'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: _languages.entries.map((entry) {
                    final isSelected = entry.key == currentLanguage;
                    return Column(
                      children: [
                        ListTile(
                          onTap: () => _updateLanguage(entry.key),
                          leading: Text(
                            entry.value['flag']!,
                            style: const TextStyle(fontSize: 24),
                          ),
                          title: Text(
                            entry.value['name']!,
                            style: TextStyle(
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? AppColors.accent : AppColors.textPrimary,
                            ),
                          ),
                          trailing: isSelected 
                              ? const Icon(Icons.check_circle, color: AppColors.accent)
                              : null,
                        ),
                        if (entry.key != _languages.keys.last)
                          const Divider(height: 1, indent: 16, endIndent: 16),
                      ],
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 24),

              // Другие настройки игры
              Text(
                AppLanguage.translate('game_preferences'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _vibrationFeedback,
                      onChanged: (val) => setState(() => _vibrationFeedback = val),
                      title: Text(AppLanguage.translate('vibration_feedback')),
                      subtitle: Text(AppLanguage.translate('vibration_subtitle')),
                      activeColor: AppColors.accent,
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      value: _saveLocalPhotos,
                      onChanged: (val) => setState(() => _saveLocalPhotos = val),
                      title: Text(AppLanguage.translate('save_photos_locally')),
                      subtitle: Text(AppLanguage.translate('save_photos_subtitle')),
                      activeColor: AppColors.accent,
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      value: _showRawMlLogs,
                      onChanged: (val) => setState(() => _showRawMlLogs = val),
                      title: Text(AppLanguage.translate('debug_ml_overlay')),
                      subtitle: Text(AppLanguage.translate('debug_ml_subtitle')),
                      activeColor: AppColors.accent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
