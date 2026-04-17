import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../models/report_model.dart';

class PdfGenerator {
  static const String _keteranganDelimiter = '|||';
  static const Map<String, List<String>> _defaultLeftLabels = {
    'Draught Survey': [
      'Kondisi Vessel / Tongkang\n(Visual Check)',
      'Kondisi Batubara di\nVessel / Tongkang',
      'Kondisi Pembongkaran',
      'Kondisi Pembongkaran',
      'Initial Draught',
      'Final Draught',
      'Total Initial Draught\n(MT)',
    ],
    'Sampling': [
      'Pengambilan\nSample',
      'Proses\nPenyegelan\nSample',
      'Hasil Proses\nSampling',
      'Proses\nPenurunan\nSample',
    ],
    'Preparasi': [
      'Crushing 4,75 mESH',
      'RSD (Pengambilan\n1/8 Sample &\nPembuangan 7/8\nSample)',
      'Sample 1/8 Crusher\njadi 4,75 mm',
      'Packing 4,75 Basah',
      'Penentuan ADL\nAwal',
      'Penentuan ADL\nAkhir',
      'Formulir ADL',
      'Packing 4,75\nKering',
      'RSD dari sample\n(TM + GA 4kg)',
      'Crusher 0.212 mm\n(mess 60)',
      'Packing Mess 60',
      'Penentuan RM',
      'Penentuan TM',
      'Segel Umpire\nSample',
      'Penentuan IM',
      'Penentuan CALOR',
    ],
  };
  static const double _pairRowHeight = 165;
  static const double _fullWidthRowHeight = 300;
  static const double _maxTableHeightPerPage = 660;

