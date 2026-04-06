import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'dart:io' show File;

class StorageService {
  final Uuid _uuid = const Uuid();

  // Check if Firebase was successfully initialized
  bool get isInitialized => Firebase.apps.isNotEmpty;

  FirebaseStorage? get _storage => isInitialized ? FirebaseStorage.instance : null;

  Future<String?> uploadImage(String userId, String filePath) async {
    if (!isInitialized) return null;

    try {
      Uint8List fileBytes;
      String fileName;
      String? contentType;

      if (kIsWeb || filePath.startsWith('http') || filePath.startsWith('blob:')) {
        debugPrint('STORAGE_TRACE: Fetching bytes from Web/Blob URL: $filePath');
        final response = await http.get(Uri.parse(filePath));
        if (response.statusCode != 200) {
          debugPrint('STORAGE_TRACE ERROR: Failed to fetch blob data. Status: ${response.statusCode}');
          return null;
        }
        fileBytes = response.bodyBytes;
        contentType = response.headers['content-type'];
        final ext = _getExtensionFromContentType(contentType) ?? '.png';
        fileName = '${_uuid.v4()}$ext';
      } else {
        debugPrint('STORAGE_TRACE: Reading bytes from local file: $filePath');
        final file = File(filePath);
        if (!file.existsSync()) return null;
        fileBytes = await file.readAsBytes();
        final ext = p.extension(filePath).isNotEmpty ? p.extension(filePath) : '.png';
        fileName = '${_uuid.v4()}$ext';
        contentType = _getContentTypeFromExtension(ext);
      }

      final ref = _storage!.ref().child('users').child(userId).child('images').child(fileName);

      // Upload bytes instead of file for cross-platform support
      debugPrint('STORAGE_TRACE: Starting Firebase upload (Size: ${fileBytes.length} bytes)');
      final uploadTask = ref.putData(
        fileBytes, 
        SettableMetadata(contentType: contentType ?? 'image/png')
      );
      
      final snapshot = await uploadTask;
      final url = await snapshot.ref.getDownloadURL();
      debugPrint('STORAGE_TRACE: Upload SUCCESS. Permanent URL: $url');
      return url;
    } catch (e) {
      debugPrint('STORAGE_TRACE ERROR: Firebase Storage upload error: $e');
      return null;
    }
  }

  String? _getExtensionFromContentType(String? contentType) {
    if (contentType == null) return null;
    if (contentType.contains('image/jpeg')) return '.jpg';
    if (contentType.contains('image/png')) return '.png';
    if (contentType.contains('image/gif')) return '.gif';
    if (contentType.contains('image/webp')) return '.webp';
    return null;
  }

  String? _getContentTypeFromExtension(String ext) {
    switch (ext.toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      default:
        return 'image/png';
    }
  }

  Future<void> deleteImage(String downloadUrl) async {
    if (!isInitialized) return;
    try {
      final ref = _storage!.refFromURL(downloadUrl);
      await ref.delete();
    } catch (e) {
      debugPrint('Firebase Storage delete error: $e');
    }
  }
}
