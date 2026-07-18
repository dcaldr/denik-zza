import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:denik_zza/shared/app_initializer.dart';

/// Full-screen fatal error displayed when [AppInitializer.bootstrap] fails.
///
/// Shows the error title and message with no retry option, since failures
/// in the initialization area are typically persistent (corrupted DB,
/// missing platform channels, etc.).
class FatalErrorScreen extends StatelessWidget {
  final BootstrapResult result;

  const FatalErrorScreen(this.result, {super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppColors.orangeText,
                ),
                SizedBox(height: AppSpacing.l),
                Text(
                  result.errorTitle ?? 'Chyba inicializace',
                  style: AppTypography.desktopTextTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                if (result.errorMessage != null) ...[
                  SizedBox(height: AppSpacing.m),
                  Text(
                    result.errorMessage!,
                    style: AppTypography.desktopTextTheme.bodyMedium?.copyWith(
                      color: AppColors.greyText,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
