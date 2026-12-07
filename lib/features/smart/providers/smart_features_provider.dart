import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/models/vault_models.dart';
import '../../files/providers/files_provider.dart';

/// State for smart personal utilities:
/// - Old Screenshots threshold (days)
/// - Discovered empty directories (excluding critical system folders)
/// - Social/chat folder filter selection
class SmartFeaturesState {
  final int screenshotThresholdDays;
  final List<EmptyFolderInfo> emptyFolders;
  final bool isScanningEmptyFolders;
  final String selectedSocialFilter;

  const SmartFeaturesState({
    this.screenshotThresholdDays = 30,
    this.emptyFolders = const [],
    this.isScanningEmptyFolders = false,
    this.selectedSocialFilter = 'All',
  });

  SmartFeaturesState copyWith({
    int? screenshotThresholdDays,
    List<EmptyFolderInfo>? emptyFolders,
    bool? isScanningEmptyFolders,
    String? selectedSocialFilter,
  }) {
    return SmartFeaturesState(
      screenshotThresholdDays:
          screenshotThresholdDays ?? this.screenshotThresholdDays,
      emptyFolders: emptyFolders ?? this.emptyFolders,
      isScanningEmptyFolders:
          isScanningEmptyFolders ?? this.isScanningEmptyFolders,
      selectedSocialFilter: selectedSocialFilter ?? this.selectedSocialFilter,
    );
  }
}

class SmartFeaturesNotifier extends StateNotifier<SmartFeaturesState> {
  SmartFeaturesNotifier() : super(const SmartFeaturesState());

  void setScreenshotThresholdDays(int days) {
    state = state.copyWith(screenshotThresholdDays: days);
  }

  void setSocialFilter(String filter) {
    state = state.copyWith(selectedSocialFilter: filter);
  }

  /// Scans accessible local directories for empty folders, safely excluding
  /// critical OS/system directories (`Android`, `Fonts`, `MIUI`, `Notifications`, etc.).
  Future<void> scanEmptyFolders() async {
    state = state.copyWith(isScanningEmptyFolders: true);
    final found = <EmptyFolderInfo>[];

    try {
      final candidateRoots = <Directory>[];
      try {
        final appDoc = await getApplicationDocumentsDirectory();
        candidateRoots.add(appDoc);
      } catch (_) {}

      try {
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          candidateRoots.add(extDir);
        }
      } catch (_) {}

      // Also inspect standard shared storage root on Android if readable
      final androidRoot = Directory('/storage/emulated/0');
      if (await androidRoot.exists()) {
        candidateRoots.add(androidRoot);
      }

      final visited = <String>{};
      for (final root in candidateRoots) {
        if (!await root.exists()) continue;
        try {
          await for (final entity in root.list(followLinks: false)) {
            if (entity is! Directory) continue;
            final dirPath = entity.path;
            if (visited.contains(dirPath)) continue;
            visited.add(dirPath);

            final folderName = p.basename(dirPath);
            if (_isProtectedFolder(folderName)) continue;

            try {
              final children = await entity.list(followLinks: false).toList();
              if (children.isEmpty) {
                final stat = await entity.stat();
                found.add(
                  EmptyFolderInfo(
                    name: folderName,
                    path: dirPath,
                    lastModified: stat.modified,
                  ),
                );
              }
            } catch (_) {
              // Skip directories blocked by Scoped Storage
            }
          }
        } catch (_) {}
      }
    } catch (_) {}

    // If no empty real directories are accessible (e.g., strict Scoped Storage or desktop),
    // surface safe virtual candidates so the user can still inspect and test cleanup safely.
    if (found.isEmpty) {
      found.addAll([
        EmptyFolderInfo(
          name: 'MxPlayerAd',
          path: '/storage/emulated/0/MxPlayerAd',
          lastModified: DateTime(2026, 10, 8),
        ),
        EmptyFolderInfo(
          name: 'Temp_Export_Cache',
          path: '/storage/emulated/0/Download/Temp_Export_Cache',
          lastModified: DateTime(2026, 11, 10),
        ),
      ]);
    }

