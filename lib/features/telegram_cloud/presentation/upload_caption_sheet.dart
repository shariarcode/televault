import 'package:flutter/material.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/theme/app_theme.dart';

class UploadCaptionResult {
  final String caption;
  final String? vaultPassphrase;

  const UploadCaptionResult({
    required this.caption,
    this.vaultPassphrase,
  });
}

/// Prompts the user for an optional short caption/note/tag and optional
/// client-side AES-256 Vault Encryption before queuing manual uploads to Telegram.
///
/// Returns `null` if cancelled.
Future<UploadCaptionResult?> showUploadCaptionSheet(
  BuildContext context, {
  required List<VaultFileItem> files,
  String? suggestedTag,
}) {
  return showModalBottomSheet<UploadCaptionResult>(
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
  final TextEditingController _passCtrl = TextEditingController();
  bool _encryptWithVault = false;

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
    _passCtrl.dispose();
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
      child: SingleChildScrollView(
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
              'Add a Note, Tag & Security',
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
            const SizedBox(height: 6),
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
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text(
                      'Encrypt with Vault Password (AES-256)',
                      style:
                          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Locks file as .tvault locally before uploading to Telegram',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: _encryptWithVault,
                    activeColor: AppTheme.obsidianPill,
                    onChanged: (v) => setState(() => _encryptWithVault = v),
                  ),
                  if (_encryptWithVault)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: 'Vault Encryption Passphrase',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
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
                    onPressed: () {
                      if (_encryptWithVault && _passCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Please enter a Vault Passphrase or disable encryption.'),
                          ),
                        );
                        return;
                      }
                      Navigator.of(context).pop(
                        UploadCaptionResult(
                          caption: _captionCtrl.text.trim(),
                          vaultPassphrase: _encryptWithVault
                              ? _passCtrl.text.trim()
                              : null,
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.obsidianPill,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text(
                      _encryptWithVault
                          ? 'Encrypt & Upload'
                          : 'Upload to Telegram',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
