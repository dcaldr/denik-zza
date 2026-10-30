import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_history_section.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';

// --- History Section Previews ---

@Preview(
  name: 'History Section - Empty',
  group: 'NewRecord',
  size: Size(800, 200),
)
Widget historySectionEmpty() => _previewHistory(isCompact: false);

@Preview(
  name: 'History Section - Compact Empty',
  group: 'NewRecord',
  size: Size(360, 150),
)
Widget historySectionCompactEmpty() => _previewHistory(isCompact: true);

Widget _previewHistory({required bool isCompact}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: EdgeInsets.all(isCompact ? 8 : 16),
        child: NewRecordHistorySection(
          isCompact: isCompact,
          recordCount: 0,
          historyHeaderKey: GlobalKey(),
          selectedParticipant: null,
          refreshCounter: 0,
          onRecordsLoaded: (_) {},
        ),
      ),
    ),
  );
}

// --- Record List Item Previews ---

@Preview(
  name: 'RecordListItem - Collapsed (tap to expand)',
  group: 'NewRecord',
  size: Size(800, 60),
)
Widget recordItemCollapsed() {
  return MaterialApp(
    home: Scaffold(
      body: RecordListItem(
        record: _previewRecord(
          nazev: 'Odřenina na koleni',
          popis:
              'Účastník upadl při běhu na hřišti. Ošetřeno dezinfekcí a náplastí.',
        ),
      ),
    ),
  );
}

@Preview(
  name: 'RecordListItem - With temperature (fever 38.5 °C)',
  group: 'NewRecord',
  size: Size(800, 60),
)
Widget recordItemWithTemperature() {
  return MaterialApp(
    home: Scaffold(
      body: RecordListItem(
        record: _previewRecord(
          nazev: 'Zvýšená teplota a bolest hlavy',
          popis: 'Podán Paralen 500mg, klid na lůžku na ošetřovně.',
          teplota: 38.5,
        ),
      ),
    ),
  );
}

@Preview(
  name: 'RecordListItem - Long description (tap to see full text)',
  group: 'NewRecord',
  size: Size(800, 250),
)
Widget recordItemLongDescription() {
  return MaterialApp(
    home: Scaffold(
      body: RecordListItem(
        record: _previewRecord(
          nazev: 'Pád z lezecké stěny',
          popis: 'Účastník spadl z výšky přibližně 2 metry. '
              'Stěžuje si na bolest pravého zápěstí. '
              'Aplikován studený obklad, znehybnění dlahováním. '
              'Doporučena návštěva lékaře k vyloučení zlomeniny. '
              'Zavolán rodič — informován o situaci.',
          isPrinted: true,
        ),
      ),
    ),
  );
}

MemoryZaznam _previewRecord({
  required String nazev,
  required String popis,
  bool isPrinted = false,
  double? teplota,
}) {
  return MemoryZaznam.fullNamed(
    idZaznamu: 1,
    casZaznamu: DateTime(2026, 9, 9, 21, 18),
    nazev: nazev,
    popis: popis,
    isPrinted: isPrinted,
    idAuthor: 1,
    idPacient: 1,
    poznamka: null,
    teplota: teplota,
    obrazekPath: null,
  );
}
