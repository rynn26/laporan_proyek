import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../providers/report_provider.dart';
import '../models/report_model.dart';

const String _keteranganDelimiter = '|||';
const Map<String, List<String>> _defaultLeftLabels = {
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

class ManagePhotosScreen extends StatelessWidget {
  const ManagePhotosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAFF),
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Media Laporan",
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 18),
        ),
      ),
      body: Consumer<ReportProvider>(
        builder: (context, provider, _) {
          final photos = provider.currentPhotos;
          final report = provider.currentReport;
          if (report == null) {
            return const Center(child: Text("Tidak ada laporan aktif."));
          }

          final docPhotos = photos.where((p) => p.photoType == 'form').toList();
          final fieldPhotos = photos
              .where((p) => p.photoType == 'documentation')
              .toList();

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ProgressSection(
                        current: photos.length,
                        max: report.maxPhotos,
                        photosPerPage: report.photosPerPage,
                      ),
                      const SizedBox(height: 32),

                      // --- SECTION 1: DOKUMEN ---
                      _SectionHeader(
                        title: "DOKUMEN PENDUKUNG",
                        subtitle: "Halaman 2-11 • Maks 10 Dokumen",
                        icon: Iconsax.document_text_1_copy,
                        onAddCamera: () =>
                            provider.pickPhotoFromCamera(photoType: 'form'),
                        onAddGallery: () =>
                            provider.pickPhotosFromGallery(photoType: 'form'),
                      ),
                      const SizedBox(height: 16),
                      if (docPhotos.isEmpty)
                        _EmptyState(message: "Belum ada dokumen pendukung.")
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: docPhotos.length,
                          itemBuilder: (context, index) {
                            final photo = docPhotos[index];
                            final globalIndex = photos.indexOf(photo);
                            return _DocumentCard(
                              photo: photo,
                              onDelete: () => provider.removePhoto(globalIndex),
                            );
                          },
                        ),

                      const SizedBox(height: 48),

                      // --- SECTION 2: LAPANGAN ---
                      _SectionHeader(
                        title: "DOKUMENTASI LAPANGAN",
                        subtitle: "Halaman 12+ • Format Tabel 3-Kolom",
                        icon: Iconsax.camera_copy,
                        onAddCamera: () => provider.pickPhotoFromCamera(
                          photoType: 'documentation',
                        ),
                        onAddGallery: () => provider.pickPhotosFromGallery(
                          photoType: 'documentation',
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _FieldGuideCard(),
                      const SizedBox(height: 12),
                      if (fieldPhotos.isEmpty)
                        _EmptyState(message: "Belum ada dokumentasi lapangan.")
                      else
                        Builder(
                          builder: (context) {
                            final cards = <Widget>[];
                            int idx = 0;
                            final categoryRowCounter = <String, int>{};

                            while (idx < fieldPhotos.length) {
                              final photo = fieldPhotos[idx];
                              final globalIndex = photos.indexOf(photo);
                              final categoryIndex =
                                  categoryRowCounter[photo.category] ?? 0;
                              categoryRowCounter[photo.category] =
                                  categoryIndex + 1;

                              ReportPhoto? secondPhoto;
                              int? secondGlobalIndex;
                              final canPair =
                                  !photo.isFullWidth &&
                                  idx + 1 < fieldPhotos.length &&
                                  !fieldPhotos[idx + 1].isFullWidth &&
                                  fieldPhotos[idx + 1].category ==
                                      photo.category;

                              if (canPair) {
                                secondPhoto = fieldPhotos[idx + 1];
                                secondGlobalIndex = photos.indexOf(secondPhoto);
                              }

                              cards.add(
                                _FieldPhotoCard(
                                  photo: photo,
                                  index: idx,
                                  secondaryPhoto: secondPhoto,
                                  autoLeftLabel: _getDefaultLeftLabel(
                                    photo.category,
                                    categoryIndex,
                                  ),
                                  onMetadataChanged: (type, cat, isFull, lbl) =>
                                      provider.updatePhotoMetadata(
                                        globalIndex,
                                        type,
                                        cat,
                                        isFull,
                                        lbl,
                                      ),
                                  onCaptionChanged: (caption) => provider
                                      .updateCaption(globalIndex, caption),
                                  onReplaceFromGallery: () => provider
                                      .replacePhotoFromGallery(globalIndex),
                                  onReplaceFromCamera: () => provider
                                      .replacePhotoFromCamera(globalIndex),
                                  onDelete: () =>
                                      provider.removePhoto(globalIndex),
                                  onAddSecondaryFromGallery: () =>
                                      provider.insertPhotoFromGalleryAt(
                                        globalIndex + 1,
                                        photoType: photo.photoType,
                                        category: photo.category,
                                      ),
                                  onAddSecondaryFromCamera: () =>
                                      provider.insertPhotoFromCameraAt(
                                        globalIndex + 1,
                                        photoType: photo.photoType,
                                        category: photo.category,
                                      ),
                                  onReplaceSecondaryFromGallery:
                                      secondGlobalIndex == null
                                      ? null
                                      : () => provider.replacePhotoFromGallery(
                                          secondGlobalIndex!,
                                        ),
                                  onReplaceSecondaryFromCamera:
                                      secondGlobalIndex == null
                                      ? null
                                      : () => provider.replacePhotoFromCamera(
                                          secondGlobalIndex!,
                                        ),
                                  onDeleteSecondary: secondGlobalIndex == null
                                      ? null
                                      : () => provider.removePhoto(
                                          secondGlobalIndex!,
                                        ),
                                ),
                              );

                              idx += canPair ? 2 : 1;
                            }

                            return Column(children: cards);
                          },
                        ),
                    ],
                  ),
                ),
              ),

              // Generate PDF
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.black12)),
                ),
                child: ElevatedButton.icon(
                  onPressed: photos.isEmpty || provider.isLoading
                      ? null
                      : () async {
                          final pdf = await provider.generatePdf();
                          if (pdf != null && context.mounted) {
                            Navigator.pushNamed(context, '/preview');
                          } else if (provider.error != null &&
                              context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(provider.error!),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                            provider.clearError();
                          }
                        },
                  icon: const Icon(Iconsax.document_copy, size: 20),
                  label: Text(
                    "Pratinjau PDF (${photos.length} Media)",
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF006CFF),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    minimumSize: const Size(double.infinity, 56),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onAddCamera,
    required this.onAddGallery,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF006CFF).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: const Color(0xFF006CFF), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11, color: Colors.black38),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _MiniButton(
              icon: Iconsax.camera_copy,
              label: "Kamera",
              onTap: onAddCamera,
            ),
            const SizedBox(width: 8),
            _MiniButton(
              icon: Iconsax.gallery_copy,
              label: "Galeri",
              onTap: onAddGallery,
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MiniButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.black12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: Colors.black54),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  final ReportPhoto photo;
  final VoidCallback onDelete;

  const _DocumentCard({required this.photo, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final file = File(photo.localPath);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: file.existsSync()
                ? Image.file(file, width: 60, height: 60, fit: BoxFit.cover)
                : Container(
                    width: 60,
                    height: 60,
                    color: Colors.grey.shade100,
                    child: const Icon(Icons.image_not_supported, size: 20),
                  ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              "Halaman Full (P2-11)",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(
              Iconsax.trash_copy,
              color: Colors.redAccent,
              size: 18,
            ),
          ),
        ],
      ),
    ).animate().slideX();
  }
}

