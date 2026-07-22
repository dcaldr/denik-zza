import 'package:flutter/material.dart';

import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:denik_zza/dev/tools/new/scenario_config.dart';
import 'package:denik_zza/dev/tools/new/scenario_runner.dart' as runner;
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';

/// Development entry point for testing APPEND mode scenarios.
///
/// Provides a landing page with pre-configured scenarios that exercise
/// different page-capacity situations in append mode.
///
/// Page capacity is computed at runtime via [PdfTestHelper.findBoundary()]
/// using the dev person and record format.
///
/// Usage: flutter run -t lib/dev/dev_append_scenarios.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DevEnvironment.initialize();
  runApp(buildDevAppWithBanner(
    title: 'Append Scenarios - Deník ZZA',
    bannerMessage: 'Append Scenario Testing (In-Memory DB)',
    bannerIcon: Icons.science,
    home: const AppendScenariosLandingPage(),
  ));
}

class AppendScenariosLandingPage extends StatefulWidget {
  const AppendScenariosLandingPage({super.key});

  @override
  State<AppendScenariosLandingPage> createState() =>
      _AppendScenariosLandingPageState();
}

class _AppendScenariosLandingPageState extends State<AppendScenariosLandingPage> {
  List<ScenarioConfig>? _scenarios;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadScenarios();
  }

  Future<void> _loadScenarios() async {
    try {
      final boundary = await PdfTestHelper.findBoundary(
        person: PdfTestHelper.makeDevPerson(),
      );
      if (!mounted) return;
      setState(() {
        _scenarios = buildScenarios(boundary);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scénáře Append režimu'),
        backgroundColor: Colors.orange,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Chyba: $_error'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Základní scénáře',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ..._scenarios!
                        .map((s) => _buildScenarioButton(context, s)),
                    const Padding(
                      padding: EdgeInsets.only(top: 24, bottom: 8),
                      child: Text(
                        'Edge cases',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...edgeCases
                        .map((s) => _buildScenarioButton(context, s)),
                  ],
                ),
    );
  }

  Widget _buildScenarioButton(
      BuildContext context, ScenarioConfig config) {
    final int printedCount = config.printedFlags.where((f) => f).length;
    final int unprintedCount = config.printedFlags.length - printedCount;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          key: Key(
              'AppendScenarios_${config.name.replaceAll(' ', '_').replaceAll(':', '')}'),
          leading: Icon(
            config.printedFlags.isEmpty
                ? Icons.hourglass_empty
                : Icons.playlist_add,
            color: Colors.orange,
          ),
          title: Text(config.name),
          subtitle: Text(
            '$printedCount/$unprintedCount · ${config.description}',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: Key('AppendScenarios_${config.name}_first_print'),
                icon: const Icon(Icons.print, size: 20),
                tooltip: 'První tisk',
                color: Colors.orange,
                onPressed: () =>
                    runner.runScenario(context, config, firstPrintOnly: true),
              ),
              IconButton(
                key: Key('AppendScenarios_${config.name}_append_print'),
                icon: const Icon(Icons.playlist_add, size: 20),
                tooltip:
                    config.personPrinted ? 'Append tisk' : 'Jen první tisk',
                color:
                    config.personPrinted ? Colors.orange : Colors.grey.shade400,
                onPressed: config.personPrinted
                    ? () => runner.runScenario(context, config)
                    : null,
              ),
            ],
          ),
          onTap: () => runner.runScenario(context, config),
        ),
      ),
    );
  }
}
