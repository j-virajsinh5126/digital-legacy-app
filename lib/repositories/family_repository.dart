import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/family_member.dart';

class FamilyRepository {
  FamilyRepository._();

  static final FamilyRepository instance = FamilyRepository._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final List<FamilyMember> _members = [];

  bool _isLoaded = false;

  List<FamilyMember> get members => List.unmodifiable(_members);

  int get nomineeCount => _members.where((member) => member.nominee).length;

  String get _currentUid {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('Please sign in to continue.');
    }

    if (!user.emailVerified) {
      throw StateError('Please verify your email address before continuing.');
    }

    return user.uid;
  }

  String get _currentEmail {
    final email = FirebaseAuth.instance.currentUser?.email
        ?.trim()
        .toLowerCase();

    if (email == null || email.isEmpty) {
      throw StateError(
        'We couldn’t find an email address for your account. '
        'Please check your account settings.',
      );
    }

    return email;
  }

  CollectionReference<Map<String, dynamic>> _familyCollection(String uid) {
    return _firestore.collection('users').doc(uid).collection('familyMembers');
  }

  DocumentReference<Map<String, dynamic>> _slot(String uid, String slotId) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('nomineeSlots')
        .doc(slotId);
  }

  String _normalizeEmail(String email) => FamilyMember.normalizeEmail(email);

  String _normalizePhone(String phone) =>
      phone.replaceAll(RegExp(r'[^0-9]'), '');

  bool _samePhone(String first, String second) {
    final a = _normalizePhone(first);
    final b = _normalizePhone(second);

    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;

    if (a.length >= 10 && b.length >= 10) {
      return a.substring(a.length - 10) == b.substring(b.length - 10);
    }

    return false;
  }

  Future<String> _getPrimaryPhone(String uid) async {
    final snapshot = await _firestore.collection('users').doc(uid).get();

    return (snapshot.data()?['phone'] as String? ?? '').trim();
  }

  Future<void> _validateNominee(String uid, FamilyMember member) async {
    if (!member.nominee) return;

    final email = _normalizeEmail(member.email);

    if (email.isEmpty) {
      throw StateError('Please enter an email address for the nominee.');
    }

    if (email == _currentEmail) {
      throw StateError(
        'This is your own email address. '
        'Please enter another person’s email address.',
      );
    }

    final primaryPhone = await _getPrimaryPhone(uid);

    if (primaryPhone.isEmpty) {
      throw StateError(
        'Please add your mobile number to your profile before '
        'registering a nominee.',
      );
    }

    if (_samePhone(primaryPhone, member.phone)) {
      throw StateError(
        'This is your own mobile number. '
        'Please enter the nominee’s mobile number.',
      );
    }
  }

  Never _throwFriendlyFirebaseError(FirebaseException error, String action) {
    if (error.code == 'permission-denied') {
      throw StateError(
        'We couldn’t $action because access was denied. '
        'Please check your Firestore security rules and try again.',
      );
    }

    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      throw StateError(
        'We couldn’t $action because of a connection problem. '
        'Check your internet connection and try again.',
      );
    }

    if (error.code == 'unauthenticated') {
      throw StateError('Your session may have expired. Please sign in again.');
    }

    throw StateError('We couldn’t $action right now. Please try again.');
  }

  /// Validates the nominee-slot records against the family-member records.
  Future<void> _validateNomineeSlots(
    String uid,
    List<FamilyMember> nominees,
  ) async {
    if (nominees.length > 2) {
      throw StateError(
        'You already have more than two nominees. '
        'Remove the extra nominees before continuing.',
      );
    }

    final slot1Ref = _slot(uid, 'slot1');
    final slot2Ref = _slot(uid, 'slot2');

    await _firestore.runTransaction((transaction) async {
      final slot1 = await transaction.get(slot1Ref);
      final slot2 = await transaction.get(slot2Ref);

      final slotIds = <String>[];

      if (slot1.exists) slotIds.add('slot1');
      if (slot2.exists) slotIds.add('slot2');

      final slotMemberIds = <String>[];

      if (slot1.exists) {
        final data = slot1.data()!;
        if (data['ownerId'] != uid) {
          throw StateError('Invalid nominee slot ownership.');
        }
        final id = data['memberId'];
        if (id is! String || id.isEmpty) {
          throw StateError('A nominee slot contains invalid data.');
        }
        slotMemberIds.add(id);
      }

      if (slot2.exists) {
        final data = slot2.data()!;
        if (data['ownerId'] != uid) {
          throw StateError('Invalid nominee slot ownership.');
        }
        final id = data['memberId'];
        if (id is! String || id.isEmpty) {
          throw StateError('A nominee slot contains invalid data.');
        }
        slotMemberIds.add(id);
      }

      if (slotMemberIds.toSet().length != slotMemberIds.length) {
        throw StateError(
          'The same nominee occupies both slots. '
          'Refresh your family list and correct the nominee slots.',
        );
      }

      if (slotIds.length > 2) {
        throw StateError('Only two nominee slots are supported.');
      }

      for (final memberId in slotMemberIds) {
        final matching = nominees.where((m) => m.id == memberId);

        if (matching.length != 1) {
          throw StateError(
            'Nominee slots are out of sync with your family members. '
            'Refresh your family list and try again.',
          );
        }
      }
    });
  }

  Future<void> loadMembers({bool forceRefresh = false}) async {
    if (_isLoaded && !forceRefresh) return;

    final uid = _currentUid;

    try {
      final snapshot = await _familyCollection(uid)
          .orderBy('createdAt', descending: true)
          .get();

      final loaded = snapshot.docs
          .map((doc) => FamilyMember.fromFirestoreMap(doc.id, doc.data()))
          .toList();

      final nominees = loaded.where((m) => m.nominee).toList();

      if (nominees.length > 2) {
        throw StateError(
          'Your account has more than two nominees saved. '
          'Please remove the extra nominees before continuing.',
        );
      }

      final primaryPhone = await _getPrimaryPhone(uid);
      final currentEmail = _currentEmail;

      final hasSelfNominee = nominees.any(
        (member) =>
            _normalizeEmail(member.email) == currentEmail ||
            (primaryPhone.isNotEmpty && _samePhone(primaryPhone, member.phone)),
      );

      if (hasSelfNominee) {
        throw StateError(
          'One of your nominees uses your own email address or '
          'mobile number. Please correct that entry.',
        );
      }

      // There is no reason to touch nomineeSlots when this owner has no
      // nominees. Skipping the transaction also avoids requiring nomineeSlots
      // read permissions for an ordinary family list.
      if (nominees.isNotEmpty) {
        // Backfill missing nominee slots while preserving valid assignments.
        await _firestore.runTransaction((transaction) async {
        final slot1 = _slot(uid, 'slot1');
        final slot2 = _slot(uid, 'slot2');

        final s1 = await transaction.get(slot1);
        final s2 = await transaction.get(slot2);

        final occupied = <String>{
          if (s1.exists) (s1.data()?['memberId'] as String? ?? ''),
          if (s2.exists) (s2.data()?['memberId'] as String? ?? ''),
        }..remove('');

        if (s1.exists && s1.data()?['ownerId'] != uid ||
            s2.exists && s2.data()?['ownerId'] != uid) {
          throw StateError('Invalid nominee slot ownership.');
        }

        if (s1.exists &&
            s2.exists &&
            s1.data()?['memberId'] == s2.data()?['memberId']) {
          throw StateError(
            'The same nominee occupies both slots. '
            'Please correct the nominee slots.',
          );
        }

        final memberById = {for (final member in nominees) member.id: member};

        for (final id in occupied) {
          if (!memberById.containsKey(id)) {
            throw StateError(
              'A nominee slot refers to a missing or inactive nominee. '
              'Refresh your family list and correct the nominee slots.',
            );
          }
        }

        var slot1Free = !s1.exists;
        var slot2Free = !s2.exists;

        for (final member in nominees.where((m) => !occupied.contains(m.id))) {
          final slotRef = slot1Free ? slot1 : (slot2Free ? slot2 : null);

          if (slotRef == null) {
            throw StateError(
              'There are no available nominee slots. '
              'Please correct your nominee records.',
            );
          }

          transaction.set(slotRef, {
            'ownerId': uid,
            'memberId': member.id,
            'email': _normalizeEmail(member.email),
            'createdAt': FieldValue.serverTimestamp(),
          });

          occupied.add(member.id);

          if (slotRef.id == 'slot1') {
            slot1Free = false;
          } else {
            slot2Free = false;
          }
        }
        });
      }

      _members
        ..clear()
        ..addAll(loaded);

      _isLoaded = true;
    } on FirebaseException catch (e) {
      _throwFriendlyFirebaseError(e, 'load your family members');
    }
  }

  Future<void> addMember(FamilyMember member) async {
    final uid = _currentUid;

    await _validateNominee(uid, member);

    final collection = _familyCollection(uid);
    final memberRef = collection.doc();

    try {
      final memberData = {
        ...member.toFirestoreMap(),
        'ownerId': uid,
        'createdAt': FieldValue.serverTimestamp(),
      };

      if (!member.nominee) {
        // A regular family member does not need nominee-slot reads or writes.
        // Keeping this as a direct write prevents unrelated nominee-slot rules
        // from blocking normal family-member creation.
        await memberRef.set(memberData);
      } else {
        await _firestore.runTransaction((transaction) async {
          final slot1 = _slot(uid, 'slot1');
          final slot2 = _slot(uid, 'slot2');

          // Read both slots before making any writes.
          final s1 = await transaction.get(slot1);
          final s2 = await transaction.get(slot2);

          final DocumentReference<Map<String, dynamic>>? selectedSlot =
              !s1.exists ? slot1 : (!s2.exists ? slot2 : null);

          if (selectedSlot == null) {
            throw StateError(
              'You already have two nominees. '
              'Remove an existing nominee before adding another.',
            );
          }

          transaction.set(memberRef, memberData);
          transaction.set(selectedSlot, {
            'ownerId': uid,
            'memberId': memberRef.id,
            'email': _normalizeEmail(member.email),
            'createdAt': FieldValue.serverTimestamp(),
          });
        });
      }
    } on FirebaseException catch (e) {
      _throwFriendlyFirebaseError(e, 'save this family member');
    }

    _members.insert(
      0,
      member.copyWith(
        id: memberRef.id,
        name: member.name.trim(),
        phone: member.phone.trim(),
        email: _normalizeEmail(member.email),
      ),
    );

    _isLoaded = true;
  }

  /// Updates an existing family member and synchronizes nominee slots.
  Future<void> updateMember(FamilyMember updatedMember) async {
    final uid = _currentUid;

    if (updatedMember.id.trim().isEmpty) {
      throw StateError(
        'We couldn’t identify this family member. Refresh and try again.',
      );
    }

    final index = _members.indexWhere(
      (member) => member.id == updatedMember.id,
    );

    if (updatedMember.nominee) {
      await _validateNominee(uid, updatedMember);
    }

    final memberRef = _familyCollection(uid).doc(updatedMember.id);

    try {
      await _firestore.runTransaction((transaction) async {
        final memberSnapshot = await transaction.get(memberRef);

        if (!memberSnapshot.exists) {
          throw StateError(
            'This family member no longer exists. Refresh your list.',
          );
        }

        final existingData = memberSnapshot.data()!;

        if (existingData['ownerId'] != uid) {
          throw StateError('You cannot edit this family member.');
        }

        final wasNominee = existingData['nominee'] == true;
        final willBeNominee = updatedMember.nominee;

        final slot1 = _slot(uid, 'slot1');
        final slot2 = _slot(uid, 'slot2');

        // Read both slots before making any writes.
        final s1 = await transaction.get(slot1);
        final s2 = await transaction.get(slot2);

        final slot1MemberId = s1.data()?['memberId'] as String?;
        final slot2MemberId = s2.data()?['memberId'] as String?;

        final ownsSlot1 = s1.exists && slot1MemberId == updatedMember.id;
        final ownsSlot2 = s2.exists && slot2MemberId == updatedMember.id;

        if (ownsSlot1 && ownsSlot2) {
          throw StateError(
            'This nominee occupies both slots. '
            'Correct the nominee slots before editing.',
          );
        }

        DocumentReference<Map<String, dynamic>>? targetSlot;

        if (willBeNominee) {
          if (ownsSlot1) {
            targetSlot = slot1;
          } else if (ownsSlot2) {
            targetSlot = slot2;
          } else if (!s1.exists) {
            targetSlot = slot1;
          } else if (!s2.exists) {
            targetSlot = slot2;
          } else {
            throw StateError(
              'You already have two nominees. '
              'Remove an existing nominee before selecting another.',
            );
          }
        }

        transaction.update(memberRef, updatedMember.toFirestoreMap());

        if (willBeNominee) {
          transaction.set(targetSlot!, {
            'ownerId': uid,
            'memberId': updatedMember.id,
            'email': _normalizeEmail(updatedMember.email),
            'createdAt': FieldValue.serverTimestamp(),
          });
        } else if (wasNominee) {
          if (ownsSlot1) transaction.delete(slot1);
          if (ownsSlot2) transaction.delete(slot2);
        }
      });
    } on FirebaseException catch (e) {
      _throwFriendlyFirebaseError(e, 'update this family member');
    }

    final normalizedMember = updatedMember.copyWith(
      name: updatedMember.name.trim(),
      phone: updatedMember.phone.trim(),
      email: _normalizeEmail(updatedMember.email),
    );

    if (index >= 0) {
      _members[index] = normalizedMember;
    } else {
      _isLoaded = false;
    }
  }

  Future<void> removeMember(String id) async {
    final uid = _currentUid;
    final memberRef = _familyCollection(uid).doc(id);

    try {
      await _firestore.runTransaction((transaction) async {
        final memberSnapshot = await transaction.get(memberRef);

        if (!memberSnapshot.exists) return;

        final data = memberSnapshot.data()!;

        if (data['ownerId'] != uid) {
          throw StateError('You cannot remove this family member.');
        }

        final slot1 = _slot(uid, 'slot1');
        final slot2 = _slot(uid, 'slot2');

        // Read both slots before making any writes.
        final s1 = await transaction.get(slot1);
        final s2 = await transaction.get(slot2);

        if (data['nominee'] == true) {
          if (s1.exists && s1.data()?['memberId'] == id) {
            transaction.delete(slot1);
          }

          if (s2.exists && s2.data()?['memberId'] == id) {
            transaction.delete(slot2);
          }
        }

        transaction.delete(memberRef);
      });
    } on FirebaseException catch (e) {
      _throwFriendlyFirebaseError(e, 'remove this family member');
    }

    _members.removeWhere((member) => member.id == id);
    _isLoaded = true;
  }

  void clearCache() {
    _members.clear();
    _isLoaded = false;
  }
}
