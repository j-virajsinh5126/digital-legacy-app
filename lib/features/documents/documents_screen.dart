
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/document_storage_service.dart';
import 'document.dart';
import 'document_repository.dart';
import 'document_viewer_screen.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final DocumentRepository _repository = DocumentRepository.instance;
  final DocumentStorageService _storageService =
      DocumentStorageService.instance;

  String _searchQuery = '';
  DocumentCategory? _selectedCategory;
  bool _isLoading = true;
  String? _loadError;
  String? _lastAppliedCategoryQuery;

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  String _friendlyError(Object error) {
    final message = error.toString();

    if (message.contains('permission-denied')) {
      return 'Firestore denied access. Check your database security rules.';
    }

    if (message.toLowerCase().contains('network')) {
      return 'Check your internet connection and try again.';
    }

    if (message.contains('sign in')) {
      return 'Please sign in to access your Vault.';
    }

    return message.replaceFirst('Exception: ', '');
  }

  Future<void> _loadDocuments() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      await _repository.loadDocuments(forceRefresh: true);

      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = _friendlyError(error);
      });
    }
  }

  List<VaultDocument> get _filteredDocuments {
    final query = _searchQuery.trim().toLowerCase();

    return _repository.documents.where((document) {
      final matchesSearch =
          document.name.toLowerCase().contains(query) ||
          document.fileName.toLowerCase().contains(query) ||
          document.description.toLowerCase().contains(query);

      final matchesCategory =
          _selectedCategory == null ||
          document.category == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final categoryName =
        GoRouterState.of(context).uri.queryParameters['category'];

    if (categoryName == _lastAppliedCategoryQuery) return;

    _lastAppliedCategoryQuery = categoryName;

    DocumentCategory? matchedCategory;

    if (categoryName != null && categoryName.isNotEmpty) {
      for (final category in DocumentCategory.values) {
        if (category.name == categoryName) {
          matchedCategory = category;
          break;
        }
      }
    }

    _selectedCategory = matchedCategory;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final documents = _filteredDocuments;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          _selectedCategory?.label ?? 'Vault Items',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh Vault',
            onPressed: _isLoading ? null : _loadDocuments,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed:
            _isLoading || _loadError != null ? null : _showAddDocumentSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Document'),
      ),
      body: Column(
        children: [
          _buildHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
              decoration: InputDecoration(
                hintText: 'Search documents and categories...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: colors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: colors.outlineVariant,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: colors.outlineVariant,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(
                    color: colors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                _categoryChip(
                  'All',
                  _selectedCategory == null,
                  () => setState(() => _selectedCategory = null),
                ),
                ...DocumentCategory.values.map(
                  (category) => _categoryChip(
                    category.label,
                    _selectedCategory == category,
                    () => setState(
                      () => _selectedCategory = category,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildContent(documents)),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E3A8A),
            Color(0xFF007AFF),
            Color(0xFF00C6FF),
          ],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
      ),
      child: const Row(
        children: [
          CircleAvatar(
            radius: 27,
            backgroundColor: Color(0x33FFFFFF),
            child: Icon(
              Icons.lock_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Family Vault',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Keep important family records organized and secure.',
                  style: TextStyle(
                    color: Color(0xE6FFFFFF),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _buildContent(List<VaultDocument> documents) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'Could not load your Vault',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadDocuments,
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    if (documents.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _searchQuery.isNotEmpty || _selectedCategory != null
                ? 'No matching documents'
                : 'Your Vault is empty. Add important documents.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDocuments,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: documents.length,
        itemBuilder: (_, index) => _documentCard(documents[index]),
      ),
    );
  }

  IconData _categoryIcon(DocumentCategory category) {
    switch (category) {
      case DocumentCategory.identity:
        return Icons.badge_rounded;
      case DocumentCategory.property:
        return Icons.home_work_rounded;
      case DocumentCategory.bank:
        return Icons.account_balance_rounded;
      case DocumentCategory.insurance:
        return Icons.shield_rounded;
      case DocumentCategory.investment:
        return Icons.trending_up_rounded;
      case DocumentCategory.loan:
        return Icons.payments_rounded;
      case DocumentCategory.vehicle:
        return Icons.directions_car_rounded;
      case DocumentCategory.legal:
        return Icons.gavel_rounded;
      case DocumentCategory.other:
        return Icons.description_rounded;
    }
  }

  Color _categoryColor(DocumentCategory category) {
    switch (category) {
      case DocumentCategory.identity:
        return const Color(0xFF007AFF);
      case DocumentCategory.property:
        return const Color(0xFF0052CC);
      case DocumentCategory.bank:
        return const Color(0xFF2563EB);
      case DocumentCategory.insurance:
        return const Color(0xFF1E3A8A);
      case DocumentCategory.investment:
        return const Color(0xFF00A8E8);
      case DocumentCategory.loan:
        return const Color(0xFF3B82F6);
      case DocumentCategory.vehicle:
        return const Color(0xFF1D4ED8);
      case DocumentCategory.legal:
        return const Color(0xFF60A5FA);
      case DocumentCategory.other:
        return const Color(0xFF64748B);
    }
  }

  Widget _documentCard(VaultDocument document) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = _categoryColor(document.category);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            _categoryIcon(document.category),
            color: color,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                document.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (document.important)
              const Icon(
                Icons.star_rounded,
                color: Colors.orange,
                size: 19,
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${document.fileName}\n'
            '${document.category.label} • '
            '${document.hasCloudContent ? 'Stored in Firestore' : 'Legacy local-path record'}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'open') _openDocument(document);
            if (value == 'delete') _confirmDelete(document);
            if (value == 'details') _showDetails(document);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'open',
              child: Text('Open document'),
            ),
            PopupMenuItem(
              value: 'details',
              child: Text('Details'),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text('Delete'),
            ),
          ],
        ),
        onTap: () => _openDocument(document),
      ),
    );
  }

  Future<void> _openDocument(VaultDocument document) async {
    if (!document.hasCloudContent) {
      if (!mounted) return;

      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('File not stored in Firestore'),
          content: const Text(
            'This older record stores only a local file path. '
            'Add the original file again to save its contents in '
            'Firestore and open it on this device or another device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );

      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentViewerScreen(document: document),
      ),
    );
  }

  void _showDetails(VaultDocument document) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: colors.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                document.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              _detail('File', document.fileName),
              _detail('Category', document.category.label),
              _detail(
                'Description',
                document.description.isEmpty
                    ? 'No description'
                    : document.description,
              ),
              _detail(
                'Added',
                '${document.addedAt.day}/${document.addedAt.month}/${document.addedAt.year}',
              ),
              _detail('Important', document.important ? 'Yes' : 'No'),
              _detail(
                'Storage',
                document.hasCloudContent
                    ? 'Firestore file contents'
                    : 'Legacy local path only',
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(VaultDocument document) async {
    final colors = Theme.of(context).colorScheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text(
          'Delete "${document.name}" and its file contents from Firestore?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _repository.removeDocument(document.id);

      if (!mounted) return;

      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document deleted from Firestore.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not delete document: ${_friendlyError(error)}',
          ),
        ),
      );
    }
  }

  Future<void> _showAddDocumentSheet() async {
    final colors = Theme.of(context).colorScheme;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: colors.surface,
      builder: (_) => _AddDocumentSheet(
        repository: _repository,
        storageService: _storageService,
        friendlyError: _friendlyError,
      ),
    );

    if (saved == true && mounted) {
      await _loadDocuments();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Document and file contents saved in Firestore.',
          ),
        ),
      );
    }
  }
}

