import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import 'document.dart';
import 'document_repository.dart';

class DocumentViewerScreen extends StatefulWidget {
  const DocumentViewerScreen({super.key, required this.document});

  final VaultDocument document;

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  late Future<Uint8List> _bytesFuture;
  PdfControllerPinch? _pdfController;
  bool _pdfReady = false;

  bool get _isPdf => widget.document.fileName.toLowerCase().endsWith('.pdf');

  @override
  void initState() {
    super.initState();
    _bytesFuture = DocumentRepository.instance.getDocumentBytes(
      widget.document,
    );
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  void _preparePdf(Uint8List bytes) {
    if (_pdfReady) return;
    _pdfController = PdfControllerPinch(document: PdfDocument.openData(bytes));
    _pdfReady = true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: Text(
          widget.document.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: FutureBuilder<Uint8List>(
        future: _bytesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.insert_drive_file_outlined, size: 52),
                    const SizedBox(height: 12),
                    const Text(
                      'Unable to open document',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() {
                        _bytesFuture = DocumentRepository.instance
                            .getDocumentBytes(widget.document);
                        _pdfController?.dispose();
                        _pdfController = null;
                        _pdfReady = false;
                      }),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final bytes = snapshot.data!;
          if (_isPdf) {
            _preparePdf(bytes);
            return PdfViewPinch(
              controller: _pdfController!,
              builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
                options: const DefaultBuilderOptions(),
                documentLoaderBuilder: (_) =>
                    const Center(child: CircularProgressIndicator()),
                pageLoaderBuilder: (_) =>
                    const Center(child: CircularProgressIndicator()),
                errorBuilder: (_, error) =>
                    Center(child: Text('Could not display PDF: $error')),
              ),
            );
          }

          return InteractiveViewer(
            minScale: 0.7,
            maxScale: 5,
            child: Center(
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('This image could not be displayed.'),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
