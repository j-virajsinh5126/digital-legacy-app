import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'document.dart';

class DocumentRepository {
  DocumentRepository._();
  static final DocumentRepository instance = DocumentRepository._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final List<VaultDocument> _documents = [];
  bool _isLoaded = false;

  // Firestore document max is 1 MiB. Keep encoded payload + metadata well below it.
  static const int maxRawFileBytes = 600 * 1024;

  List<VaultDocument> get documents => List.unmodifiable(_documents);

  CollectionReference<Map<String, dynamic>> _userDocuments(String uid) =>
      _firestore.collection('users').doc(uid).collection('documents');

  String get _currentUid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Please sign in to access your Vault.');
    if (!user.emailVerified)
      throw StateError('Please verify your email first.');
    return user.uid;
  }

  Future<void> loadDocuments({bool forceRefresh = false}) async {
    if (_isLoaded && !forceRefresh) return;
    final snapshot = await _userDocuments(_currentUid)
        .orderBy('addedAt', descending: true)
        .get();

    final loaded = snapshot.docs.map((doc) {
      final data = doc.data();
      final categoryName = data['category'] as String? ?? 'other';
      return VaultDocument(
        id: doc.id,
        name: data['name'] as String? ?? '',
        category: DocumentCategory.values.firstWhere(
          (item) => item.name == categoryName,
          orElse: () => DocumentCategory.other,
        ),
        description: data['description'] as String? ?? '',
        fileName: data['fileName'] as String? ?? '',
        filePath: data['filePath'] as String? ?? '',
        addedAt: (data['addedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        important: data['important'] as bool? ?? false,
        mimeType: data['mimeType'] as String?,
        fileBase64: data['fileBase64'] as String?,
        fileSizeBytes: (data['fileSizeBytes'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    _documents
      ..clear()
      ..addAll(loaded);
    _isLoaded = true;
  }

  Future<void> addDocument(
    VaultDocument document, {
    required Uint8List fileBytes,
  }) async {
    final uid = _currentUid;
    if (fileBytes.isEmpty) throw Exception('The selected file is empty.');
    if (fileBytes.length > maxRawFileBytes) {
      throw Exception(
        'This file is too large for Firestore. Choose a file smaller than 600 KB.',
      );
    }

    final encoded = base64Encode(fileBytes);
    final reference = _userDocuments(uid).doc(document.id);

    await reference.set({
      'ownerId': uid,
      'name': document.name,
      'category': document.category.name,
      'description': document.description,
      'fileName': document.fileName,
      // New records keep filePath empty: the content lives in Firestore.
      'filePath': '',
      'mimeType': document.mimeType ?? _mimeFromName(document.fileName),
      'fileBase64': encoded,
      'fileSizeBytes': fileBytes.length,
      'addedAt': FieldValue.serverTimestamp(),
      'important': document.important,
    });

    final cloudDocument = VaultDocument(
      id: document.id,
      name: document.name,
      category: document.category,
      description: document.description,
      fileName: document.fileName,
      filePath: '',
      addedAt: document.addedAt,
      important: document.important,
      mimeType: document.mimeType ?? _mimeFromName(document.fileName),
      fileBase64: encoded,
      fileSizeBytes: fileBytes.length,
    );

    _documents.removeWhere((item) => item.id == document.id);
    _documents.add(cloudDocument);
    _documents.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    _isLoaded = true;
  }

  Future<Uint8List> getDocumentBytes(VaultDocument document) async {
    // Use current Firestore data rather than trusting a stale UI object.
    final snapshot = await _userDocuments(_currentUid).doc(document.id).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      throw Exception('This document record no longer exists.');
    }
    final encoded = data['fileBase64'] as String?;
    if (encoded == null || encoded.isEmpty) {
      throw Exception(
        'This is an older record containing only a local file path. '
        'Please add the file again to store its contents in Firestore.',
      );
    }
    try {
      return base64Decode(encoded);
    } on FormatException {
      throw Exception('The stored file data is invalid or incomplete.');
    }
  }

  Future<void> removeDocument(String id) async {
    await _userDocuments(_currentUid).doc(id).delete();
    _documents.removeWhere((document) => document.id == id);
    _isLoaded = true;
  }

  static String _mimeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }
}
