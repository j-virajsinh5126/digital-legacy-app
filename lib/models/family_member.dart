enum FamilyRelation {
  spouse,
  son,
  daughter,
  father,
  mother,
  brother,
  sister,
  other,
}

extension FamilyRelationExtension on FamilyRelation {
  String get label {
    switch (this) {
      case FamilyRelation.spouse:
        return 'Spouse';
      case FamilyRelation.son:
        return 'Son';
      case FamilyRelation.daughter:
        return 'Daughter';
      case FamilyRelation.father:
        return 'Father';
      case FamilyRelation.mother:
        return 'Mother';
      case FamilyRelation.brother:
        return 'Brother';
      case FamilyRelation.sister:
        return 'Sister';
      case FamilyRelation.other:
        return 'Other';
    }
  }
}

class FamilyMember {
  final String id;
  final String name;
  final FamilyRelation relation;
  final String phone;
  final String email;
  final bool nominee;
  final bool beneficiary;
  final bool emergencyContact;

  const FamilyMember({
    required this.id,
    required this.name,
    required this.relation,
    required this.phone,
    required this.email,
    required this.nominee,
    required this.beneficiary,
    required this.emergencyContact,
  });

  /// Returns an updated copy while retaining unchanged values.
  FamilyMember copyWith({
    String? id,
    String? name,
    FamilyRelation? relation,
    String? phone,
    String? email,
    bool? nominee,
    bool? beneficiary,
    bool? emergencyContact,
  }) {
    return FamilyMember(
      id: id ?? this.id,
      name: name ?? this.name,
      relation: relation ?? this.relation,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      nominee: nominee ?? this.nominee,
      beneficiary: beneficiary ?? this.beneficiary,
      emergencyContact: emergencyContact ?? this.emergencyContact,
    );
  }

  /// Normalizes email consistently before storing it in Firestore.
  static String normalizeEmail(String email) {
    return email.trim().toLowerCase();
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'name': name.trim(),
      'relation': relation.name,
      'phone': phone.trim(),
      'email': normalizeEmail(email),
      'nominee': nominee,
      'beneficiary': beneficiary,
      'emergencyContact': emergencyContact,
    };
  }

  factory FamilyMember.fromFirestoreMap(String id, Map<String, dynamic> data) {
    final relationName = data['relation'] as String? ?? 'other';

    return FamilyMember(
      id: id,
      name: data['name'] as String? ?? '',
      relation: FamilyRelation.values.firstWhere(
        (item) => item.name == relationName,
        orElse: () => FamilyRelation.other,
      ),
      phone: data['phone'] as String? ?? '',
      email: normalizeEmail(data['email'] as String? ?? ''),
      nominee: data['nominee'] as bool? ?? false,
      beneficiary: data['beneficiary'] as bool? ?? false,
      emergencyContact: data['emergencyContact'] as bool? ?? false,
    );
  }
}
