import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/local_database.dart';
import '../../../core/models/vault_models.dart';
import '../../../core/network/telegram_bridge_client.dart';
import '../../../core/security/vault_crypto_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth_otp/providers/auth_provider.dart';
import '../../files/providers/files_provider.dart';

/// Cloud Restore Sheet:
/// Lists files backed up in the user's Telegram Saved Messages (or custom channel)
/// and lets the user download/restore any file back to their phone's Downloads folder,
/// automatically decrypting `.tvault` files if a Vault Passphrase is provided.
Future<void> showCloudRestoreSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const _CloudRestoreSheet(),
  );
}

class _CloudRestoreSheet extends ConsumerStatefulWidget {
  const _CloudRestoreSheet();

  @override
  ConsumerState<_CloudRestoreSheet> createState() => _CloudRestoreSheetState();
}

class _CloudRestoreSheetState extends ConsumerState<_CloudRestoreSheet> {
  List<Map<String, dynamic>> _cloudFiles = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchFiles();
  }

  Future<void> _fetchFiles() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await ref.read(telegramBridgeProvider).listCloudBackups();
      if (mounted) {
        setState(() {
          _cloudFiles = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _restoreFile(Map<String, dynamic> item) async {
    final messageId = (item['messageId'] as num).toInt();
    var fileName = (item['fileName'] as String?) ?? 'restored_$messageId.bin';

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloading "$fileName" from Telegram...')),
      );

      final rawBytes =
          await ref.read(telegramBridgeProvider).downloadCloudBackup(messageId);
      Uint8List finalBytes = Uint8List.fromList(rawBytes);

      if (fileName.endsWith(VaultCryptoService.encryptedExtension)) {
        final pass = await _promptPassphrase();
        if (pass == null || pass.isEmpty) return;
        finalBytes = VaultCryptoService.decryptBytes(finalBytes, pass);
        fileName = fileName.substring(
            0, fileName.length - VaultCryptoService.encryptedExtension.length);
      }

      final dir = await getApplicationDocumentsDirectory();
      final outPath = p.join(dir.path, fileName);
      await File(outPath).writeAsBytes(finalBytes, flush: true);

      final hash = await TelegramBridgeClient.computeFileSha256(
        filePath: outPath,
        fileName: fileName,
        sizeBytes: finalBytes.length,
      );

      final restoredItem = VaultFileItem(
        id: const Uuid().v4(),
        name: fileName,
        path: outPath,
        folderName: 'Download',
        sizeBytes: finalBytes.length,
        modifiedAt: DateTime.now(),
        category: FileCategory.docs,
        sha256Hash: hash,
        isBackedUp: true,
      );
      await LocalDatabase.instance.upsertFile(restoredItem);
      await ref.read(filesProvider.notifier).refreshFiles();

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restored "$fileName" to Downloads!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }

  Future<String?> _promptPassphrase() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decrypt .tvault File'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Enter Vault Passphrase',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Decrypt & Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                      'Cloud Restore (From Telegram)',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Download & restore files from your Telegram Cloud to Downloads',
                      style:
                          TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _fetchFiles,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                _error!,
                style: const TextStyle(color: AppTheme.danger),
              ),
            )
          else if (_cloudFiles.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No backed-up files found in this Telegram chat.'),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _cloudFiles.length,
                itemBuilder: (_, idx) {
                  final f = _cloudFiles[idx];
                  final name = (f['fileName'] as String?) ?? 'File';
                  final size = (f['sizeBytes'] as num?)?.toInt() ?? 0;
                  final isVault =
                      name.endsWith(VaultCryptoService.encryptedExtension);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.folderTileBg,
                        child: Icon(
                          isVault
                              ? Icons.enhanced_encryption_rounded
                              : Icons.cloud_done_rounded,
                          color: AppTheme.telegramBlue,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${FormatUtils.formatBytes(size)}${isVault ? " • AES-256 Encrypted" : ""}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: IconButton(
                        tooltip: 'Restore to Downloads',
                        icon: const Icon(Icons.download_rounded,
                            color: AppTheme.obsidianPill),
                        onPressed: () => _restoreFile(f),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
