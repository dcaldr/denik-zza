import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/widgets/custom_date_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:logger/logger.dart';
import '../database/database_wrapper.dart';
import '../database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';

class EventRegistrationForm extends StatefulWidget {
  final MemoryAction? action;

  const EventRegistrationForm({super.key, this.action});

  @override
  State<EventRegistrationForm> createState() => _EventRegistrationFormState();
}

class _EventRegistrationFormState extends State<EventRegistrationForm> {
  final Logger _logger = AppLogger.l;
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {
    'nadpis': TextEditingController(),
    'popis': TextEditingController(),
    'odkdy': TextEditingController(),
    'dokdy': TextEditingController(),
  };
  String? _folderPath;

  @override
  void initState() {
    super.initState();
    if (widget.action != null) {
      _controllers['nadpis']!.text = widget.action!.nadpis;
      _controllers['popis']!.text = widget.action!.popis ?? '';
      _controllers['odkdy']!.text =
          DateFormat('dd.MM.yyyy').format(widget.action!.odkdy);
      _controllers['dokdy']!.text =
          DateFormat('dd.MM.yyyy').format(widget.action!.dokdy);
      _folderPath = widget.action!.domovskyAdresarPath;
    }
    _controllers['odkdy']!.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controllers.forEach((_, controller) => controller.dispose());
    super.dispose();
  }

  bool _isSaving = false;

  DateTime? get _parsedStartDate {
    final text = _controllers['odkdy']!.text;
    if (text.isEmpty) return null;
    try {
      return DateFormat('dd.MM.yyyy').parseStrict(text);
    } catch (_) {
      return null;
    }
  }

  void _submitForm() async {
    if (_isSaving) return;
    try {
      if (_formKey.currentState!.validate()) {
        setState(() {
          _isSaving = true;
        });
        final dateFormat = DateFormat('dd.MM.yyyy');
        final odkdy = dateFormat.parseStrict(_controllers['odkdy']!.text);
        final dokdy = dateFormat.parseStrict(_controllers['dokdy']!.text);
        if (dokdy.isBefore(odkdy)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Datum konce nesmí být dříve než datum začátku.'),
              ),
            );
          }
          return;
        }
        String? finalPath = _folderPath;
        if (finalPath == null || finalPath.isEmpty) {
          final directory = await FileManager()
              .createNewEventDataDir(_controllers['nadpis']!.text);
          if (!mounted) return;
          if (directory == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Nepodařilo se vytvořit složku akce. Zkuste to znovu.'),
              ),
            );
            return;
          }
          finalPath = directory.path;
        }

        final newAction = MemoryAction(
          idAkce: widget.action?.idAkce,
          nadpis: _controllers['nadpis']!.text,
          popis: _controllers['popis']!.text,
          odkdy: odkdy,
          dokdy: dokdy,
          domovskyAdresarPath: finalPath,
        );

        if (widget.action == null) {
          final success = await DatabaseWrapper.getDatabase().addEvent(newAction);
          if (!mounted) return;

          final message =
              success ? 'Akce úspěšně přidána' : 'Přidání Akce se nezdařilo';
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));

          if (success) {
            final actions =
                await DatabaseWrapper.getDatabase().getAllZzaActions();
            if (!mounted) return;

            final lastAction = actions.last;
            if (lastAction.nadpis == _controllers['nadpis']!.text &&
                DateFormat('dd.MM.yyyy').format(lastAction.odkdy) ==
                    _controllers['odkdy']!.text &&
                DateFormat('dd.MM.yyyy').format(lastAction.dokdy) ==
                    _controllers['dokdy']!.text) {
              await DatabaseWrapper.getDatabase()
                  .updateCurrentEvent(lastAction.idAkce!);
            } else {
              _logger.e(
                  'Sanity check failed: Last action details do not match the form input.');
            }
            if (!mounted) return;
            Navigator.pushReplacement(
              context, NamedPageRoute(
                routeName: 'ActionDetailScreen',
                builder: (context) => ActionDetail(action: lastAction),
              ),
            );
          }
        } else {
          final updateResult =
              await DatabaseWrapper.getDatabase().updateEvent(action: newAction);
          if (!mounted) return;

          final message = updateResult > 0
              ? 'Akce úspěšně aktualizována'
              : 'Aktualizace Akce se nezdařila';
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));

          if (updateResult > 0) {
            final currentActionId =
                await DatabaseWrapper.getDatabase().getCurrentEventID();
            if (currentActionId == newAction.idAkce) {
              await FileManager().changeEvent(finalPath);
            }
            if (mounted) Navigator.pop(context);
          }
        }
      }
    } catch (error, stackTrace) {
      _logger.e(
        'Event registration failed.',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nepodařilo se uložit akci. Zkuste to znovu.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Založit akci')),
      drawer: const AppDrawer(),
      body: Padding(
        padding: AppSpacing.screenPadding,
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              _buildTextFormField('nadpis', 'Nadpis', 'Prosím zadejte nadpis'),
              AppSpacing.smallGap,
              _buildTextFieldWithCounter('popis', 'Popis', 130),
              AppSpacing.smallGap,
              Row(
                children: [
                  Expanded(
                      child: CustomDatePicker(
                          key: const Key('EventRegistrationForm_odkdy_input'),
                          controller: _controllers['odkdy']!,
                          labelText: 'Od kdy',
                          validatorText: 'Prosím zadejte datum začátku')),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                      child: CustomDatePicker(
                          key: const Key('EventRegistrationForm_dokdy_input'),
                          controller: _controllers['dokdy']!,
                          labelText: 'Do kdy',
                          validatorText: 'Prosím zadejte datum konce',
                          initialDate: _parsedStartDate,
                          firstDate: _parsedStartDate,
                          selectableDayPredicate: _parsedStartDate != null
                              ? (day) => !day.isBefore(_parsedStartDate!)
                              : null)),
                ],
              ),
              AppSpacing.mediumGap,
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.folder_outlined),
                title: const Text('Složka akce'),
                subtitle: Text(
                  _folderPath ?? 'Bude vytvořena automaticky',
                  key: const Key('EventRegistrationForm_folderPath_text'),
                  style: TextStyle(
                    color: _folderPath != null ? null : AppColors.greyTextLight,
                  ),
                ),
                trailing: OutlinedButton.icon(
                  key: const Key('EventRegistrationForm_pickFolder_button'),
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: const Text('Změnit'),
                  onPressed: () async {
                    final picked = await FilePicker.platform.getDirectoryPath(
                      dialogTitle: 'Vyberte složku akce',
                    );
                    if (picked != null && mounted) {
                      setState(() => _folderPath = picked);
                    }
                  },
                ),
              ),
              AppSpacing.largeGap,
              FilledButton(
                  key: const Key('EventRegistrationForm_submit_button'),
                  onPressed: _isSaving ? null : _submitForm,
                  child:
                      Text(widget.action == null ? 'Odeslat' : 'Aktualizovat')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextFormField(
      String key, String labelText, String validatorText) {
    return TextFormField(
      key: Key('EventRegistrationForm_${key}_input'),
      controller: _controllers[key],
      decoration: InputDecoration(
        labelText: labelText,
        border: const OutlineInputBorder(),
      ),
      validator: (value) =>
          value == null || value.isEmpty ? validatorText : null,
    );
  }

  Widget _buildTextFieldWithCounter(
      String key, String labelText, int maxLength) {
    return TextField(
      key: Key('EventRegistrationForm_${key}_input'),
      controller: _controllers[key],
      maxLines: 3,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: 'Maximálně $maxLength znaků',
        border: const OutlineInputBorder(),
      ),
    );
  }
}
