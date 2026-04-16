import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents different reasons for blocking a company account
enum BlockReason {
  fraudIndustry('Fraud Industry', 'Suspected fraudulent business activities'),
  incompletePayment('Incomplete Payment', 'Outstanding or incomplete payment obligations'),
  disciplinaryAction('Disciplinary Action', 'Violation of platform policies or terms'),
  documentFraud('Document Fraud', 'Submission of fake or manipulated documents'),
  workerComplaints('Worker Complaints', 'Multiple serious complaints from workers'),
  contractViolation('Contract Violation', 'Breach of contract or agreement terms'),
  safetyViolations('Safety Violations', 'Workplace safety violations or incidents'),
  legalIssues('Legal Issues', 'Pending legal proceedings or investigations'),
  suspiciousActivity('Suspicious Activity', 'Unusual or suspicious account activity'),
  other('Other', 'Other reasons specified by admin');

  final String displayName;
  final String description;

  const BlockReason(this.displayName, this.description);

  static BlockReason fromString(String value) {
    return BlockReason.values.firstWhere(
      (reason) => reason.name == value,
      orElse: () => BlockReason.other,
    );
  }
}

/// Represents the status of a company account
enum AccountStatus {
  active('Active', 'Account is in good standing'),
  blocked('Blocked', 'Account has been blocked'),
  suspended('Suspended', 'Account is temporarily suspended'),
  underReview('Under Review', 'Account is under administrative review');

  final String displayName;
  final String description;

  const AccountStatus(this.displayName, this.description);

  static AccountStatus fromString(String value) {
    return AccountStatus.values.firstWhere(
      (status) => status.name == value || status.displayName.toLowerCase() == value.toLowerCase(),
      orElse: () => AccountStatus.active,
    );
  }
}

/// Model for a single block record in the company's history
class BlockRecord {
  final String id;
  final String companyId;
  final BlockReason reason;
  final String? customReason; // For 'other' reason type
  final String? description; // Detailed description
  final DateTime blockedAt;
  final String blockedBy; // Admin ID or name
  final String? blockedByEmail;
  final DateTime? unblockedAt;
  final String? unblockedBy; // Admin ID or name
  final String? unblockedByEmail;
  final String? unblockReason;
  final bool isActive; // Whether this block is currently active
  final Map<String, dynamic>? metadata; // Additional information

  BlockRecord({
    required this.id,
    required this.companyId,
    required this.reason,
    this.customReason,
    this.description,
    required this.blockedAt,
    required this.blockedBy,
    this.blockedByEmail,
    this.unblockedAt,
    this.unblockedBy,
    this.unblockedByEmail,
    this.unblockReason,
    required this.isActive,
    this.metadata,
  });

  /// Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'companyId': companyId,
      'reason': reason.name,
      'customReason': customReason,
      'description': description,
      'blockedAt': Timestamp.fromDate(blockedAt),
      'blockedBy': blockedBy,
      'blockedByEmail': blockedByEmail,
      'unblockedAt': unblockedAt != null ? Timestamp.fromDate(unblockedAt!) : null,
      'unblockedBy': unblockedBy,
      'unblockedByEmail': unblockedByEmail,
      'unblockReason': unblockReason,
      'isActive': isActive,
      'metadata': metadata,
    };
  }

  /// Create from Firestore document
  factory BlockRecord.fromMap(Map<String, dynamic> map) {
    return BlockRecord(
      id: map['id'] ?? '',
      companyId: map['companyId'] ?? '',
      reason: BlockReason.fromString(map['reason'] ?? 'other'),
      customReason: map['customReason'],
      description: map['description'],
      blockedAt: (map['blockedAt'] as Timestamp).toDate(),
      blockedBy: map['blockedBy'] ?? '',
      blockedByEmail: map['blockedByEmail'],
      unblockedAt: map['unblockedAt'] != null
          ? (map['unblockedAt'] as Timestamp).toDate()
          : null,
      unblockedBy: map['unblockedBy'],
      unblockedByEmail: map['unblockedByEmail'],
      unblockReason: map['unblockReason'],
      isActive: map['isActive'] ?? false,
      metadata: map['metadata'],
    );
  }

  /// Create from Firestore DocumentSnapshot
  factory BlockRecord.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BlockRecord.fromMap({...data, 'id': doc.id});
  }

  /// Create a copy with updated fields
  BlockRecord copyWith({
    String? id,
    String? companyId,
    BlockReason? reason,
    String? customReason,
    String? description,
    DateTime? blockedAt,
    String? blockedBy,
    String? blockedByEmail,
    DateTime? unblockedAt,
    String? unblockedBy,
    String? unblockedByEmail,
    String? unblockReason,
    bool? isActive,
    Map<String, dynamic>? metadata,
  }) {
    return BlockRecord(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      reason: reason ?? this.reason,
      customReason: customReason ?? this.customReason,
      description: description ?? this.description,
      blockedAt: blockedAt ?? this.blockedAt,
      blockedBy: blockedBy ?? this.blockedBy,
      blockedByEmail: blockedByEmail ?? this.blockedByEmail,
      unblockedAt: unblockedAt ?? this.unblockedAt,
      unblockedBy: unblockedBy ?? this.unblockedBy,
      unblockedByEmail: unblockedByEmail ?? this.unblockedByEmail,
      unblockReason: unblockReason ?? this.unblockReason,
      isActive: isActive ?? this.isActive,
      metadata: metadata ?? this.metadata,
    );
  }
}