class _FieldPhotoCard extends StatefulWidget {
  final ReportPhoto photo;
  final int index;
  final ReportPhoto? secondaryPhoto;
  final String autoLeftLabel;
  final Function(String, String, bool, String) onMetadataChanged;
  final Function(String) onCaptionChanged;
  final Future<void> Function() onReplaceFromGallery;
  final Future<void> Function() onReplaceFromCamera;
  final VoidCallback onDelete;
  final Future<void> Function() onAddSecondaryFromGallery;
  final Future<void> Function() onAddSecondaryFromCamera;
  final Future<void> Function()? onReplaceSecondaryFromGallery;
  final Future<void> Function()? onReplaceSecondaryFromCamera;
  final VoidCallback? onDeleteSecondary;

  const _FieldPhotoCard({
    required this.photo,
    required this.index,
    this.secondaryPhoto,
    required this.autoLeftLabel,
    required this.onMetadataChanged,
    required this.onCaptionChanged,
    required this.onReplaceFromGallery,
    required this.onReplaceFromCamera,
    required this.onDelete,
    required this.onAddSecondaryFromGallery,
    required this.onAddSecondaryFromCamera,
    this.onReplaceSecondaryFromGallery,
    this.onReplaceSecondaryFromCamera,
    this.onDeleteSecondary,
  });

