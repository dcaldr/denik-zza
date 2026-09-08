import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:flutter/material.dart';

/// Search input and Add Participant button row for ActionDetail.
class EventParticipantSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onAddParticipant;

  const EventParticipantSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onAddParticipant,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('EventDetail_searchField'),
            controller: controller,
            focusNode: focusNode,
            decoration: const InputDecoration(
              hintText: 'Hledat účastníka...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: AppRadii.inputRadius,
              ),
            ),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: AppSpacing.s),
        IconButton(
          key: const Key('EventDetail_addButton'),
          icon: const Icon(Icons.person_add),
          onPressed: onAddParticipant,
        ),
      ],
    );
  }
}
