import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Client-side AES-256-CBC encryption helper for TeleVault Private Encrypted Vault.
///
/// Encrypts sensitive files (e.g. NIDs, passports, banking docs) locally on-device
/// into a `.tvault` binary before uploading to Telegram, ensuring Telegram servers
/// and anyone without the user's Vault Passphrase cannot read the file.
class VaultCryptoService {
  VaultCryptoService._();

  static const String encryptedExtension = '.tvault';

  static enc.Key _deriveKey(String passphrase) {
    final digest = sha256.convert(utf8.encode('tvault_e2ee_${passphrase.trim()}'));
    return enc.Key(Uint8List.fromList(digest.bytes));
  }

  /// Encrypts raw bytes with a random 16-byte IV prepended to the AES-256 ciphertext.
  static Uint8List encryptBytes(Uint8List plainBytes, String passphrase) {
    final key = _deriveKey(passphrase);
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encryptBytes(plainBytes, iv: iv);
    final result = BytesBuilder();
    result.add(iv.bytes);
    result.add(encrypted.bytes);
    return result.toBytes();
  }

  /// Decrypts `.tvault` bytes using the user's Vault Passphrase.
  static Uint8List decryptBytes(Uint8List cipherWithIv, String passphrase) {
    if (cipherWithIv.length <= 16) {
      throw Exception('Invalid .tvault encrypted file.');
    }
    final iv = enc.IV(cipherWithIv.sublist(0, 16));
    final cipherBytes = cipherWithIv.sublist(16);
    final key = _deriveKey(passphrase);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final decrypted = encrypter.decryptBytes(enc.Encrypted(cipherBytes), iv: iv);
    return Uint8List.fromList(decrypted);
  }

  /// Encrypts a local file (or virtual payload if file is not on disk) and writes
  /// the resulting `.tvault` file into the app's temporary/documents directory.
  static Future<File> encryptFileToVault({
    required String sourcePath,
    required String fileName,
    required String passphrase,
  }) async {
    Uint8List plainBytes;
    final src = File(sourcePath);
    if (await src.exists()) {
      plainBytes = await src.readAsBytes();
    } else {
      plainBytes = Uint8List.fromList(
        utf8.encode('TeleVault Protected Document: $fileName'),
      );
    }

    final encryptedBytes = encryptBytes(plainBytes, passphrase);
    final dir = await getApplicationDocumentsDirectory();
    final safeName = p.basename(fileName);
    final outPath = p.join(dir.path, '$safeName$encryptedExtension');
    final outFile = File(outPath);
    await outFile.writeAsBytes(encryptedBytes, flush: true);
    return outFile;
  }
}
