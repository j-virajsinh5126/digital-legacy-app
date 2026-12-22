import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../repositories/death_verification_repository.dart';

class DeathVerificationScreen extends StatefulWidget {
  const DeathVerificationScreen({super.key});

  @override
  State<DeathVerificationScreen> createState() =>
      _DeathVerificationScreenState();
}

class _DeathVerificationScreenState extends State<DeathVerificationScreen> {
  static const int _maxFileSizeBytes = 600 * 1024;

  final DeathVerificationRepository _repository =
      DeathVerificationRepository.instance;
  final TextEditingController _notesController = TextEditingController();

  List<EligibleNominee> _vaults = [];
  List<Map<String, dynamic>> _requests = [];

  EligibleNominee? _selectedVault;
  PlatformFile? _pickedFile;
  Uint8List? _pickedBytes;

  bool _loadingVaults = true;
  bool _loadingRequests = true;
  bool _submitting = false;

  String? _vaultError;
  String? _requestError;

  @override
  void initState() {
    super.initState();
    _loadVaults();
    _loadRequests();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadVaults() async {
    try {
      final vaults = await _repository.findLinkedVaults();

      if (!mounted) return;

      setState(() {
        _vaults = vaults;
        _selectedVault =
            vaults.any(
              (v) =>
                  v.ownerId == _selectedVault?.ownerId &&
                  v.memberId == _selectedVault?.memberId,
            )
            ? _selectedVault
            : (vaults.isNotEmpty ? vaults.first : null);
        _loadingVaults = false;
        _vaultError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loadingVaults = false;
        _vaultError = _friendlyError(error);
      });
    }
  }

  Future<void> _loadRequests() async {
    if (mounted) {
      setState(() {
        _loadingRequests = true;
        _requestError = null;
      });
    }

    try {
      final requests = await _repository.getMyRequests();

      if (!mounted) return;

      setState(() {
        _requests = requests;
        _loadingRequests = false;
        _requestError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loadingRequests = false;
        _requestError = _friendlyError(error);
      });
    }
  }

  Future<void> _refreshAll() async {
    if (mounted) {
      setState(() {
        _loadingVaults = true;
        _vaultError = null;
      });
    }

    await Future.wait([_loadVaults(), _loadRequests()]);
  }

  String _friendlyError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('permission-denied') ||
        message.contains('permission denied')) {
      return 'You do not have permission to access this information. '
          'Check your account and Firestore security rules.';
    }

    if (message.contains('verify your email')) {
      return 'Please verify your email address before continuing.';
    }

    if (message.contains('sign in')) {
      return 'Please sign in before continuing.';
    }

    return error.toString().replaceFirst('Bad state: ', '');
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickCertificate() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (!mounted || file == null) return;

      final Uint8List bytes = await file.readAsBytes();

      if (!mounted) return;

      if (bytes.isEmpty) {
        _message('The selected file is empty.');
        return;
      }

      if (bytes.length > _maxFileSizeBytes) {
        _message('Please choose a certificate that is 600 KB or smaller.');
        return;
      }

      final extension = file.name.split('.').last.toLowerCase();

      if (!const {'pdf', 'jpg', 'jpeg', 'png'}.contains(extension)) {
        _message('Choose a PDF, JPG, JPEG, or PNG file.');
        return;
      }

