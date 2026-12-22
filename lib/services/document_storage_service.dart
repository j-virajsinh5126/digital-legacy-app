import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class PickedVaultFile {
  final String fileName;
  final String sourcePath;
  final Uint8List bytes;
  final String mimeType;

  const PickedVaultFile({
    required this.fileName,
    required this.sourcePath,
    required this.bytes,
    required this.mimeType,
  });

  int get sizeBytes => bytes.length;
}

class DocumentStorageService {
  DocumentStorageService._();

  static final DocumentStorageService instance = DocumentStorageService._();

  /// Maximum original file size allowed for Firestore document storage.
  static const int maxRawFileBytes = 600 * 1024;

  /// Picks a PDF or image and reads its bytes for Firestore storage.
  Future<PickedVaultFile?> pickDocument() async {
    final PlatformFile? pickedFile = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );

    // The user cancelled the file picker.
    if (pickedFile == null) {
      return null;
    }

    // Read the selected file using the file_picker 13.x API.
    final Uint8List bytes = await pickedFile.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('The selected file is empty.');
    }

    if (bytes.length > maxRawFileBytes) {
      throw Exception(
        'The selected file exceeds 600 KB. '
        'Please choose a smaller PDF or image.',
      );
    }

    return PickedVaultFile(
      fileName: pickedFile.name,
      sourcePath: pickedFile.path ?? '',
      bytes: bytes,
      mimeType: _mimeFromName(pickedFile.name),
    );
  }

  /// Deletes a local file if an older document record references one.
  ///
  /// New Firestore-stored documents do not require a local file.
  Future<void> deleteDocument(String filePath) async {
    if (filePath.trim().isEmpty) {
      return;
    }

    final file = File(filePath);

    if (await file.exists()) {
      await file.delete();
    }
  }

  String _mimeFromName(String name) {
    final lowerName = name.toLowerCase();

    if (lowerName.endsWith('.pdf')) {
      return 'application/pdf';
    }

    if (lowerName.endsWith('.png')) {
      return 'image/png';
    }

    if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) {
      return 'image/jpeg';
    }

    return 'application/octet-stream';
  }
}
