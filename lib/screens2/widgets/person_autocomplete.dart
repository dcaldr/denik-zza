import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import '../shared/intake_types.dart';

class PersonAutocomplete extends StatefulWidget {
  final PersonSelectedCallback onPersonSelected;
  final IntakeRefreshCallback onRefresh;
  final List<MemoryOsoba> availablePersons;
  final MemoryOsoba? selectedPerson;
  final Key? textFieldKey;
  final FocusNode? focusNode;

  const PersonAutocomplete({
    super.key,
    required this.onPersonSelected,
    required this.onRefresh,
    required this.availablePersons,
    this.selectedPerson,
    this.textFieldKey,
    this.focusNode,
  });

  @override
  State<PersonAutocomplete> createState() => _PersonAutocompleteState();
}

class _PersonAutocompleteState extends State<PersonAutocomplete> {
  FocusNode? _internalFocusNode;
  late TextEditingController _textEditingController;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  // Show first name, last name for display string
  static String _displayStringForOption(MemoryOsoba option) =>
      '${option.jmeno} ${option.prijmeni}';

  @override
  void initState() {
    super.initState();
    final initialText = widget.selectedPerson != null &&
            widget.selectedPerson!.id != -1 &&
            (widget.selectedPerson!.jmeno.isNotEmpty ||
                widget.selectedPerson!.prijmeni.isNotEmpty)
        ? '${widget.selectedPerson!.jmeno} ${widget.selectedPerson!.prijmeni}'.trim()
        : '';
    _textEditingController = TextEditingController(text: initialText);
    _effectiveFocusNode.addListener(_handleFocusChanged);
  }

  void _handleFocusChanged() {
    if (_effectiveFocusNode.hasFocus && _textEditingController.text.isEmpty) {
      // Flutter's RawAutocomplete only updates options if value.text != _lastFieldText.
      // If _lastFieldText was already cached as empty while unfocused,
      // briefly toggling a zero-width space ensures shouldUpdateOptions is true,
      // opening the dropdown immediately on first focus.
      _textEditingController.value = const TextEditingValue(text: '\u200B');
      _textEditingController.value = TextEditingValue.empty;
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(PersonAutocomplete oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocusNode)?.removeListener(_handleFocusChanged);
      _effectiveFocusNode.addListener(_handleFocusChanged);
    }
    if (widget.selectedPerson != oldWidget.selectedPerson) {
      final newText = widget.selectedPerson != null &&
              widget.selectedPerson!.id != -1 &&
              (widget.selectedPerson!.jmeno.isNotEmpty ||
                  widget.selectedPerson!.prijmeni.isNotEmpty)
          ? '${widget.selectedPerson!.jmeno} ${widget.selectedPerson!.prijmeni}'.trim()
          : '';
      if (_textEditingController.text != newText) {
        _textEditingController.text = newText;
      }
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChanged);
    _internalFocusNode?.dispose();
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<MemoryOsoba>(
      focusNode: _effectiveFocusNode,
      textEditingController: _textEditingController,
      displayStringForOption: _displayStringForOption,
      optionsViewBuilder: (context, onSelected, options) {
        final dropdownWidth =
            (MediaQuery.sizeOf(context).width * 0.95).clamp(200.0, 600.0);
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4.0,
            child: SizedBox(
              width: dropdownWidth,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: 250.0,
                ),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final option = options.elementAt(index);
                    final birthDateStr = option.datumNarozeni != null
                        ? DateFormat('dd.MM.yyyy').format(option.datumNarozeni!)
                        : null;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 0.0,
                      ),
                      onTap: () => onSelected(option),
                      title: Text(
                        '${option.jmeno} ${option.prijmeni}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${birthDateStr != null ? "$birthDateStr | " : ""}ID: ${option.id}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
      optionsBuilder: (TextEditingValue textEditingValue) {
        // If the field is focused and empty, show all available persons
        // so the user can pick without typing.
        if (textEditingValue.text.isEmpty) {
          if (widget.availablePersons.isNotEmpty && _effectiveFocusNode.hasFocus) {
            return widget.availablePersons;
          }

          return const Iterable<MemoryOsoba>.empty();
        }

        // Handle empty available persons list
        if (widget.availablePersons.isEmpty) {
          return const Iterable<MemoryOsoba>.empty();
        }

        final query = textEditingValue.text;
        final results = widget.availablePersons
            .where((MemoryOsoba person) => person.matchesQuery(query))
            .toList();

        return results;
      },
      onSelected: (MemoryOsoba person) {
        widget.onPersonSelected(person);
      },
      fieldViewBuilder: (BuildContext context,
          TextEditingController textEditingController,
          FocusNode focusNode,
          VoidCallback onFieldSubmitted) {
        return ValueListenableBuilder<TextEditingValue>(
          valueListenable: textEditingController,
          builder: (context, value, _) {
            return TextField(
              key: widget.textFieldKey ??
                  const Key('IntakeForm_personSearch_input'),
              controller: textEditingController,
              focusNode: focusNode,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: value.text.isNotEmpty
                    ? IconButton(
                        key: const Key('IntakeForm_personSearch_clearButton'),
                        icon: const Icon(Icons.clear, size: 18),
                        tooltip: 'Vymazat',
                        onPressed: () {
                          textEditingController.clear();
                        },
                      )
                    : null,
                hintText: 'Vyhledat osobu',
                border: OutlineInputBorder(
                  borderRadius: AppRadii.inputRadius,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
