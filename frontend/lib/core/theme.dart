import 'package:flutter/material.dart';

class AppColors {
  // Цветовая палитра: глубокие природные тона с яркими неоновыми акцентами
  static const Color background = Color(0xFF0F1613);      // Очень темный хвойный (почти черный)
  static const Color surface = Color(0xFF18221D);         // Мягкий темно-зеленый для карточек
  static const Color surfaceLight = Color(0xFF23302A);    // Для выделения элементов ввода
  
  static const Color accent = Color(0xFF5CF2B8);          // Неоновый мятный (акценты, кнопки)
  static const Color textPrimary = Color(0xFFF5F5F5);     // Светлый основной текст
  static const Color textSecondary = Color(0xFF9EABA4);   // Приглушенный зеленый для подписей
  
  // Цвета редкостей
  static const Color rarityFoundling = Color(0xFF9EABA4); // Обычный (серый)
  static const Color rarityStray = Color(0xFF4CA6FF);     // Необычный (синий)
  static const Color rarityExplorer = Color(0xFF9B51E0);  // Редкий (фиолетовый)
  static const Color rarityAristocrat = Color(0xFFFF5A5A); // Эпический (красный)
  static const Color rarityPhantom = Color(0xFFFFD700);    // Легендарный (золотой)
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.accent,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        surface: AppColors.surface,
        background: AppColors.background,
      ),
      
      // Стиль панели навигации
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accent.withOpacity(0.15),
        iconTheme: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return const IconThemeData(color: AppColors.accent, size: 28);
          }
          return const IconThemeData(color: AppColors.textSecondary, size: 24);
        }),
        labelTextStyle: MaterialStateProperty.resolveWith((states) {
          final style = const TextStyle(fontSize: 12, fontWeight: FontWeight.w500);
          if (states.contains(MaterialState.selected)) {
            return style.copyWith(color: AppColors.accent);
          }
          return style.copyWith(color: AppColors.textSecondary);
        }),
      ),
      
      // Стиль кнопок
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.background,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ),
      
      // Карточки
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: AppColors.textSecondary.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
    );
  }
}
