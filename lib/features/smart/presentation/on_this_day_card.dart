import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../telegram_cloud/presentation/upload_caption_sheet.dart';
import '../../telegram_cloud/providers/cloud_sync_provider.dart';
import '../providers/smart_features_provider.dart';
import 'media_thumbnail.dart';

/// "On This Day" Memory Card shown on the Home Screen when local/indexed photos
/// or videos match the current month & day from 1+ years ago.
class OnThisDayCard extends ConsumerWidget {
  const OnThisDayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memories = ref.watch(onThisDayMemoriesProvider);
    if (memories.isEmpty) return const SizedBox.shrink();

    final featured = memories.first;
    final yearsAgo = DateTime.now().year - featured.modifiedAt.year;
    final dateFmt = DateFormat('MMM dd, yyyy');

    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.borderSubtle.withOpacity(0.7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.telegramBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: AppTheme.telegramBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'On This Day • $yearsAgo ${yearsAgo == 1 ? "year" : "years"} ago',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.telegramBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                dateFmt.format(featured.modifiedAt),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              MediaThumbnail(
                file: featured,
                size: 62,
                borderRadius: 16,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      featured.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${memories.length} memory item${memories.length > 1 ? "s" : ""} from ${featured.modifiedAt.year} • ${FormatUtils.formatBytes(featured.sizeBytes)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showMemoriesPreviewSheet(context, ref, memories),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    side: const BorderSide(color: AppTheme.borderSubtle),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.photo_album_outlined, size: 17),
                  label: const Text(
                    'View Memories',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final result = await showUploadCaptionSheet(
                      context,
                      files: [featured],
                      suggestedTag: '#memory${featured.modifiedAt.year}',
                    );
                    if (result == null) return; // cancelled
                    await ref.read(cloudSyncProvider.notifier).enqueueFiles(
                          [featured],
                          caption: result.caption,
                          vaultPassphrase: result.vaultPassphrase,
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'Queued "${featured.name}" to Telegram Cloud.'),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.obsidianPill,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                  label: Text(
                    featured.isBackedUp ? 'Synced' : 'Back Up',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showMemoriesPreviewSheet(
    BuildContext context,
    WidgetRef ref,
    List<VaultFileItem> memories,
  ) {
    final dateFmt = DateFormat('MMM dd, yyyy');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'On This Day Memories',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Photos & videos captured on this day in past years',
                          style: TextStyle(
                              fontSize: 12.5, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final result = await showUploadCaptionSheet(
                        context,
                        files: memories,
                        suggestedTag: '#OnThisDay',
                      );
                      if (result == null) return;
                      await ref.read(cloudSyncProvider.notifier).enqueueFiles(
                            memories,
                            caption: result.caption,
                            vaultPassphrase: result.vaultPassphrase,
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.obsidianPill,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                    label: const Text('Back Up All'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...memories.map(
                (item) {
                  final yrs = DateTime.now().year - item.modifiedAt.year;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ListTile(
                      leading: MediaThumbnail(file: item, size: 46),
                      title: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '$yrs ${yrs == 1 ? "year" : "years"} ago (${dateFmt.format(item.modifiedAt)}) • ${FormatUtils.formatBytes(item.sizeBytes)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          item.isBackedUp
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_upload_outlined,
                          color: item.isBackedUp
                              ? AppTheme.success
                              : AppTheme.telegramBlue,
                        ),
                        onPressed: () async {
                          final result = await showUploadCaptionSheet(
                            context,
                            files: [item],
                            suggestedTag: '#memory${item.modifiedAt.year}',
                          );
                          if (result == null) return;
                          await ref
                              .read(cloudSyncProvider.notifier)
                              .enqueueFiles(
                                [item],
                                caption: result.caption,
                                vaultPassphrase: result.vaultPassphrase,
                              );
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
