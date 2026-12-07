import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../files/providers/files_provider.dart';
import '../../telegram_cloud/presentation/upload_caption_sheet.dart';
import '../../telegram_cloud/providers/cloud_sync_provider.dart';

/// Full-screen In-App Media & File Previewer:
/// - Pinch-to-zoom `InteractiveViewer` for real image files
/// - Clean file metadata & SHA-256 digest card
/// - Quick actions: Star, Upload (with Caption / AES-256 Encryption), Move to Recycle Bin
class MediaPreviewScreen extends ConsumerWidget {
  final VaultFileItem file;

  const MediaPreviewScreen({
    super.key,
    required this.file,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filesState = ref.watch(filesProvider);
    final liveFile = filesState.allFiles.firstWhere(
      (f) => f.id == file.id,
      orElse: () => file,
    );
    final dateFmt = DateFormat('MMM dd, yyyy • hh:mm a');
    final diskFile = File(liveFile.path);
    final isRealImage =
        liveFile.category == FileCategory.images && diskFile.existsSync();

    return Scaffold(
      backgroundColor: AppTheme.obsidianCard,
      appBar: AppBar(
        backgroundColor: AppTheme.obsidianCard,
        foregroundColor: Colors.white,
        title: Text(
          liveFile.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: liveFile.isStarred ? 'Unstar' : 'Star',
            icon: Icon(
              liveFile.isStarred
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: liveFile.isStarred ? Colors.amber : Colors.white,
            ),
            onPressed: () =>
                ref.read(filesProvider.notifier).toggleStarred(liveFile),
          ),
          IconButton(
            tooltip: 'Move to Recycle Bin',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
            onPressed: () async {
              await ref
                  .read(filesProvider.notifier)
                  .moveToRecycleBin(liveFile.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: isRealImage
                  ? InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.5,
                      child: Image.file(
                        diskFile,
                        fit: BoxFit.contain,
                      ),
                    )
                  : Container(
                      margin: const EdgeInsets.all(28),
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: AppTheme.obsidianElevated,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            liveFile.category.icon,
                            size: 64,
                            color: AppTheme.telegramSky,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            liveFile.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${FormatUtils.formatBytes(liveFile.sizeBytes)} • ${liveFile.folderName}',
                            style: const TextStyle(
                              color: AppTheme.textOnDarkMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: const BoxDecoration(
              color: AppTheme.obsidianElevated,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Modified: ${dateFmt.format(liveFile.modifiedAt)}',
                    style: const TextStyle(
                      color: AppTheme.textOnDarkMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  if (liveFile.sha256Hash != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'SHA-256: ${liveFile.sha256Hash!.substring(0, liveFile.sha256Hash!.length > 24 ? 24 : liveFile.sha256Hash!.length)}...',
                      style: const TextStyle(
                        color: AppTheme.textOnDarkMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final result = await showUploadCaptionSheet(
                          context,
                          files: [liveFile],
                        );
                        if (result == null) return;
                        await ref.read(cloudSyncProvider.notifier).enqueueFiles(
                              [liveFile],
                              caption: result.caption,
                              vaultPassphrase: result.vaultPassphrase,
                            );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  'Queued "${liveFile.name}" for Telegram Cloud.'),
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.telegramBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: Icon(
                        liveFile.isBackedUp
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_upload_rounded,
                        size: 18,
                      ),
                      label: Text(
                        liveFile.isBackedUp
                            ? 'Backed Up to Telegram'
                            : 'Upload / Encrypt to Telegram',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
