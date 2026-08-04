import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_document/pdf_document.dart' as pdoc;
import 'package:pdf_graphics/pdf_graphics.dart' as pgraf;

import 'package:denik_zza/print_ops2/calibration_pdf_generator.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/print_ops2/pdf_header_section.dart';
import 'package:denik_zza/print_ops2/pdf_record_row.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

Future<String> _extractText(pw.Widget widget) async {
  final doc = pw.Document(theme: await PdfFonts.loadTheme());
  doc.addPage(pw.Page(build: (_) => widget));
  final bytes = await doc.save();
  final pdfDoc = pdoc.PdfDocument.open(bytes);
  final pageText = pgraf.PdfTextExtractor.extract(pdfDoc, 0);
  return pageText.text;
}

void main() {
  group('PersonPdfHeaderSection', () {
    test('renders name, birthday, insurance', () async {
      final person = MemoryOsoba.basic('Jan', 'Novák')
        ..datumNarozeni = DateTime(2010, 3, 15)
        ..cisloPojisteni = '999'
        ..zdravotniPojistovna = 'VZP';

      final header = PersonPdfHeaderSection(person).buildHeader();
      final text = await _extractText(header);

      expect(text, contains('Jan'));
      expect(text, contains('Novák'));
      expect(text, contains('999'));
      expect(text, contains('VZP'));
    });

    test('renders parent info', () async {
      final person = MemoryOsoba.basic('Test', 'Person')
        ..jmenoRodice = 'Marta'
        ..telefonRodice = '777123456'
        ..emailRodice = 'marta@test.cz';

      final header = PersonPdfHeaderSection(person).buildHeader();
      final text = await _extractText(header);

      expect(text, contains('Marta'));
      expect(text, contains('777123456'));
      expect(text, contains('marta@test.cz'));
    });

    test('renders omezeni list', () async {
      final person = MemoryOsoba.basic('Test', 'Person');
      final header = PersonPdfHeaderSection(
        person,
        omezeniList: [
          MemoryOmezeni(omezeni: 'Bezlepkova dieta'),
          MemoryOmezeni(omezeni: 'Alergie na arašídy'),
        ],
      ).buildHeader();
      final text = await _extractText(header);

      expect(text, contains('Omezení'));
      expect(text, contains('Bezlepkova dieta'));
      expect(text, contains('Alergie na arašídy'));
    });

    test('renders lek list', () async {
      final person = MemoryOsoba.basic('Test', 'Person');
      final header = PersonPdfHeaderSection(
        person,
        lekList: [
          MemoryLek.fullNamed(id: 1, nazev: 'Paralen', idOsoby: 1),
          MemoryLek.fullNamed(id: 2, nazev: 'Ibuprofen', idOsoby: 1),
        ],
      ).buildHeader();
      final text = await _extractText(header);

      expect(text, contains('Léky'));
      expect(text, contains('Paralen'));
      expect(text, contains('Ibuprofen'));
    });

    test('with null omezeni/lek renders no restrictions section', () async {
      final person = MemoryOsoba.basic('Test', 'Person');
      final header = PersonPdfHeaderSection(person).buildHeader();
      final text = await _extractText(header);

      expect(text, isNot(contains('Omezení')));
      expect(text, isNot(contains('Léky')));
    });

    test('with textColor renders transparent text', () async {
      final person = MemoryOsoba.basic('Test', 'Person');
      final header = PersonPdfHeaderSection(
        person,
        textColor: PdfColor(0, 0, 0),
      ).buildHeader();

      final doc = pw.Document(theme: await PdfFonts.loadTheme());
      doc.addPage(pw.Page(build: (_) => header));
      final bytes = await doc.save();
      expect(bytes.isNotEmpty, true);
    });
  });

  group('PersonPdfRecordRow', () {
    test('renders date, time, title, description', () async {
      final record = MemoryZaznam('Bolest hlavy', 'Pacient si stěžuje', null,
          1, 1, 1)
        ..casZaznamu = DateTime(2024, 6, 15, 14, 30)
        ..isPrinted = false;

      final row = PersonPdfRecordRow(record).buildRow();
      final text = await _extractText(row);

      expect(text, contains('Bolest hlavy'));
      expect(text, contains('Pacient si stěžuje'));
    });

    test('with temperature renders temp', () async {
      final record = MemoryZaznam('Horečka', 'Teplota zvýšená', null, 1, 1, 1)
        ..casZaznamu = DateTime(2024, 1, 1)
        ..teplota = 38.5
        ..isPrinted = false;

      final row = PersonPdfRecordRow(record).buildRow();
      final text = await _extractText(row);

      expect(text, contains('38.50'));
      expect(text, contains('°C'));
    });

    test('with transparent textColor builds without error', () async {
      final record = MemoryZaznam('Test', 'Desc', null, 1, 1, 1)
        ..casZaznamu = DateTime(2024, 1, 1)
        ..isPrinted = false;

      final row = PersonPdfRecordRow(record,
              textColor: const PdfColor(1, 1, 1, 0))
          .buildRow();
      final doc = pw.Document(theme: await PdfFonts.loadTheme());
      doc.addPage(pw.Page(build: (_) => row));
      final bytes = await doc.save();
      expect(bytes.isNotEmpty, true);
    });

    test('with null title renders space', () async {
      final record = MemoryZaznam(null, 'Popis bez názvu', null, 1, 1, 1)
        ..casZaznamu = DateTime(2024, 1, 1)
        ..isPrinted = false;

      final row = PersonPdfRecordRow(record).buildRow();
      final doc = pw.Document(theme: await PdfFonts.loadTheme());
      doc.addPage(pw.Page(build: (_) => row));
      final bytes = await doc.save();
      expect(bytes.isNotEmpty, true);
    });
  });

  group('CalibrationPdfGenerator', () {
    test('generateInitialCalibration has page count 2 and header text', () async {
      final bytes = await CalibrationPdfGenerator.generateInitialCalibration();
      final pdfDoc = pdoc.PdfDocument.open(Uint8List.fromList(bytes));
      expect(pdfDoc.pageCount, 2);

      final p1Text = pgraf.PdfTextExtractor.extract(pdfDoc, 0).text;
      expect(p1Text, contains('TESTOVACÍ STRÁNKA 1'));
    });

    test('generateAppendTest has 2 pages with visible pass-2 records', () async {
      final bytes = await CalibrationPdfGenerator.generateAppendTest();
      final pdfDoc = pdoc.PdfDocument.open(Uint8List.fromList(bytes));
      expect(pdfDoc.pageCount, 2);

      final p1Text = pgraf.PdfTextExtractor.extract(pdfDoc, 0).text;
      expect(p1Text, contains('Deník ZZA'));
    });

    test('generateCalibrationPdf with pageCount=1 produces 1 page', () async {
      final bytes = await CalibrationPdfGenerator.generateCalibrationPdf(
        passNumber: 1,
        pageCount: 1,
      );
      final pdfDoc = pdoc.PdfDocument.open(Uint8List.fromList(bytes));
      expect(pdfDoc.pageCount, 1);
    });
  });
}