  static Future<File> generateReport(Report report) async {
    final pdf = pw.Document();

    // 1. Pre-load and separate photos
    final List<ReportPhoto> formPhotos = [];
    final List<ReportPhoto> documentationPhotos = [];

    final sortedPhotos = List<ReportPhoto>.from(report.photos);
    sortedPhotos.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    for (final photo in sortedPhotos) {
      final bytes = await _loadPhotoBytes(photo);
      final loadedPhoto = photo.copyWith(bytes: bytes);

      if (photo.photoType == 'form') {
        formPhotos.add(loadedPhoto);
      } else {
        documentationPhotos.add(loadedPhoto);
      }
    }

    // 2. Page 1: COVER
    pdf.addPage(_buildCoverPage(report));

    // 3. Page 2-11: DOCUMENTS (FORM) - Exactly 10 pages
    // One photo per page
    for (int i = 0; i < 10; i++) {
      final photo = i < formPhotos.length ? formPhotos[i] : null;
      pdf.addPage(_buildDocumentPage(photo, i + 2, report));
    }

    // 4. Page 12+: DYNAMIC DOCUMENTATION PAGES GROUPED BY CATEGORY
    final Map<String, List<ReportPhoto>> groupedPhotos = {};
    for (var cat in ['Draught Survey', 'Sampling', 'Preparasi']) {
      groupedPhotos[cat] = documentationPhotos
          .where((p) => p.category == cat)
          .toList();
    }

    // Add any "Lain-lain" categories if they exist
    final otherPhotos = documentationPhotos
        .where(
          (p) =>
              !['Draught Survey', 'Sampling', 'Preparasi'].contains(p.category),
        )
        .toList();
    if (otherPhotos.isNotEmpty) groupedPhotos['Lain-lain'] = otherPhotos;

    int currentPageNum = 12;

    // Category mapping for Headers
    final categoryMeta = {
      'Draught Survey': {
        'id': 'I',
        'title': 'Dokumentasi Draught Survey & Kondisi Vessel / Tongkang',
      },
      'Sampling': {'id': 'II', 'title': 'Dokumentasi Sampling'},
      'Preparasi': {'id': 'III', 'title': 'Dokumentasi Preparasi'},
      'Lain-lain': {'id': 'V', 'title': 'Dokumentasi Tambahan'},
    };

    groupedPhotos.forEach((category, photos) {
      if (photos.isEmpty) return;

      final meta = categoryMeta[category] ?? {'id': '?', 'title': category};
      final lampiranBaseId = meta['id']!;
      final pageTitle = meta['title']!;

      int photoIdx = 0;
      int categoryPhotoCount = photos.length;
      int categoryRowIndex = 0;
      final List<_PageRowData> allRows = [];

      while (photoIdx < categoryPhotoCount) {
        final currentRowIndex = categoryRowIndex++;
        final p1 = photos[photoIdx++];
        ReportPhoto? p2;
        final displayIdx = photoIdx - 1;

        if (!p1.isFullWidth &&
            photoIdx < categoryPhotoCount &&
            !photos[photoIdx].isFullWidth) {
          p2 = photos[photoIdx++];
        }

        final label = p1.customLabel.isNotEmpty
            ? p1.customLabel
            : _getDefaultLeftLabel(category, currentRowIndex);
        final rowHeight = p1.isFullWidth ? _fullWidthRowHeight : _pairRowHeight;

        allRows.add(
          _PageRowData(
            label: label,
            p1: p1,
            p2: p2,
            baseIdx: displayIdx + 1,
            rowHeight: rowHeight,
          ),
        );
      }

      final List<List<_PageRowData>> pagedRows = [];
      List<_PageRowData> currentRows = [];
      double currentHeight = 0;

      for (final row in allRows) {
        final nextHeight = currentHeight + row.rowHeight;
        if (currentRows.isNotEmpty && nextHeight > _maxTableHeightPerPage) {
          pagedRows.add(currentRows);
          currentRows = [];
          currentHeight = 0;
        }
        currentRows.add(row);
        currentHeight += row.rowHeight;
      }
      if (currentRows.isNotEmpty) {
        pagedRows.add(currentRows);
      }

      final pagesForThisCategory = pagedRows.length;
      int categoryPageIdx = 0;
      for (final pageRows in pagedRows) {
        // Handle Lampiran ID (I-A, I-B, or just II if only 1 page)
        String lampiranId = lampiranBaseId;
        // If more than 1 page for this category or it's a multi-page category traditionally
        // The screenshots show I-A, I-B, II (single), III-A, III-B, III-C, IV-D.
        // Wait, IV-D belongs to Preparasi too.
        // I will use a simple logic: if >1 page, add suffix.
        // For Preparasi, if it's the 4th page, maybe use IV? Let's just use suffixes for now.
        if (pagesForThisCategory > 1 ||
            lampiranBaseId == 'I' ||
            lampiranBaseId == 'III') {
          lampiranId =
              '$lampiranBaseId-${String.fromCharCode(65 + categoryPageIdx)}';
        }

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(30),
            build: (context) => pw.Column(
              children: [
                pw.Center(
                  child: pw.Text(
                    'Lampiran $lampiranId',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Center(
                  child: pw.Text(
                    pageTitle,
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),

                pw.Table(
                  border: pw.TableBorder.all(
                    color: PdfColors.black,
                    width: 0.5,
                  ),
                  columnWidths: {
                    0: const pw.FixedColumnWidth(110),
                    1: const pw.FlexColumnWidth(),
                    2: const pw.FixedColumnWidth(110),
                  },
                  children: pageRows.map((row) {
                    if (row.p1!.isFullWidth) {
                      return pw.TableRow(
                        children: [
                          _buildLabelCell(row.label, row.rowHeight),
                          _buildSinglePhotoCell(
                            row.p1!,
                            row.baseIdx,
                            row.rowHeight,
                          ),
                          _buildKeteranganCell(row.p1, row.rowHeight),
                        ],
                      );
                    } else {
                      return pw.TableRow(
                        children: [
                          _buildLabelCell(row.label, row.rowHeight),
                          _buildPhotoPairCell(
                            row.p1,
                            row.p2,
                            row.baseIdx,
                            row.rowHeight,
                          ),
                          _buildKeteranganCell(row.p1, row.rowHeight),
                        ],
                      );
                    }
                  }).toList(),
                ),

                pw.Spacer(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'ID: ${report.referenceId}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.Text(
                      'Tgl: ${_formatDate(report.date)}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.Text(
                      'Halaman ${currentPageNum++}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        categoryPageIdx++;
      }
    });

    // Save to file
    final outputDir = await getApplicationDocumentsDirectory();
    final sanitizedRef = report.referenceId.replaceAll(
      RegExp(r'[<>:"/\\|?*]'),
      '_',
    );
    final fileName =
        'Laporan_${sanitizedRef}_${DateTime.now().millisecondsSinceEpoch}.pdf';
    final file = File('${outputDir.path}/$fileName');
    await file.writeAsBytes(await pdf.save());

    return file;
  }

  static pw.Page _buildCoverPage(Report report) {
    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (context) => pw.Container(
        padding: const pw.EdgeInsets.all(50),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.SizedBox(height: 50),
            pw.Text(
              'LAPORAN KEGIATAN PENGAWASAN',
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              'KUANTITAS DAN KUALITAS BATUBARA',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.Spacer(),

            // Image Placeholder
            pw.Container(
              height: 250,
              width: 350,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 2),
              ),
              alignment: pw.Alignment.center,
              child: pw.Text(
                'DOKUMENTASI UTAMA',
                style: const pw.TextStyle(color: PdfColors.grey400),
              ),
            ),

            pw.Spacer(),

            // Info Table
            pw.Table(
              columnWidths: {
                0: const pw.FixedColumnWidth(150),
                1: const pw.FlexColumnWidth(),
              },
              children: [
                _buildCoverRow('PEMASOK', report.pemasok),
                _buildCoverRow('NAMA KAPAL', report.namaKapal),
                _buildCoverRow('SHIPMENT', report.shipment),
                _buildCoverRow('JOB NO', report.jobNo),
              ],
            ),
            pw.SizedBox(height: 50),
            pw.Divider(),
            pw.Text(
              'Tanggal Laporan: ${_formatDate(report.date)}',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  static pw.TableRow _buildCoverRow(String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 8),
          child: pw.Text(
            label,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 8),
          child: pw.Text(': $value'),
        ),
      ],
    );
  }

  static pw.Page _buildDocumentPage(
    ReportPhoto? photo,
    int pageNum,
    Report report,
  ) {
    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (context) => pw.Column(
        children: [
          pw.Text(
            'DOKUMEN PENDUKUNG (Halaman $pageNum)',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 10),
          if (photo?.bytes != null)
            pw.Expanded(
              child: pw.Center(
                child: pw.Image(
                  pw.MemoryImage(photo!.bytes!),
                  fit: pw.BoxFit.contain,
                ),
              ),
            )
          else
            pw.Expanded(
              child: pw.Container(
                width: double.infinity,
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(
                    color: PdfColors.grey200,
                    style: pw.BorderStyle.dashed,
                  ),
                ),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  'SLOT DOKUMEN KOSONG',
                  style: const pw.TextStyle(
                    color: PdfColors.grey300,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          pw.SizedBox(height: 10),
          pw.Divider(color: PdfColors.grey300),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'ID: ${report.referenceId}',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey500,
                ),
              ),
              pw.Text(
                'Dokumen Pendukung',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildLabelCell(String text, double rowHeight) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      height: rowHeight,
      alignment: pw.Alignment.topLeft,
      child: pw.Text(
        text,
        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  static pw.Widget _buildSinglePhotoCell(
    ReportPhoto photo,
    int index,
    double rowHeight,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      height: rowHeight,
      child: _buildPhotoBox(
        photo,
        index,
        height: rowHeight - 20,
        isLarge: true,
        fit: pw.BoxFit.contain,
      ),
    );
  }

  static pw.Widget _buildPhotoPairCell(
    ReportPhoto? p1,
    ReportPhoto? p2,
    int baseIdx,
    double rowHeight,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 5),
      height: rowHeight,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
        children: [
          _buildPhotoBox(p1, baseIdx, height: rowHeight - 20),
          pw.SizedBox(width: 8),
          _buildPhotoBox(p2, baseIdx + 1, height: rowHeight - 20),
        ],
      ),
    );
  }

  static pw.Widget _buildPhotoBox(
    ReportPhoto? photo,
    int index, {
    required double height,
    bool isLarge = false,
    pw.BoxFit fit = pw.BoxFit.cover,
  }) {
    return pw.Container(
      width: isLarge ? 240 : 110,
      height: height,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
        color: photo?.bytes == null ? PdfColors.grey100 : null,
      ),
      child: photo?.bytes != null
          ? pw.Image(pw.MemoryImage(photo!.bytes!), fit: fit)
          : pw.Center(
              child: pw.Text(
                'SLOT ${index.toString().padLeft(2, '0')}',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey400,
                ),
              ),
            ),
    );
  }

  static pw.Widget _buildKeteranganCell(ReportPhoto? photo, double rowHeight) {
    final parsed = _parseCaption(photo?.caption ?? '');
    final keteranganTitle = parsed.$1.isNotEmpty ? parsed.$1 : 'Keterangan';
    final keteranganBody = parsed.$2;
    final hasCaption = keteranganBody.isNotEmpty;

    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      height: rowHeight,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            keteranganTitle,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (hasCaption)
            pw.Text(keteranganBody, style: const pw.TextStyle(fontSize: 9))
          else ...[
            pw.Text('................', style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 4),
            pw.Text('................', style: const pw.TextStyle(fontSize: 9)),
          ],
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  static String _getDefaultLeftLabel(String category, int index) {
    final labels = _defaultLeftLabels[category];
    if (labels == null || labels.isEmpty) return category;
    if (index < labels.length) return labels[index];
    return labels.last;
  }

  static (String, String) _parseCaption(String rawCaption) {
    if (rawCaption.contains(_keteranganDelimiter)) {
      final parts = rawCaption.split(_keteranganDelimiter);
      final title = parts.isNotEmpty ? parts.first.trim() : '';
      final body = parts.length > 1
          ? parts.sublist(1).join(_keteranganDelimiter).trim()
          : '';
      return (title, body);
    }
    return ('', rawCaption.trim());
  }

  static Future<Uint8List?> _loadPhotoBytes(ReportPhoto photo) async {
    try {
      final localFile = File(photo.localPath);
      if (await localFile.exists()) {
        return await localFile.readAsBytes();
      }
    } catch (_) {}

    final storageUrl = photo.storageUrl;
    if (storageUrl == null || storageUrl.isEmpty) {
      return null;
    }

    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(storageUrl));
      final response = await request.close();
      if (response.statusCode == 200) {
        return await consolidateHttpClientResponseBytes(response);
      }
    } catch (_) {}

    return null;
  }
}

class _PageRowData {
  final String label;
  final ReportPhoto? p1;
  final ReportPhoto? p2;
  final int baseIdx;
  final double rowHeight;

  _PageRowData({
    required this.label,
    this.p1,
    this.p2,
    required this.baseIdx,
    required this.rowHeight,
  });
}
