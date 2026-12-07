import 'package:flutter/material.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/theme/app_theme.dart';

/// Prompts the user for an optional short caption, note, or tag before queuing
/// manual file uploads to Telegram Saved Messages.
///
/// Returns:
/// - `null` if the user cancelled the upload
/// - `""` (empty string) or the entered caption string if the user confirmed upload
Future<String?> showUploadCaptionSheet(
  BuildContext context, {
  required List<VaultFileItem> files,
  String? suggestedTag,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _UploadCaptionSheet(
      files: files,
      suggestedTag: suggestedTag,
    ),
  );
}

class _UploadCaptionSheet extends StatefulWidget {
  final List<VaultFileItem> files;
  final String? suggestedTag;

  const _UploadCaptionSheet({
    required this.files,
    this.suggestedTag,
  });

  @override
  State<_UploadCaptionSheet> createState() => _UploadCaptionSheetState();
}

class _UploadCaptionSheetState extends State<_UploadCaptionSheet> {
  late final TextEditingController _captionCtrl;

  static const List<String> _quickTags = [
    '#important',
    '#receipt',
    '#family',
    '#work',
    '#memories',
  ];

  @override
  void initState() {
    super.initState();
    _captionCtrl = TextEditingController(
      text: widget.suggestedTag != null ? '${widget.suggestedTag} ' : '',
    );
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  void _appendTag(String tag) {
    final current = _captionCtrl.text.trim();
    if (current.contains(tag)) return;
    _captionCtrl.text = current.isEmpty ? '$tag ' : '$current $tag ';
    _captionCtrl.selection = TextSelection.fromPosition(
      TextPosition(offset: _captionCtrl.text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final count = widget.files.length;
    final titleText = count == 1
        ? widget.files.first.name
        : '$count files selected for Telegram';

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 16, 22, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.15),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Add a Note or Tag (Optional)',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titleText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _captionCtrl,
            maxLines: 2,
            maxLength: 200,
            decoration: InputDecoration(
              hintText: 'e.g. Tax receipt 2026, Cox\'s Bazar trip...',
              filled: true,
              fillColor: AppTheme.surfaceCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: AppTheme.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: AppTheme.borderSubtle),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickTags
                .map(
                  (tag) => ActionChip(
                    label: Text(
                      tag,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: AppTheme.surfaceCard,
                    onPressed: () => _appendTag(tag),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    side: const BorderSide(color: AppTheme.borderSubtle),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pop(_captionCtrl.text.trim()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.obsidianPill,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                  label: const Text(
                    'Upload to Telegram',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