class _AddDocumentSheet extends StatefulWidget {
  const _AddDocumentSheet({
    required this.repository,
    required this.storageService,
    required this.friendlyError,
  });

  final DocumentRepository repository;
  final DocumentStorageService storageService;
  final String Function(Object) friendlyError;

  @override
  State<_AddDocumentSheet> createState() => _AddDocumentSheetState();
}

class _AddDocumentSheetState extends State<_AddDocumentSheet> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  DocumentCategory _category = DocumentCategory.other;
  bool _important = false;
  bool _isPicking = false;
  bool _isSaving = false;

  PickedVaultFile? _pickedFile;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    if (_isPicking || _isSaving) return;

    setState(() => _isPicking = true);

    try {
      final file = await widget.storageService.pickDocument();

      if (!mounted || file == null) return;

      setState(() => _pickedFile = file);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.friendlyError(error)),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> _saveDocument() async {
    if (_isSaving || _isPicking) return;

    if (_pickedFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a file first.'),
        ),
      );
      return;
    }

    final name = _nameController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a document name.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final file = _pickedFile!;

    final document = VaultDocument(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      category: _category,
      description: _descriptionController.text.trim(),
      fileName: file.fileName,
      filePath: '',
      addedAt: DateTime.now(),
      important: _important,
      mimeType: file.mimeType,
      fileSizeBytes: file.sizeBytes,
    );

    try {
      await widget.repository.addDocument(
        document,
        fileBytes: file.bytes,
      );

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save document: ${widget.friendlyError(error)}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add Document',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'File contents and details will be stored in Firestore. '
                'Files must be smaller than 600 KB.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      _pickedFile == null
                          ? Icons.upload_file_rounded
                          : Icons.check_circle_rounded,
                      size: 40,
                      color: _pickedFile == null
                          ? colors.primary
                          : Colors.green,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _pickedFile?.fileName ?? 'No file selected',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_pickedFile != null)
                      Text(
                        '${(_pickedFile!.sizeBytes / 1024).toStringAsFixed(1)} KB',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed:
                          _isPicking || _isSaving ? null : _pickFile,
                      icon: _isPicking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.folder_open_rounded),
                      label: Text(
                        _pickedFile == null ? 'Choose File' : 'Change File',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Supported: PDF, JPG, JPEG, PNG',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _nameController,
                enabled: !_isSaving,
                decoration: const InputDecoration(
                  labelText: 'Document Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<DocumentCategory>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: DocumentCategory.values
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(item.label),
                      ),
                    )
                    .toList(),
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _category = value);
                        }
                      },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descriptionController,
                enabled: !_isSaving,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _important,
                onChanged: _isSaving
                    ? null
                    : (value) {
                        setState(() => _important = value ?? false);
                      },
                title: const Text('Mark as important'),
                subtitle: const Text('Highlight this document'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed:
                      _isSaving || _isPicking ? null : _saveDocument,
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Save Document'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
