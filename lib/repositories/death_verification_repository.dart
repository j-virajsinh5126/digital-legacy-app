import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EligibleNominee {
  final String ownerId;
  final String memberId;
  final String nomineeName;

  const EligibleNominee({
    required this.ownerId,
    required this.memberId,
    required this.nomineeName,
  });

  @override
  bool operator ==(Object other) {
    return other is EligibleNominee &&
        other.ownerId == ownerId &&
        other.memberId == memberId;
  }

  @override
  int get hashCode => Object.hash(ownerId, memberId);
}

class DeathVerificationRepository {
  DeathVerificationRepository._();

  static final DeathVerificationRepository instance =
      DeathVerificationRepository._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _currentUid {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please sign in first.');
    }
    return user.uid;
  }

  String get _currentEmail {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw StateError('Your account does not have an email address.');
    }
    return user.email!.trim().toLowerCase();
  }

  Future<List<EligibleNominee>> findLinkedVaults() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in first.');
    }

    if (!user.emailVerified) {
      throw StateError('Please verify your email before continuing.');
    }

    final email = _currentEmail;

    final snapshot = await _firestore
        .collectionGroup('familyMembers')
        .where('email', isEqualTo: email)
        .where('nominee', isEqualTo: true)
        .get();

    final results = <EligibleNominee>[];

    for (final document in snapshot.docs) {
      final data = document.data();

      // Only accept documents stored under:
      // users/{ownerId}/familyMembers/{memberId}
      final ownerDocument = document.reference.parent.parent;

      if (ownerDocument == null || ownerDocument.parent.id != 'users') {
        continue;
      }

      final ownerId = ownerDocument.id;
      final memberId = document.id;
      final nomineeName = (data['name'] as String? ?? '').trim();

      if (ownerId.isEmpty || memberId.isEmpty || nomineeName.isEmpty) {
        continue;
      }

      // Avoid treating the signed-in user as their own linked vault.
      if (ownerId == user.uid) {
        continue;
      }

      results.add(
        EligibleNominee(
          ownerId: ownerId,
          memberId: memberId,
          nomineeName: nomineeName,
        ),
      );
    }

    results.sort(
      (a, b) =>
          a.nomineeName.toLowerCase().compareTo(b.nomineeName.toLowerCase()),
    );

    return results;
  }

  Future<String> submitRequest({
    required EligibleNominee nominee,
    required String certificateName,
    required String mimeType,
    required Uint8List certificateBytes,
    required String notes,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in first.');
    }

    if (!user.emailVerified) {
      throw StateError('Please verify your email before submitting.');
    }

    if (certificateBytes.isEmpty) {
      throw ArgumentError('The selected certificate is empty.');
    }

    if (certificateBytes.length > 600 * 1024) {
      throw ArgumentError('The certificate must be 600 KB or smaller.');
    }

    if (!const {
      'application/pdf',
      'image/jpeg',
      'image/png',
    }.contains(mimeType)) {
      throw ArgumentError('Unsupported certificate file type.');
    }

    // Recheck the nominee record before submitting.
    final memberReference = _firestore
        .collection('users')
        .doc(nominee.ownerId)
        .collection('familyMembers')
        .doc(nominee.memberId);

    final memberSnapshot = await memberReference.get();

    if (!memberSnapshot.exists) {
      throw StateError('The linked nominee record no longer exists.');
    }

    final memberData = memberSnapshot.data()!;
    final storedEmail = (memberData['email'] as String? ?? '')
        .trim()
        .toLowerCase();

    if (memberData['nominee'] != true || storedEmail != _currentEmail) {
      throw StateError(
        'This account is not registered as a nominee for that vault.',
      );
    }

    final requestReference = _firestore
        .collection('users')
        .doc(nominee.ownerId)
        .collection('deathRequests')
        .doc();

    await requestReference.set({
      'ownerId': nominee.ownerId,
      'nomineeMemberId': nominee.memberId,
      'submittedByUid': _currentUid,
      'submittedByEmail': _currentEmail,
      'certificateName': certificateName,
      'certificateMimeType': mimeType,
      'certificateBase64': base64Encode(certificateBytes),
      'certificateSizeBytes': certificateBytes.length,
      'notes': notes.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return requestReference.id;
  }

  Future<List<Map<String, dynamic>>> getMyRequests() async {
    final snapshot = await _firestore
        .collectionGroup('deathRequests')
        .where('submittedByUid', isEqualTo: _currentUid)
        .get();

    final requests = snapshot.docs.map((document) {
      return <String, dynamic>{...document.data(), 'id': document.id, 'requestId': document.id};
    }).toList();

    requests.sort((a, b) {
      final aTime = a['createdAt'];
      final bTime = b['createdAt'];

      final aDate = aTime is Timestamp
          ? aTime.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = bTime is Timestamp
          ? bTime.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return requests;
  }
}
