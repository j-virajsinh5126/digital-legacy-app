
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

class SharedVaultScreen extends StatefulWidget {
  final String ownerId;

  const SharedVaultScreen({
    super.key,
    required this.ownerId,
  });

  @override
  State<SharedVaultScreen> createState() => _SharedVaultScreenState();
}

class _SharedVaultScreenState extends State<SharedVaultScreen> {
  late Future<List<Map<String, dynamic>>> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = _loadAuthorizedDocuments();
  }

  Future<List<Map<String, dynamic>>> _loadAuthorizedDocuments() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Please sign in again.');
    }

    if (!user.emailVerified) {
      throw Exception('Please verify your email first.');
    }

    // Refresh the user's authentication token.
    await user.reload();
    final refreshedUser = FirebaseAuth.instance.currentUser;

    if (refreshedUser == null || !refreshedUser.emailVerified) {
      throw Exception('Please verify your email first.');
    }

    // Check nominee access grant.
    final grant = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.ownerId)
        .collection('vaultAccess')
        .doc(refreshedUser.uid)
        .get();

    final grantData = grant.data();

    if (!grant.exists ||
        grantData?['active'] != true ||
        grantData?['nomineeUid'] != refreshedUser.uid ||
        grantData?['ownerId'] != widget.ownerId) {
      throw Exception(
        'This account does not have an active access grant for this vault.',
      );
    }

    // Load ALL documents belonging to the primary member.
    // No category filter is applied.
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.ownerId)
        .collection('documents')
        .get();

    final documents = snapshot.docs.map((doc) {
      return <String, dynamic>{
        ...doc.data(),
        'id': doc.id,
      };
    }).toList();

    // Sort newest documents first.
    documents.sort((a, b) {
      final aTime = a['addedAt'];
      final bTime = b['addedAt'];

      final aDate = aTime is Timestamp
          ? aTime.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);

      final bDate = bTime is Timestamp
          ? bTime.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return documents;
  }

  Future<void> _preview(Map<String, dynamic> document) async {
    final encoded = document['fileBase64'] as String?;

    if (encoded == null || encoded.isEmpty) {
      _message('This document does not contain an uploaded file.');
      return;
    }

    Uint8List bytes;

    try {
      bytes = base64Decode(encoded);
    } catch (_) {
      _message('The stored file could not be decoded.');
      return;
    }

    final mime = document['mimeType'] as String? ?? '';

    // Image preview.
    if (mime.startsWith('image/')) {
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (context) {
          return Dialog(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: InteractiveViewer(
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Text('Unable to display this image.'),
                    );
                  },
                ),
              ),
            ),
          );
        },
      );

      return;
    }

    // PDF preview.
    if (mime == 'application/pdf') {
      final controller = PdfControllerPinch(
        document: PdfDocument.openData(bytes),
      );

      if (!mounted) {
        controller.dispose();
        return;
      }

      try {
        await showDialog<void>(
          context: context,
          builder: (context) {
            return Dialog(
              child: SizedBox(
                width: 560,
                height: 720,
                child: Column(
                  children: [
                    AppBar(
                      title: Text(
                        document['name'] as String? ?? 'Document',
                      ),
                      automaticallyImplyLeading: false,
                      actions: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Expanded(
                      child: PdfViewPinch(
                        controller: controller,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      } finally {
        controller.dispose();
      }

      return;
    }

    _message('Preview is available for PDF, JPG, and PNG documents.');
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Authorized Family Vault'),
        actions: [
          IconButton(
            tooltip: 'Refresh vault',
            onPressed: () {
              setState(() {
                _loadFuture = _loadAuthorizedDocuments();
              });
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadFuture,
        builder: (context, snapshot) {
          // Loading.
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // Error.
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      snapshot.error.toString(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _loadFuture = _loadAuthorizedDocuments();
                        });
                      },
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final docs = snapshot.data ?? [];

          // Empty vault.
          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'No documents are available in this vault.',
              ),
            );
          }

          // Authorized documents.
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEBF4FF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.verified_user_rounded,
                      color: Color(0xFF0052CC),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Access verified. You can view documents shared with your account.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '${docs.length} document(s)',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              ...docs.map((doc) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFEBF4FF),
                      child: Icon(
                        Icons.description_outlined,
                        color: Color(0xFF0052CC),
                      ),
                    ),
                    title: Text(
                      doc['name'] as String? ?? 'Untitled document',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${doc['category'] ?? 'other'} • ${doc['fileName'] ?? ''}',
                    ),
                    trailing: IconButton(
                      tooltip: 'View document',
                      onPressed: () => _preview(doc),
                      icon: const Icon(
                        Icons.visibility_outlined,
                        color: Color(0xFF0052CC),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
