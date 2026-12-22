
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _checkingAccess = true;
  bool _isAdmin = false;
  String? _accessError;

  final Set<String> _busyRequests = {};
  final Map<String, Future<String>> _nomineeNameFutures = {};

  Future<String> _loadNomineeName(String ownerId, String memberId) {
    final key = '$ownerId/$memberId';
    return _nomineeNameFutures.putIfAbsent(key, () async {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(ownerId)
            .collection('familyMembers')
            .doc(memberId)
            .get();

        final name = snapshot.data()?['name'];
        if (name is String && name.trim().isNotEmpty) {
          return name.trim();
        }
      } catch (_) {
        // The email remains a fallback if the family record cannot be read.
      }
      return 'Nominee';
    });
  }

  String _formatFileSize(dynamic value) {
    final bytes = value is num ? value.toDouble() : 0.0;
    if (bytes <= 0) return 'Size unavailable';
    if (bytes < 1024) return '${bytes.toStringAsFixed(0)} B';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  String _formatRequestDate(dynamic value) {
    if (value is! Timestamp) return 'Date unavailable';
    final date = value.toDate().toLocal();
    final month = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ][date.month - 1];
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day} $month ${date.year} • $hour:$minute $period';
  }

  static const String _apiUrl =
      'https://digital-legacy-admin-api.onrender.com/review-death-request';

  @override
  void initState() {
    super.initState();
    _verifyAdmin();
  }

  // --------------------------------------------------
  // VERIFY ADMIN
  // --------------------------------------------------

  Future<void> _verifyAdmin() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please sign in again.');
      }

      final token = await user.getIdTokenResult(true);
      final allowed = token.claims?['admin'] == true;

      if (!mounted) return;

      setState(() {
        _isAdmin = allowed;
        _checkingAccess = false;
        _accessError = allowed
            ? null
            : 'This account is not authorized to access the Admin Dashboard.';
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _checkingAccess = false;
        _accessError = 'Could not verify administrator access: $error';
      });
    }
  }

  // --------------------------------------------------
  // FETCH REQUESTS
  // --------------------------------------------------

  Query<Map<String, dynamic>> get _requestsQuery =>
      FirebaseFirestore.instance.collectionGroup('deathRequests');

  // --------------------------------------------------
  // APPROVE OR REJECT REQUEST USING RENDER
  // --------------------------------------------------

  Future<void> _reviewRequest({
    required String ownerId,
    required String requestId,
    required String decision,
  }) async {
    final key = '$ownerId/$requestId';

    if (_busyRequests.contains(key)) return;


final confirmed = await showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (dialogContext) => AlertDialog(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
    ),
    titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
    contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
    actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    title: Row(
      children: [
        Icon(
          decision == 'approved'
              ? Icons.verified_user_rounded
              : Icons.warning_amber_rounded,
          color: decision == 'approved'
              ? const Color(0xFF007AFF)
              : Colors.redAccent,
          size: 27,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            decision == 'approved'
                ? 'Approve request?'
                : 'Reject request?',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ),
      ],
    ),
    content: Text(
      decision == 'approved'
          ? 'The nominee will receive access to the primary member’s entire vault.'
          : 'The request will be rejected and no new vault access will be granted.',
      style: const TextStyle(
        fontSize: 14,
        height: 1.5,
        color: Color(0xFF64748B),
      ),
    ),
    actions: [
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF475569),
                side: const BorderSide(
                  color: Color(0xFFCBD5E1),
                  width: 1.2,
                ),
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: decision == 'approved'
                    ? const Color(0xFF007AFF)
                    : Colors.redAccent,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                decision == 'approved' ? 'Approve' : 'Reject',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  ),
);


    if (confirmed != true || !mounted) return;

    setState(() {
      _busyRequests.add(key);
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please sign in again.');
      }

      final idToken = await user.getIdToken(true);

      if (idToken == null || idToken.isEmpty) {
        throw Exception('Could not obtain Firebase authentication token.');
      }

      final response = await http
          .post(
            Uri.parse(_apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'ownerId': ownerId,
              'requestId': requestId,
              'decision': decision,
            }),
          )
          .timeout(const Duration(seconds: 120));

      Map<String, dynamic> responseData;

      try {
        final decoded = jsonDecode(response.body);

        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Invalid server response.');
        }

        responseData = decoded;
      } catch (_) {
        throw Exception(
          'Server returned an invalid response. HTTP ${response.statusCode}.',
        );
      }

      if (response.statusCode != 200 ||
          responseData['success'] != true) {
        throw Exception(
          responseData['message'] ??
              responseData['error'] ??
              'Request review failed. HTTP ${response.statusCode}.',
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'approved'
                ? 'Request approved successfully.'
                : 'Request rejected successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } on http.ClientException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: $error'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not review request: $error'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busyRequests.remove(key);
        });
      }
    }
  }

  // --------------------------------------------------
  // OPEN FULL-SCREEN REQUEST DETAILS
  // --------------------------------------------------

  Future<void> _showRequestDetails(
    Map<String, dynamic> data,
    String ownerId,
  ) async {
    final encoded = data['certificateBase64'] as String?;
    final memberId = data['nomineeMemberId'] as String? ?? '';
    final nomineeName = memberId.isNotEmpty
        ? await _loadNomineeName(ownerId, memberId)
        : 'Nominee';

    Uint8List? bytes;
    try {
      if (encoded != null && encoded.isNotEmpty) {
        bytes = base64Decode(encoded);
      }
    } catch (_) {
      bytes = null;
    }

    if (!mounted) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => RequestDetailsPage(
          data: data,
          certificateBytes: bytes,
          nomineeName: nomineeName,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // DASHBOARD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_checkingAccess) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Dashboard')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 56,
                  color: Colors.redAccent,
                ),
                const SizedBox(height: 16),
                Text(
                  _accessError ?? 'Access denied',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Go back'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh admin permissions',
            onPressed: _verifyAdmin,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _requestsQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load requests: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = [...snapshot.data!.docs];

          docs.sort((a, b) {
            final at = a.data()['createdAt'];
            final bt = b.data()['createdAt'];

            final ad = at is Timestamp
                ? at.toDate()
                : DateTime.fromMillisecondsSinceEpoch(0);

            final bd = bt is Timestamp
                ? bt.toDate()
                : DateTime.fromMillisecondsSinceEpoch(0);

            return bd.compareTo(ad);
          });

          final pending = docs
              .where((d) => d.data()['status'] == 'pending')
              .toList();

          final approved = docs
              .where((d) => d.data()['status'] == 'approved')
              .length;

          final rejected = docs
              .where((d) => d.data()['status'] == 'rejected')
              .length;

          return RefreshIndicator(
            onRefresh: () async {
              await Future.delayed(
                const Duration(milliseconds: 300),
              );
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF1E3A8A),
                        Color(0xFF007AFF),
                        Color(0xFF00C6FF),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.admin_panel_settings_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Verification Control Center',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Review death verification requests securely.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: _stat(
                        'Pending',
                        pending.length,
                        const Color(0xFFB7791F),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat('Approved', approved, Colors.green),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(
                        'Rejected',
                        rejected,
                        Colors.redAccent,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                Text(
                  'Pending requests (${pending.length})',
                  style: Theme.of(context).textTheme.titleLarge,
                ),

                const SizedBox(height: 12),

                if (pending.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(22),
                      child: Center(
                        child: Text('No pending verification requests.'),
                      ),
                    ),
                  ),

                ...pending.map((doc) => _requestCard(doc)),

                const SizedBox(height: 20),

                Text(
                  'Recently reviewed',
                  style: Theme.of(context).textTheme.titleLarge,
                ),

                const SizedBox(height: 12),

                ...docs
                    .where((d) => d.data()['status'] != 'pending')
                    .take(10)
                    .map((doc) => _historyCard(doc)),
              ],
            ),
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // DASHBOARD STATISTICS
  // --------------------------------------------------

  Widget _stat(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: 15,
        horizontal: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD8E6FF)),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PENDING REQUEST CARD
  // --------------------------------------------------

  Widget _requestCard(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final ownerId =
        (data['ownerId'] as String?) ??
        doc.reference.parent.parent?.id ??
        '';
    final requestId = doc.id;
    final key = '$ownerId/$requestId';
    final busy = _busyRequests.contains(key);
    final email = data['submittedByEmail'] as String? ?? '';
    final memberId = data['nomineeMemberId'] as String? ?? '';
    final certificate =
        data['certificateName'] as String? ?? 'Death certificate';
    final mime = data['certificateMimeType'] as String? ?? '';
    final fileType = mime == 'application/pdf'
        ? 'PDF'
        : mime == 'image/png'
            ? 'PNG image'
            : mime == 'image/jpeg'
                ? 'JPG image'
                : 'Document';
    final fileSize = _formatFileSize(data['certificateSizeBytes']);
    final notes = data['notes'] as String? ?? '';

    return FutureBuilder<String>(
      future: memberId.isNotEmpty
          ? _loadNomineeName(ownerId, memberId)
          : Future.value('Nominee'),
      builder: (context, nameSnapshot) {
        final nomineeName = nameSnapshot.data ??
            (email.contains('@') ? email.split('@').first : 'Nominee');

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: Color(0xFFEBF4FF),
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: Color(0xFF0052CC),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nomineeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          if (email.isNotEmpty)
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          Text(
                            'Submitted ${_formatRequestDate(data['createdAt'])}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.black45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7E6),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFF3D28B),
                        ),
                      ),
                      child: const Text(
                        'PENDING',
                        style: TextStyle(
                          color: Color(0xFF9A6700),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F9FC),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color(0xFFE8EEF9),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        mime == 'application/pdf'
                            ? Icons.picture_as_pdf_rounded
                            : Icons.image_rounded,
                        color: mime == 'application/pdf'
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF007AFF),
                        size: 25,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              certificate,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$fileType  •  $fileSize',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Text(
                    'Note: $notes',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showRequestDetails(data, ownerId),
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Review details & certificate'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: const Color(0xFF0052CC),
                      side: const BorderSide(
                        color: Color(0xFFD8E6FF),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => _reviewRequest(
                                  ownerId: ownerId,
                                  requestId: requestId,
                                  decision: 'rejected',
                                ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(
                            color: Color(0xFFF3B4B4),
                          ),
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        child: busy
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Reject',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: busy
                            ? null
                            : () => _reviewRequest(
                                  ownerId: ownerId,
                                  requestId: requestId,
                                  decision: 'approved',
                                ),
                        icon: const Icon(
                          Icons.verified_rounded,
                          size: 17,
                        ),
                        label: const Text('Approve'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          backgroundColor: const Color(0xFF007AFF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // HISTORY CARD
  // --------------------------------------------------

  Widget _historyCard(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final status = data['status'] as String? ?? 'unknown';
    final approved = status == 'approved';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 2,
      ),
      leading: Icon(
        approved
            ? Icons.check_circle_rounded
            : Icons.cancel_rounded,
        color: approved ? Colors.green : Colors.redAccent,
      ),
      title: Text(
        data['submittedByEmail'] as String? ?? 'Unknown nominee',
      ),
      subtitle: Text('Request ${doc.id}'),
      trailing: Text(
        status.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: approved ? Colors.green : Colors.redAccent,
        ),
      ),
    );
  }
}

// ==================================================
// FULL-SCREEN REQUEST DETAILS PAGE
// ==================================================

class RequestDetailsPage extends StatelessWidget {
  final Map<String, dynamic> data;
  final Uint8List? certificateBytes;
  final String nomineeName;

  const RequestDetailsPage({
    super.key,
    required this.data,
    required this.certificateBytes,
    required this.nomineeName,
  });

  String _formatDetailsDate(dynamic value) {
    DateTime? date;

    if (value is Timestamp) {
      date = value.toDate();
    } else if (value is DateTime) {
      date = value;
    }

    if (date == null) return 'Not available';

    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    final hour = (local.hour % 12 == 0 ? 12 : local.hour % 12)
        .toString()
        .padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$day/$month/$year at $hour:$minute $period';
  }

  String _formatDetailsFileSize(dynamic value) {
    final bytes = value is num ? value.toDouble() : 0.0;

    if (bytes <= 0) return 'Not available';
    if (bytes < 1024) return '${bytes.round()} B';

    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';

    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }


  @override
  Widget build(BuildContext context) {
    final mime =
        data['certificateMimeType'] as String? ?? '';

    final isImage = mime.startsWith('image/');
    final isPdf = mime == 'application/pdf';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verification Request Details'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF1E3A8A),
                    Color(0xFF007AFF),
                    Color(0xFF00C6FF),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Death Verification Review',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Review the submitted nominee and certificate information.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Nominee Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 14),

            _detail('Nominee name', nomineeName),
            _detail('Registered email', data['submittedByEmail']),
            _detail('Submitted on', _formatDetailsDate(data['createdAt'])),

            const Divider(height: 30),

            const Text(
              'Certificate Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 14),

            _detail('Certificate name', data['certificateName']),
            _detail(
              'File type',
              mime == 'application/pdf'
                  ? 'PDF document'
                  : mime == 'image/png'
                      ? 'PNG image'
                      : mime == 'image/jpeg'
                          ? 'JPG image'
                          : 'Document',
            ),
            _detail(
              'File size',
              _formatDetailsFileSize(data['certificateSizeBytes']),
            ),
            _detail(
              'Notes',
              (data['notes'] as String? ?? '').trim().isEmpty
                  ? 'No additional notes provided'
                  : data['notes'],
            ),

            const Divider(height: 30),

            const Text(
              'Death Certificate',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 14),

            if (certificateBytes == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Certificate data is missing or unreadable.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEBF4FF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      isImage
                          ? Icons.image_rounded
                          : Icons.picture_as_pdf_rounded,
                      size: 48,
                      color: const Color(0xFF0052CC),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      data['certificateName'] as String? ??
                          'Death Certificate',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          if (isImage) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullScreenImageViewer(
                                  bytes: certificateBytes!,
                                  title: data['certificateName']
                                          as String? ??
                                      'Death Certificate',
                                ),
                              ),
                            );
                          } else if (isPdf) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullScreenPdfViewer(
                                  bytes: certificateBytes!,
                                  title: data['certificateName']
                                          as String? ??
                                      'Death Certificate',
                                ),
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          isImage
                              ? Icons.zoom_in_rounded
                              : Icons.picture_as_pdf_rounded,
                        ),
                        label: Text(
                          isImage
                              ? 'Open Full-Screen Image'
                              : isPdf
                                  ? 'Open Full-Screen PDF'
                                  : 'Unsupported File Type',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, dynamic value) {
    final text = value?.toString().trim() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(
            text.isNotEmpty ? text : 'Not provided',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ==================================================
// FULL-SCREEN IMAGE VIEWER
// ==================================================

class FullScreenImageViewer extends StatelessWidget {
  final Uint8List bytes;
  final String title;

  const FullScreenImageViewer({
    super.key,
    required this.bytes,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          title,
          style: const TextStyle(fontSize: 15),
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return const Text(
                'Unable to display this image.',
                style: TextStyle(color: Colors.white),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ==================================================
// FULL-SCREEN PDF VIEWER
// ==================================================

class FullScreenPdfViewer extends StatefulWidget {
  final Uint8List bytes;
  final String title;

  const FullScreenPdfViewer({
    super.key,
    required this.bytes,
    required this.title,
  });

  @override
  State<FullScreenPdfViewer> createState() =>
      _FullScreenPdfViewerState();
}

class _FullScreenPdfViewerState
    extends State<FullScreenPdfViewer> {
  late final PdfControllerPinch _controller;

  @override
  void initState() {
    super.initState();

    _controller = PdfControllerPinch(
      document: PdfDocument.openData(widget.bytes),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontSize: 15),
        ),
      ),
      body: PdfViewPinch(
        controller: _controller,
      ),
    );
  }
}
