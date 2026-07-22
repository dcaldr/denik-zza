import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:denik_zza/dev/tools/new/scenario_runner.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';

/// Development entry point for verifying APPEND mode scenarios.
/// Usage: flutter run -t lib/dev/dev_print_append_scenario.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DevEnvironment.initialize();
  await runScenario();
}

Future<void> runScenario() async {
  final db = DatabaseWrapper.getDatabase();
  await db.getAllZzaActions();

  // 1. Create Person
  final personId = await createPerson(db);

  // Mark Person as Printed
  await db.setParticipantPrintedValue(personId, true);

  // 2. Create Records (Explicitly 4, sorted by expected timeline)
  // We want 3 PRINTED, 1 UNPRINTED (Last one)
  final now = DateTime.now();

  // Record 1: Oldest - Printed
  await addRecord(db, personId, "Dřívější záznam 1",
      now.subtract(const Duration(hours: 3)), true);

  // Record 2: Middle - Printed
  await addRecord(db, personId, "Dřívější záznam 2",
      now.subtract(const Duration(hours: 2)), true);

  // Record 3: Recent - Printed
  await addRecord(db, personId, "Dřívější záznam 3",
      now.subtract(const Duration(hours: 1)), true);

  // Record 4: Newest (Hudební terapie) - NOT PRINTED
  await addRecord(db, personId, "Hudební terapie", now, false);

  // debugPrint('SCENARIO: Records created. Verifying DB state...');

  // 3. Verify DB State (Read-After-Write)
  final records = await db.getRecordsByParticipantID(personId);
  // Sort by Date to match PDF order
  records.sort((a, b) => a.casZaznamu!.compareTo(b.casZaznamu!));

  bool verificationPassed = true;
  for (var r in records) {
    // debugPrint('DB CHECK: "${r.nazev}" -> isPrinted: ${r.isPrinted}');

    if (r.nazev == "Hudební terapie") {
      if (r.isPrinted) {
        debugPrint('!!! ERROR: Hudební terapie SHOULD form NOT be printed !!!');
        verificationPassed = false;
      }
    } else {
      if (!r.isPrinted) {
        debugPrint('!!! ERROR: ${r.nazev} SHOULD be printed !!!');
        verificationPassed = false;
      }
    }
  }

  if (!verificationPassed) {
    debugPrint('SCENARIO FAILED: DB State is incorrect. Aborting UI launch.');
    return;
  }

  // debugPrint('SCENARIO: DB Verification PASSED. Launching UI...');

  // 4. Launch App
  runApp(buildDevAppWithBanner(
    title: 'Print Verify Append',
    bannerMessage: 'APPEND VERIFY',
    bannerIcon: Icons.playlist_add_check,
    home: DevAutoPilot(
      personId: personId,
    ),
  ));
}

class DevAutoPilot extends StatefulWidget {
  final int personId;
  const DevAutoPilot({super.key, required this.personId});

  @override
  State<DevAutoPilot> createState() => _DevAutoPilotState();
}

class _DevAutoPilotState extends State<DevAutoPilot> {
  bool _navigated = false;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final service = PrintCenterService();
        final controller = PrintCenterController(service);
        controller.init();
        return controller;
      },
      child: Consumer<PrintCenterController>(
        builder: (context, ctrl, _) {
          if (ctrl.loadingParticipants) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          if (!_navigated && ctrl.participants.isNotEmpty) {
            // Auto-navigate to our person
            // Note: ctrl.participants might not have the freshest 'wasPrinted' flag if it was loaded before our update.
            // But main() update should have happened before UI init.

            final person = ctrl.participants.firstWhere(
                (p) => p.id == widget.personId,
                orElse: () => ctrl.participants.first);

            // Force local update just in case memory cache is stale
            person.wasPrinted = true;

            _navigated = true;
            // Schedule navigation
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider.value(
                    value: context.read<PrintCenterController>(),
                    child: PersonAndModeFlowPage(
                      initialParticipant: person,
                      initialMode: PrintMode.append,
                    ),
                  ),
                ),
              );
            });
          }

          return const Scaffold(
            body: Center(child: Text('Redirecting to Append Scenario...')),
          );
        },
      ),
    );
  }
}
