import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';

/// UI constants for the EventList screen
class EventListConstants {
  static const String title = 'Všechny akce';
  static const String pinChangedMessage = 'Připnutá akce změněna';
  static const String errorPrefix = 'Error: ';

  // AppBar title — matches appBarTheme.titleTextStyle, explicit for clarity
  static TextStyle get titleStyle => AppTypography.textTheme.titleLarge!.copyWith(
        color: Colors.white,
        fontSize: 18,
      );

  // ListTile text styles
  static TextStyle get eventTitleStyle =>
      AppTypography.textTheme.titleMedium!.copyWith(
        fontWeight: FontWeight.w600,
      );

  static TextStyle get eventSubtitleStyle =>
      AppTypography.textTheme.bodyMedium!.copyWith(
        color: AppColors.greyText,
      );

  static TextStyle get participantCountStyle =>
      AppTypography.textTheme.labelLarge!;

  static TextStyle get errorTextStyle =>
      AppTypography.textTheme.bodyMedium!.copyWith(
        color: AppColors.lightColorScheme.error,
      );
}
