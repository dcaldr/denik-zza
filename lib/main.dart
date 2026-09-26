import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';
import 'package:denik_zza/shared/app_initializer.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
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

  // Integration screenshot helpers capture from this root boundary.
  static final GlobalKey rootRepaintBoundaryKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: rootRepaintBoundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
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
