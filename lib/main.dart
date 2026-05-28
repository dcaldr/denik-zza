import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';
import '../input/file_manager.dart';

void main() async {
  // Shared initialization (Locales, Formatting)
  await ZzaAppConfig.initialize();

  // Backend initialization (Files, DB)
  FileManager();
  FileManager().changeEvent().catchError((error) {
    // Graceful catch for startup desync / missing folder issues
  });

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Integration screenshot helpers capture from this root boundary.
  static final GlobalKey rootRepaintBoundaryKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: rootRepaintBoundaryKey,
      child: MaterialApp(
        title: ZzaAppConfig.appTitle,
        theme: ZzaAppConfig.theme,
        builder: ZzaAppConfig.responsiveBuilder,
        navigatorObservers: ZzaAppConfig.navigatorObservers,
        home: EventList(),
        locale: ZzaAppConfig.supportedLocales.first,
        supportedLocales: ZzaAppConfig.supportedLocales,
        localizationsDelegates: ZzaAppConfig.delegates,
      ),
    );
  }
}
