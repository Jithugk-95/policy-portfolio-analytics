import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/policy_record.dart';

class ExportService {
  static Uint8List _buildCsvBytes(List<PolicyRecord> records) {
    final rows = [
      PolicyRecord.exportHeaders,
      ...records.map((r) => r.toExportRow()),
    ];
    return Uint8List.fromList(utf8.encode(csv.encode(rows)));
  }

  static Uint8List _buildExcelBytes(List<PolicyRecord> records) {
    final excel = Excel.createExcel();
    final sheet = excel['Policies'];
    excel.setDefaultSheet('Policies');

    sheet.appendRow(
      PolicyRecord.exportHeaders.map((h) => TextCellValue(h)).toList(),
    );
    for (final r in records) {
      sheet.appendRow(
        r.toExportRow().map((v) => TextCellValue(v?.toString() ?? '')).toList(),
      );
    }
    return Uint8List.fromList(excel.encode() ?? []);
  }

  static Future<Uint8List> _buildPdfBytes(List<PolicyRecord> records) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (context) => [
          pw.Text(
            'Policy Portfolio Report (${records.length} policies)',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: PolicyRecord.exportHeaders,
            data: records.map((r) => r.toExportRow()).toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Renders ALL filtered records (even beyond screen) into a single PNG image.
  static Future<Uint8List> _buildFullTablePngBytes(
    List<PolicyRecord> records,
  ) async {
    const colWidths = [
      110.0, // Policy No
      160.0, // Name
      70.0, // Plan (T)
      90.0, // Mode
      100.0, // Sum Assured
      90.0, // Premium
      100.0, // Due Date(FUP)
      60.0, // PPT
      90.0, // Status
      100.0, // Last Paid
    ];
    const rowHeight = 32.0;
    const headerHeight = 38.0;
    const padding = 16.0;
    final totalWidth =
        colWidths.reduce((a, b) => a + b) + padding * 2;
    final totalHeight =
        headerHeight + (records.length * rowHeight) + padding * 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // White background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, totalWidth, totalHeight),
      Paint()..color = Colors.white,
    );

    void drawRow(
      List<Object?> cells,
      double y,
      double height, {
      required bool isHeader,
      bool shaded = false,
    }) {
      if (isHeader) {
        canvas.drawRect(
          Rect.fromLTWH(padding, y, totalWidth - padding * 2, height),
          Paint()..color = const Color(0xFF3F51B5),
        );
      } else if (shaded) {
        canvas.drawRect(
          Rect.fromLTWH(padding, y, totalWidth - padding * 2, height),
          Paint()..color = const Color(0xFFF5F7FA),
        );
      }

      var x = padding;
      for (var i = 0; i < cells.length && i < colWidths.length; i++) {
        final pb = ui.ParagraphBuilder(
          ui.ParagraphStyle(
            fontSize: isHeader ? 12 : 11,
            fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
            maxLines: 1,
            ellipsis: '...',
          ),
        )
          ..pushStyle(
            ui.TextStyle(
              color: isHeader ? Colors.white : Colors.black87,
            ),
          )
          ..addText(cells[i]?.toString() ?? '');
        final paragraph = pb.build()
          ..layout(ui.ParagraphConstraints(width: colWidths[i] - 8));
        canvas.drawParagraph(paragraph, Offset(x + 4, y + (height - 14) / 2));
        x += colWidths[i];
      }
    }

    drawRow(PolicyRecord.exportHeaders, padding, headerHeight, isHeader: true);
    for (var i = 0; i < records.length; i++) {
      drawRow(
        records[i].toExportRow(),
        padding + headerHeight + i * rowHeight,
        rowHeight,
        isHeader: false,
        shaded: i.isOdd,
      );
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(
      totalWidth.ceil(),
      totalHeight.ceil(),
    );
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// Saves the exported file to the local device and returns the saved path.
  static Future<String> saveToLocalDevice(
    List<PolicyRecord> records, {
    required String format,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'policy_portfolio_$ts.$format';
    final Uint8List bytes = switch (format) {
      'csv' => _buildCsvBytes(records),
      'xls' || 'xlsx' => _buildExcelBytes(records),
      'pdf' => await _buildPdfBytes(records),
      'png' => await _buildFullTablePngBytes(records),
      _ => _buildCsvBytes(records),
    };

    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, name: fileName)],
          text: 'Policy Portfolio Export',
        ),
      );
      return fileName;
    }

    Directory dir;
    final downloadsDir = Directory('/storage/emulated/0/Download');
    if (Platform.isAndroid && await downloadsDir.exists()) {
      dir = downloadsDir;
    } else {
      dir = await getApplicationDocumentsDirectory();
    }

    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Shares the exported file in the chosen format via the OS share sheet.
  static Future<void> shareAs(
    List<PolicyRecord> records, {
    required String format,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'policy_portfolio_$ts.$format';
    final (Uint8List bytes, String mime) = switch (format) {
      'csv' => (_buildCsvBytes(records), 'text/csv'),
      'xls' => (_buildExcelBytes(records), 'application/vnd.ms-excel'),
      'xlsx' => (
          _buildExcelBytes(records),
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      'pdf' => (await _buildPdfBytes(records), 'application/pdf'),
      'png' => (await _buildFullTablePngBytes(records), 'image/png'),
      _ => (_buildCsvBytes(records), 'text/csv'),
    };

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mime, name: fileName)],
        text: 'Policy Portfolio ($format)',
      ),
    );
  }
}
