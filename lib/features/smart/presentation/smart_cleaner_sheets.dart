import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../files/providers/files_provider.dart';
import '../../telegram_cloud/presentation/upload_caption_sheet.dart';
import '../../telegram_cloud/providers/cloud_sync_provider.dart';
import '../providers/smart_features_provider.dart';
import 'media_thumbnail.dart';

/// 1. Old Screenshots Review Sheet (configurable threshold: 14 / 30 / 60 / 90 days).
void showOldScreenshotsSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      return Consumer(
        builder: (ctx, ref, _) {
          final smartState = ref.watch(smartFeaturesProvider);
          final screenshots = ref.watch(oldScreenshotsProvider);
          final dateFmt = DateFormat('MMM dd, yyyy');

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Old Screenshots Review',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Screenshots older than ${smartState.screenshotThresholdDays} days',
                  style: const TextStyle(
                      fontSize: 12.5, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [14, 30, 60, 90].map((days) {
                    final selected =
                        smartState.screenshotThresholdDays == days;
                    return ChoiceChip(
                      label: Text('${days}d+'),
                      selected: selected,
                      selectedColor: AppTheme.obsidianPill,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppTheme.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => ref
                          .read(smartFeaturesProvider.notifier)
                          .setScreenshotThresholdDays(days),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                if (screenshots.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                          'No old screenshots found for this age threshold.'),
                    ),
                  )
                else
                  ...screenshots.map(
                    (ss) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ListTile(
                        leading: MediaThumbnail(file: ss, size: 46),
                        title: Text(
                          ss.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${dateFmt.format(ss.modifiedAt)} • ${FormatUtils.formatBytes(ss.sizeBytes)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Back up to Telegram',
                              icon: const Icon(Icons.cloud_upload_outlined,
                                  color: AppTheme.telegramBlue),
                              onPressed: () async {
                                final result = await showUploadCaptionSheet(
                                  context,
                                  files: [ss],
                                  suggestedTag: '#screenshot',
                                );
                                if (result == null) return;
                                await ref
                                    .read(cloudSyncProvider.notifier)
                                    .enqueueFiles(
                                      [ss],
                                      caption: result.caption,
                                      vaultPassphrase: result.vaultPassphrase,
                                    );
                              },
                            ),
                            IconButton(
                              tooltip: 'Move to Recycle Bin',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppTheme.danger),
                              onPressed: () => ref
                                  .read(filesProvider.notifier)
                                  .moveToRecycleBin(ss.id),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// 2. Empty Folder Scanner & Safe Cleanup Sheet.
void showEmptyFoldersSheet(BuildContext context, WidgetRef ref) {
  ref.read(smartFeaturesProvider.notifier).scanEmptyFolders();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      return Consumer(
        builder: (ctx, ref, _) {
          final smartState = ref.watch(smartFeaturesProvider);
          final folders = smartState.emptyFolders;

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
                            'Empty Folder Scanner',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Critical system folders (Android, MIUI, Fonts) are automatically protected',
                            style: TextStyle(
                                fontSize: 12, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    if (folders.isNotEmpty)
                      ElevatedButton(
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: ctx,
                            builder: (dCtx) => AlertDialog(
                              title: const Text('Clean Empty Folders?'),
                              content: Text(
                                'Safely remove ${folders.length} empty directory(s)? Critical system folders are excluded.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dCtx).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.of(dCtx).pop(true),
                                  child: const Text('Clean All'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) {
                            final removed = await ref
                                .read(smartFeaturesProvider.notifier)
                                .deleteEmptyFolders(folders);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Cleaned $removed empty folder(s) safely.'),
                                ),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.obsidianPill,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text('Clean All'),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (smartState.isScanningEmptyFolders)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (folders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('No empty folders detected!'),
                    ),
                  )
                else
                  ...folders.map(
                    (f) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.folderTileBg,
                          child: Icon(Icons.folder_off_outlined,
                              color: AppTheme.folderBlue),
                        ),
                        title: Text(
                          f.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          f.path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: AppTheme.danger),
                          onPressed: () async {
                            await ref
                                .read(smartFeaturesProvider.notifier)
                                .deleteEmptyFolders([f]);
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// 3. Social / Chat Folder Quick View Sheet (WhatsApp, Telegram, Download).
void showSocialMediaQuickViewSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      return Consumer(
        builder: (ctx, ref, _) {
          final filter = ref.watch(smartFeaturesProvider).selectedSocialFilter;
          final items = ref.watch(socialChatMediaProvider);
          final dupGroups = ref.watch(filesProvider).duplicateGroups;
          final dupHashes = dupGroups.map((g) => g.sha256Hash).toSet();

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chat & Social Media Quick View',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Spot duplicates or back up media from WhatsApp, Telegram & Downloads',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'WhatsApp', 'Telegram', 'Download']
                        .map((label) {
                      final selected = filter == label;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: CategoryFilterPill(
                          label: label,
                          isSelected: selected,
                          onTap: () => ref
                              .read(smartFeaturesProvider.notifier)
                              .setSocialFilter(label),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                        child: Text('No media found in this chat folder.')),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (_, idx) {
                        final item = items[idx];
                        final isDup = item.sha256Hash != null &&
                            dupHashes.contains(item.sha256Hash);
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
                                  fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${item.folderName} • ${FormatUtils.formatBytes(item.sizeBytes)}${isDup ? " • Duplicate" : ""}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDup
                                    ? AppTheme.warning
                                    : AppTheme.textMuted,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.cloud_upload_outlined,
                                      color: AppTheme.telegramBlue),
                                  onPressed: () async {
                                    final result = await showUploadCaptionSheet(
                                      context,
                                      files: [item],
                                      suggestedTag:
                                          '#${item.folderName.replaceAll(' ', '')}',
                                    );
                                    if (result == null) return;
                                    await ref
                                        .read(cloudSyncProvider.notifier)
                                        .enqueueFiles(
                                          [item],
                                          caption: result.caption,
                                          vaultPassphrase:
                                              result.vaultPassphrase,
                                        );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      color: AppTheme.danger),
                                  onPressed: () => ref
                                      .read(filesProvider.notifier)
                                      .moveToRecycleBin(item.id),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}