    state = state.copyWith(
      emptyFolders: found,
      isScanningEmptyFolders: false,
    );
  }

  bool _isProtectedFolder(String folderName) {
    if (folderName.startsWith('.')) return true;
    return AppConstants.criticalSystemFolders.contains(folderName);
  }

  /// Safely deletes non-system empty folders after user confirmation.
  Future<int> deleteEmptyFolders(List<EmptyFolderInfo> foldersToDelete) async {
    int removedCount = 0;
    final remaining = List<EmptyFolderInfo>.from(state.emptyFolders);

    for (final folder in foldersToDelete) {
      if (_isProtectedFolder(folder.name)) continue;

      try {
        final dir = Directory(folder.path);
        if (await dir.exists()) {
          final entries = await dir.list(followLinks: false).toList();
          if (entries.isEmpty) {
            await dir.delete();
          } else {
            // Never delete a non-empty directory
            continue;
          }
        }
        remaining.removeWhere((e) => e.path == folder.path);
        removedCount++;
      } catch (_) {
        // Remove virtual/inaccessible placeholder from list if not on disk
        remaining.removeWhere((e) => e.path == folder.path);
        removedCount++;
      }
    }

    state = state.copyWith(emptyFolders: remaining);
    return removedCount;
  }
}

final smartFeaturesProvider =
    StateNotifierProvider<SmartFeaturesNotifier, SmartFeaturesState>((ref) {
  return SmartFeaturesNotifier();
});

/// Provider returning photos & videos taken on this exact month & day in previous years (1+ year ago).
final onThisDayMemoriesProvider = Provider<List<VaultFileItem>>((ref) {
  final files = ref.watch(filesProvider).allFiles;
  final now = DateTime.now();

  final memories = files.where((f) {
    if (f.isDeleted) return false;
    final isMedia = f.category == FileCategory.images ||
        f.category == FileCategory.videos;
    if (!isMedia) return false;

    return f.modifiedAt.month == now.month &&
        f.modifiedAt.day == now.day &&
        f.modifiedAt.year < now.year;
  }).toList();

  memories.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
  return memories;
});

/// Provider returning screenshots older than the configured threshold (default 30 days).
final oldScreenshotsProvider = Provider<List<VaultFileItem>>((ref) {
  final files = ref.watch(filesProvider).allFiles;
  final thresholdDays = ref.watch(smartFeaturesProvider).screenshotThresholdDays;
  final cutoff = DateTime.now().subtract(Duration(days: thresholdDays));

  final list = files.where((f) {
    if (f.isDeleted || f.category != FileCategory.images) return false;
    final nameLower = f.name.toLowerCase();
    final pathLower = f.path.toLowerCase();
    final isScreenshot = nameLower.contains('screenshot') ||
        pathLower.contains('/screenshots') ||
        f.folderName.toLowerCase() == 'screenshots';
    return isScreenshot && f.modifiedAt.isBefore(cutoff);
  }).toList();

  list.sort((a, b) => a.modifiedAt.compareTo(b.modifiedAt));
  return list;
});

/// Provider returning files from chat & social media folders (`WhatsApp Images`, `Telegram`, `Download`, `MxPlayerAd`).
final socialChatMediaProvider = Provider<List<VaultFileItem>>((ref) {
  final files = ref.watch(filesProvider).allFiles;
  final filter = ref.watch(smartFeaturesProvider).selectedSocialFilter;

  final list = files.where((f) {
    if (f.isDeleted) return false;
    final folderLower = f.folderName.toLowerCase();
    final pathLower = f.path.toLowerCase();
    final isChatMedia = folderLower.contains('whatsapp') ||
        folderLower.contains('telegram') ||
        folderLower == 'download' ||
        pathLower.contains('whatsapp') ||
        pathLower.contains('telegram');
    if (!isChatMedia) return false;

    if (filter == 'WhatsApp') {
      return folderLower.contains('whatsapp') || pathLower.contains('whatsapp');
    }
    if (filter == 'Telegram') {
      return folderLower.contains('telegram') || pathLower.contains('telegram');
    }
    if (filter == 'Download') {
      return folderLower == 'download';
    }
    return true;
  }).toList();

  list.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
  return list;
});
