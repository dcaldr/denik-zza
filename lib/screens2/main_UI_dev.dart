// ignore_for_file: file_names

import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:denik_zza/dev/ui/dev_theme.dart';
import 'package:denik_zza/shared/app_initializer.dart';
import 'package:denik_zza/design_system/widgets/fatal_error_screen.dart';

void main() async {
  final result = await AppInitializer.bootstrap();
  if (result.isFailure) {
    runApp(FatalErrorScreen(result));
  } else {
    runApp(const MyApp());
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Event Registration',
      theme: DevTheme.theme,
      // home: const EventRegistrationForm(),
      //home: const ParticipantRegistrationForm(),
      home: EventList(),
      locale: const Locale('cs', 'CZ'),
      supportedLocales: const [
        Locale('cs', 'CZ'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
