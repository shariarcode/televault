import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:uuid/uuid.dart';
import '../../../core/database/local_database.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/network/telegram_bridge_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../files/providers/files_provider.dart';
import '../../telegram_cloud/presentation/upload_caption_sheet.dart';
import '../../telegram_cloud/providers/cloud_sync_provider.dart';

/// Quick Document Scanner Sheet:
/// Captures 1 or more document/receipt pages via Camera or Gallery, builds a real
/// multi-page `.pdf` file in Downloads, indexes it in SQLite, and optionally
/// queues it for Telegram Cloud upload (with caption & optional AES-256 encryption).
Future<void> showDocumentScannerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _DocumentScannerSheet(),
  );
}

class _DocumentScannerSheet extends ConsumerStatefulWidget {
  const _DocumentScannerSheet();

  @override
  ConsumerState<_DocumentScannerSheet> createState() =>
      _DocumentScannerSheetState();
}

class _DocumentScannerSheetState extends ConsumerState<_DocumentScannerSheet> {
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _pages = [];
  final TextEditingController _nameCtrl = TextEditingController(
    text: 'Scan_${DateTime.now().year}_${DateTime.now().month}_${DateTime.now().day}',
  );
  bool _isGenerating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _capturePage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() => _pages.add(picked));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera/Gallery error: $e')),
        );
      }
    }
  }

  Future<void> _createPdf({required bool alsoUpload}) async {
    if (_pages.isEmpty) return;
    setState(() => _isGenerating = true);

    try {
      final pdfDoc = pw.Document();
      for (final pageFile in _pages) {
        final bytes = await File(pageFile.path).readAsBytes();
        final img = pw.MemoryImage(bytes);
        pdfDoc.addPage(
          pw.Page(
            build: (pw.Context ctx) => pw.Center(
              child: pw.Image(img, fit: pw.BoxFit.contain),
            ),
          ),
        );
      }

      final cleanTitle = _nameCtrl.text.trim().isEmpty
          ? 'TeleVault_Scan_${DateTime.now().millisecondsSinceEpoch}'
          : _nameCtrl.text.trim().replaceAll('.pdf', '');
      final pdfName = '$cleanTitle.pdf';

      final dir = await getApplicationDocumentsDirectory();
      final outPath = p.join(dir.path, pdfName);
      final pdfBytes = await pdfDoc.save();
      await File(outPath).writeAsBytes(pdfBytes, flush: true);

      final hash = await TelegramBridgeClient.computeFileSha256(
        filePath: outPath,
        fileName: pdfName,
        sizeBytes: pdfBytes.length,
      );

      final item = VaultFileItem(
        id: const Uuid().v4(),
        name: pdfName,
        path: outPath,
        folderName: 'Download',
        sizeBytes: pdfBytes.length,
        modifiedAt: DateTime.now(),
        category: FileCategory.docs,
        sha256Hash: hash,
      );

      await LocalDatabase.instance.upsertFile(item);
      await ref.read(filesProvider.notifier).refreshFiles();

      if (mounted) {
        Navigator.of(context).pop();
        if (alsoUpload) {
          final uploadRes = await showUploadCaptionSheet(
            context,
            files: [item],
            suggestedTag: '#scan',
          );
          if (uploadRes != null) {
            await ref.read(cloudSyncProvider.notifier).enqueueFiles(
                  [item],
                  caption: uploadRes.caption,
                  vaultPassphrase: uploadRes.vaultPassphrase,
                );
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saved PDF "$pdfName" to Downloads.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF generation failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 20, 22, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Document Scanner (PDF)',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Capture receipts or documents, merge into a PDF, and save to Downloads or Telegram Cloud.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: 'PDF File Name',
              filled: true,
              fillColor: AppTheme.surfaceCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _capturePage(ImageSource.camera),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _capturePage(ImageSource.gallery),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Add Page'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${_pages.length} page(s) added',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _pages.isEmpty || _isGenerating
                      ? null
                      : () => _createPdf(alsoUpload: false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text('Save PDF'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _pages.isEmpty || _isGenerating
                      ? null
                      : () => _createPdf(alsoUpload: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.obsidianPill,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(_isGenerating ? 'Building PDF...' : 'PDF + Telegram'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
