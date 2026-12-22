enum DocumentCategory {
  identity,
  property,
  bank,
  insurance,
  investment,
  loan,
  vehicle,
  legal,
  other,
}

extension DocumentCategoryExtension on DocumentCategory {
  String get label {
    switch (this) {
      case DocumentCategory.identity:
        return 'Identity';
      case DocumentCategory.property:
        return 'Property';
      case DocumentCategory.bank:
        return 'Bank';
      case DocumentCategory.insurance:
        return 'Insurance';
      case DocumentCategory.investment:
        return 'Investment';
      case DocumentCategory.loan:
        return 'Loan';
      case DocumentCategory.vehicle:
        return 'Vehicle';
      case DocumentCategory.legal:
        return 'Legal';
      case DocumentCategory.other:
        return 'Other';
    }
  }
}

class VaultDocument {
  final String id;
  final String name;
  final DocumentCategory category;
  final String description;
  final String fileName;
  // Kept for compatibility with old records. New cloud documents don't rely on it.
  final String filePath;
  final DateTime addedAt;
  final bool important;
  final String? mimeType;
  final String? fileBase64;
  final int fileSizeBytes;

  const VaultDocument({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.fileName,
    required this.filePath,
    required this.addedAt,
    required this.important,
    this.mimeType,
    this.fileBase64,
    this.fileSizeBytes = 0,
  });

  bool get hasCloudContent => fileBase64 != null && fileBase64!.isNotEmpty;
}