  @override
  State<_FieldPhotoCard> createState() => _FieldPhotoCardState();
}

class _FieldPhotoCardState extends State<_FieldPhotoCard> {
  late TextEditingController _captionTitleCtrl;
  late TextEditingController _captionBodyCtrl;

  @override
  void initState() {
    super.initState();
    final (initialTitle, initialBody) = _splitKeterangan(widget.photo.caption);
    _captionTitleCtrl = TextEditingController(text: initialTitle);
    _captionBodyCtrl = TextEditingController(text: initialBody);
  }

  @override
  void didUpdateWidget(covariant _FieldPhotoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.id != widget.photo.id) {
      final (title, body) = _splitKeterangan(widget.photo.caption);
      _captionTitleCtrl.text = title;
      _captionBodyCtrl.text = body;
    }
  }

  @override
  void dispose() {
    _captionTitleCtrl.dispose();
    _captionBodyCtrl.dispose();
    super.dispose();
  }

  (String, String) _splitKeterangan(String raw) {
    if (raw.contains(_keteranganDelimiter)) {
      final parts = raw.split(_keteranganDelimiter);
      final title = parts.isNotEmpty ? parts.first.trim() : '';
      final body = parts.length > 1
          ? parts.sublist(1).join(_keteranganDelimiter).trim()
          : '';
      return (title, body);
    }
    return ('', raw);
  }

  String _composeKeterangan() {
    final title = _captionTitleCtrl.text.trim();
    final body = _captionBodyCtrl.text.trim();
    if (title.isEmpty) return body;
    return '$title$_keteranganDelimiter$body';
  }

  Future<void> _showPhotoActions({
    required Future<void> Function() onGallery,
    required Future<void> Function() onCamera,
    required VoidCallback onDelete,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Ganti Foto dari Galeri'),
                onTap: () async {
                  Navigator.pop(context);
                  await onGallery();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Ganti Foto dari Kamera'),
                onTap: () async {
                  Navigator.pop(context);
                  await onCamera();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Hapus Foto',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(context);
                  onDelete();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAddPhotoActions({
    required Future<void> Function() onGallery,
    required Future<void> Function() onCamera,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Upload dari Galeri'),
                onTap: () async {
                  Navigator.pop(context);
                  await onGallery();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Upload dari Kamera'),
                onTap: () async {
                  Navigator.pop(context);
                  await onCamera();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F6FF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _showPhotoActions(
                    onGallery: widget.onReplaceFromGallery,
                    onCamera: widget.onReplaceFromCamera,
                    onDelete: widget.onDelete,
                  ),
                  child: _PhotoSlot(
                    filePath: widget.photo.localPath,
                    label: 'Foto 1 (tap untuk ganti)',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (widget.secondaryPhoto == null) {
                      _showAddPhotoActions(
                        onGallery: widget.onAddSecondaryFromGallery,
                        onCamera: widget.onAddSecondaryFromCamera,
                      );
                      return;
                    }
                    _showPhotoActions(
                      onGallery: widget.onReplaceSecondaryFromGallery!,
                      onCamera: widget.onReplaceSecondaryFromCamera!,
                      onDelete: widget.onDeleteSecondary!,
                    );
                  },
                  child: _PhotoSlot(
                    filePath: widget.secondaryPhoto?.localPath,
                    label: widget.secondaryPhoto == null
                        ? 'Foto 2 kosong'
                        : 'Foto 2 (tap untuk ganti)',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => widget.onMetadataChanged(
                    widget.photo.photoType,
                    widget.photo.category,
                    false,
                    widget.photo.customLabel,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: widget.photo.isFullWidth
                        ? Colors.white
                        : const Color(0xFF006CFF).withValues(alpha: 0.1),
                    side: BorderSide(
                      color: widget.photo.isFullWidth
                          ? Colors.black12
                          : const Color(0xFF006CFF),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    "2 Gambar",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: widget.photo.isFullWidth
                          ? Colors.black54
                          : const Color(0xFF006CFF),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => widget.onMetadataChanged(
                    widget.photo.photoType,
                    widget.photo.category,
                    true,
                    widget.photo.customLabel,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: widget.photo.isFullWidth
                        ? const Color(0xFF006CFF).withValues(alpha: 0.1)
                        : Colors.white,
                    side: BorderSide(
                      color: widget.photo.isFullWidth
                          ? const Color(0xFF006CFF)
                          : Colors.black12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    "1 Gambar Full",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: widget.photo.isFullWidth
                          ? const Color(0xFF006CFF)
                          : Colors.black54,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              widget.photo.isFullWidth
                  ? "Mode fullscreen aktif: hanya 1 foto besar dipakai di PDF."
                  : "Mode 2 gambar: Foto 1 dan Foto 2 akan dipasangkan satu baris.",
              style: TextStyle(
                fontSize: 10,
                color: Colors.black.withValues(alpha: 0.55),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: widget.photo.category,
                isExpanded: true,
                onChanged: (val) => widget.onMetadataChanged(
                  widget.photo.photoType,
                  val!,
                  widget.photo.isFullWidth,
                  widget.photo.customLabel,
                ),
                items: ['Draught Survey', 'Sampling', 'Preparasi'].map((cat) {
                  return DropdownMenuItem(
                    value: cat,
                    child: Text(cat, style: const TextStyle(fontSize: 12)),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "LABEL KIRI (OTOMATIS)",
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.black45,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              widget.autoLeftLabel,
              style: const TextStyle(fontSize: 13, color: Colors.black87),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "JUDUL KETERANGAN",
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.black45,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: _captionTitleCtrl,
              onChanged: (_) => widget.onCaptionChanged(_composeKeterangan()),
              decoration: const InputDecoration(
                hintText: "Contoh: Keterangan CURAH",
                hintStyle: TextStyle(fontSize: 12, color: Colors.black26),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "ISI KETERANGAN",
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.black45,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: _captionBodyCtrl,
              onChanged: (_) => widget.onCaptionChanged(_composeKeterangan()),
              decoration: const InputDecoration(
                hintText: "Tambah Keterangan...",
                hintStyle: TextStyle(fontSize: 12, color: Colors.black26),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    ).animate().fadeIn();
  }
}

class _PhotoSlot extends StatelessWidget {
  final String? filePath;
  final String label;

  const _PhotoSlot({required this.filePath, required this.label});

  @override
  Widget build(BuildContext context) {
    final hasFile = filePath != null && filePath!.isNotEmpty;
    final file = hasFile ? File(filePath!) : null;
    final exists = file != null && file.existsSync();

    return Container(
      height: 130,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (exists)
              Image.file(file, fit: BoxFit.cover)
            else
              Container(
                color: Colors.grey.shade100,
                alignment: Alignment.center,
                child: const Icon(Icons.image_outlined, color: Colors.grey),
              ),
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldGuideCard extends StatelessWidget {
  const _FieldGuideCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: const Text(
        "Panduan cepat: upload 2 foto untuk satu baris. "
        "Tap kotak foto untuk ganti atau hapus gambar.",
        style: TextStyle(fontSize: 12, color: Colors.black54),
      ),
    );
  }
}

String _getDefaultLeftLabel(String category, int index) {
  final labels = _defaultLeftLabels[category];
  if (labels == null || labels.isEmpty) {
    return category;
  }
  if (index < labels.length) {
    return labels[index];
  }
  return labels.last;
}

class _EmptyState extends StatelessWidget {
  final String message;
  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.05),
          style: BorderStyle.solid,
        ),
      ),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(color: Colors.black26, fontSize: 13),
        ),
      ),
    );
  }
}

class _ProgressSection extends StatelessWidget {
  final int current;
  final int max;
  final int photosPerPage;

  const _ProgressSection({
    required this.current,
    required this.max,
    required this.photosPerPage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "PROGRES LAPORAN",
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white38,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "$current Media",
                  style: GoogleFonts.outfit(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  "dari maksimum $max slot tersedia",
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              value: max > 0 ? current / max : 0,
              backgroundColor: Colors.white10,
              color: const Color(0xFF006CFF),
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
            ),
          ),
        ],
      ),
    );
  }
}