      setState(() {
        _pickedFile = file;
        _pickedBytes = bytes;
      });
    } catch (error) {
      _message('Could not select the certificate: $error');
    }
  }

  String _mimeType(String name) {
    final lower = name.toLowerCase();

    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';

    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return 'image/jpeg';
    }

    return 'application/octet-stream';
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final nominee = _selectedVault;
    final file = _pickedFile;
    final bytes = _pickedBytes;

    if (nominee == null) {
      _message('No linked nominee vault was found for this account.');
      return;
    }

    if (file == null || bytes == null) {
      _message('Please select the death certificate first.');
      return;
    }

    setState(() => _submitting = true);

    try {
      await _repository.submitRequest(
        nominee: nominee,
        certificateName: file.name,
        mimeType: _mimeType(file.name),
        certificateBytes: bytes,
        notes: _notesController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _submitting = false;
        _pickedFile = null;
        _pickedBytes = null;
        _notesController.clear();
      });

      _message(
        'Request submitted. It is pending review; '
        'vault access remains locked.',
      );

      await _loadRequests();
    } catch (error) {
      if (!mounted) return;

      setState(() => _submitting = false);
      _message('Could not submit request: ${_friendlyError(error)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Death Verification'),
        actions: [
          IconButton(
            tooltip: 'Refresh requests and linked vaults',
            onPressed: _submitting ? null : _refreshAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _buildInformationCard(),
            const SizedBox(height: 24),
            _buildRequestHistory(),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            const Text(
              'Submit a Verification Request',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            _buildVaultSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildInformationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, size: 28),
          SizedBox(height: 10),
          Text(
            'Death Certificate Verification',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 8),
          Text(
            'Submit a certificate for a vault where you are registered '
            'as a nominee. Your request must be reviewed. Submission '
            'does not unlock the vault or its documents.',
            style: TextStyle(height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'My Verification Requests',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'Refresh request history',
              onPressed: _loadingRequests ? null : _loadRequests,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loadingRequests)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_requestError != null)
          _buildInlineError(message: _requestError!, onRetry: _loadRequests)
        else if (_requests.isEmpty)
          _buildNoRequests()
        else ...[
          Text(
            '${_requests.length} request(s) found',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          const SizedBox(height: 10),
          ..._requests.map(_buildRequestCard),
        ],
      ],
    );
  }

  Widget _buildNoRequests() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 38,
            color: Colors.grey.shade500,
          ),
          const SizedBox(height: 10),
          const Text(
            'No verification requests yet',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            'Requests you submit will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> request) {
    final status = (request['status'] as String? ?? 'unknown')
        .trim()
        .toLowerCase();

    final certificateName =
        request['certificateName'] as String? ?? 'Death certificate';

    final ownerId = request['ownerId'] as String? ?? '';
    final requestId = request['id'] as String? ?? '';

    final createdAt = request['createdAt'];
    DateTime? submittedAt;

    if (createdAt is Timestamp) {
      submittedAt = createdAt.toDate();
    } else if (createdAt is DateTime) {
      submittedAt = createdAt;
    }

    final statusColor = switch (status) {
      'pending' => Colors.orange.shade800,
      'approved' => Colors.green.shade700,
      'rejected' => Colors.red.shade700,
      _ => Colors.grey.shade700,
    };

    final statusBackground = switch (status) {
      'pending' => Colors.orange.shade50,
      'approved' => Colors.green.shade50,
      'rejected' => Colors.red.shade50,
      _ => Colors.grey.shade100,
    };

    final statusLabel = switch (status) {
      'pending' => 'Pending review',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      _ => 'Status unavailable',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: Colors.indigo,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      certificateName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    if (submittedAt != null)
                      Text(
                        'Submitted: ${_formatDate(submittedAt)}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      )
                    else
                      Text(
                        'Submission date unavailable',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: statusBackground,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (ownerId.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Linked vault: ${_shortId(ownerId)}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
          if (requestId.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Request ID: ${_shortId(requestId)}',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            _statusDescription(status),
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (status == 'approved' && ownerId.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => context.push('/shared-vault/$ownerId'),
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Open Authorized Vault'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _statusDescription(String status) {
    switch (status) {
      case 'pending':
        return 'Your request is awaiting review. Vault access has not '
            'been granted.';
      case 'approved':
        return 'Your request was approved. Open the authorized vault below to view the documents you can access.';
      case 'rejected':
        return 'The request was rejected. Contact the authorized reviewer '
            'if you need clarification.';
      default:
        return 'The current status could not be identified. Refresh to '
            'check for updates.';
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    final hour = (local.hour % 12 == 0 ? 12 : local.hour % 12)
        .toString()
        .padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$day/$month/$year, $hour:$minute $period';
  }

  String _shortId(String value) {
    if (value.length <= 12) return value;
    return '${value.substring(0, 8)}...';
  }

  Widget _buildVaultSection() {
    if (_loadingVaults) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_vaultError != null) {
      return _buildInlineError(message: _vaultError!, onRetry: _loadVaults);
    }

    if (_vaults.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            const Icon(Icons.person_search_outlined, size: 44),
            const SizedBox(height: 10),
            const Text(
              'No linked nominee vaults found',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sign in using the verified email address registered by '
              'the vault owner for you as a nominee.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadVaults,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh linked vaults'),
            ),
          ],
        ),
      );
    }

    return _buildSubmissionForm();
  }

  Widget _buildSubmissionForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        DropdownButtonFormField<EligibleNominee>(
          initialValue: _selectedVault,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Linked vault',
            border: OutlineInputBorder(),
          ),
          items: _vaults.map((vault) {
            final shortId = vault.ownerId.length > 6
                ? vault.ownerId.substring(0, 6)
                : vault.ownerId;

            return DropdownMenuItem(
              value: vault,
              child: Text('Vault $shortId...'),
            );
          }).toList(),
          onChanged: _submitting
              ? null
              : (value) => setState(() => _selectedVault = value),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: _submitting ? null : _pickCertificate,
          icon: const Icon(Icons.upload_file),
          label: Text(
            _pickedFile == null
                ? 'Choose Death Certificate (PDF/JPG/PNG)'
                : _pickedFile!.name,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Maximum file size: 600 KB. Base64 encoding is not encryption.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _notesController,
          enabled: !_submitting,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Additional information (optional)',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send),
          label: Text(_submitting ? 'Submitting...' : 'Submit Request'),
        ),
      ],
    );
  }

  Widget _buildInlineError({
    required String message,
    required Future<void> Function() onRetry,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ),
        ],
      ),
    );
  }
}
