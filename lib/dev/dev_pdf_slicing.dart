import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/print_ops2/services/pdf_page_slicer.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:pdf/widgets.dart' as pw;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DevEnvironment.initialize();
  runApp(buildDevAppWithBanner(
    title: 'PDF Slicing Playground',
    bannerMessage: 'PDF Slicing & Sub-PDF Verification',
    bannerIcon: Icons.cut,
    home: const PdfSlicingDevScreen(),
  ));
}

class PdfSlicingDevScreen extends StatefulWidget {
  const PdfSlicingDevScreen({super.key});

  @override
  State<PdfSlicingDevScreen> createState() => _PdfSlicingDevScreenState();
}

class _PdfSlicingDevScreenState extends State<PdfSlicingDevScreen> {
  Uint8List? _fullPdfBytes;
  int _totalPages = 0;
  List<int>? _selectedIndices; // null = all
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _generateSourcePdf();
  }

  Future<void> _generateSourcePdf() async {
    final theme = await PdfFonts.loadTheme();
    final person = PdfTestHelper.makePerson(id: 1, wasPrinted: false);
    // 35 records spans ~3 pages
    final records = PdfTestHelper.makeRecords(count: 35, personId: 1);

    final t = GeneratePdfTemplate();
    final pages = await t.getPdfPages(
      theme: theme,
      osoba: person,
      zaznamList: records,
    );

    final doc = pw.Document();
    for (final p in pages) {
      doc.addPage(p);
    }
    final bytes = await doc.save();
    final count = PdfPageSlicer.getPageCount(bytes);

    if (mounted) {
      setState(() {
        _fullPdfBytes = bytes;
        _totalPages = count;
        _loading = false;
      });
    }
  }

  Uint8List _getPreviewBytes() {
    if (_fullPdfBytes == null) return Uint8List(0);
    return PdfPageSlicer.slicePdfBytes(_fullPdfBytes!, _selectedIndices);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final currentSubPageCount = _selectedIndices == null
        ? _totalPages
        : _selectedIndices!.length;

    return Scaffold(
      appBar: AppBar(
        title: Text('PDF Slicer Dev (Celkem: $_totalPages str., Výřez: $currentSubPageCount str.)'),
        actions: [
          IconButton(
            key: const Key('PdfSlicing_appBar_printButton'),
            icon: const Icon(Icons.print),
            tooltip: 'Tisk sub-PDF do tiskárny',
            onPressed: () async {
              final subPdf = _getPreviewBytes();
              await SystemInterface.instance.printPdf(
                name: 'Dev_Sliced_SubPDF',
                onLayout: (_) async => subPdf,
              );
            },
          ),
        ],
      ),
      body: Row(
        children: [
          SizedBox(
            width: 320,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Volba výřezu sub-PDF:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('PdfSlicing_select_allPages'),
                  title: const Text('Všechny strany (Celý PDF)'),
                  subtitle: Text('1..$_totalPages'),
                  selected: _selectedIndices == null,
                  onTap: () => setState(() => _selectedIndices = null),
                ),
                for (int i = 0; i < _totalPages; i++)
                  ListTile(
                    key: Key('PdfSlicing_select_page_$i'),
                    title: Text('Pouze strana ${i + 1}'),
                    selected: _selectedIndices != null &&
                        _selectedIndices!.length == 1 &&
                        _selectedIndices!.first == i,
                    onTap: () => setState(() => _selectedIndices = [i]),
                  ),
                if (_totalPages >= 2)
                  ListTile(
                    key: const Key('PdfSlicing_select_pages_continuation'),
                    title: const Text('Strany 2..3 (Konec bez P1)'),
                    subtitle: const Text('Pro ověření appendu bez předsádky'),
                    selected: _selectedIndices != null &&
                        _selectedIndices!.length == 2 &&
                        _selectedIndices![0] == 1 &&
                        _selectedIndices![1] == 2,
                    onTap: () => setState(() => _selectedIndices = [1, 2]),
                  ),
                const Divider(height: 32),
                FilledButton.icon(
                  key: const Key('PdfSlicing_action_printSubPdf'),
                  icon: const Icon(Icons.print),
                  label: Text('Tisk sub-PDF ($currentSubPageCount str.)'),
                  onPressed: () async {
                    final subPdf = _getPreviewBytes();
                    await SystemInterface.instance.printPdf(
                      name: 'Dev_Sliced_SubPDF',
                      onLayout: (_) async => subPdf,
                    );
                  },
                ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: PdfPreview(
              build: (_) => _getPreviewBytes(),
              useActions: false,
            ),
          ),
        ],
      ),
    );
  }
}
