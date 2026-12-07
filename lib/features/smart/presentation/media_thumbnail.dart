import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/theme/app_theme.dart';

/// Displays a real local image thumbnail when the file exists on disk,
/// with a clean, consistent icon fallback for videos, documents, or virtual items.
class MediaThumbnail extends StatelessWidget {
  final VaultFileItem file;
  final double size;
  final double borderRadius;

  const MediaThumbnail({
    super.key,
    required this.file,
    this.size = 52,
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final isImage = file.category == FileCategory.images;
    final diskFile = File(file.path);
    final existsOnDisk = isImage && diskFile.existsSync();

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        color: AppTheme.folderTileBg,
        child: existsOnDisk
            ? Image.file(
                diskFile,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallbackIcon(),
              )
            : _fallbackIcon(),
      ),
    );
  }

  Widget _fallbackIcon() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          file.category.icon,
          color: AppTheme.folderBlue,
          size: size * 0.46,
        ),
        if (file.category == FileCategory.videos)
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: AppTheme.obsidianPill,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 10,
              ),
            ),
          ),
      ],
    );
  }
}
