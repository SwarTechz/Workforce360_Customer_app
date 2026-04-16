// Wallet and transaction models

import 'package:cloud_firestore/cloud_firestore.dart';

/// Wallet model representing a user's wallet
class Wallet {
  final String companyId;
  final double balance;
  final String? linkedBank;
  final DateTime? createdAt;
  final DateTime? lastUpdated;

  Wallet({
    required this.companyId,
    required this.balance,
    this.linkedBank,
    this.createdAt,
    this.lastUpdated,
  });

  factory Wallet.fromMap(Map<String, dynamic> map) {
    return Wallet(
      companyId: map['companyId'] ?? '',
      balance: (map['balance'] ?? 0).toDouble(),
      linkedBank: map['linkedBank'],
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
      lastUpdated: map['lastUpdated'] != null
          ? (map['lastUpdated'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'companyId': companyId,
      'balance': balance,
      'linkedBank': linkedBank,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'lastUpdated': lastUpdated != null ? Timestamp.fromDate(lastUpdated!) : null,
    };
  }

  Wallet copyWith({
    String? companyId,
    double? balance,
    String? linkedBank,
    DateTime? createdAt,
    DateTime? lastUpdated,
  }) {
    return Wallet(
      companyId: companyId ?? this.companyId,
      balance: balance ?? this.balance,
      linkedBank: linkedBank ?? this.linkedBank,
      createdAt: createdAt ?? this.createdAt,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}

/// Transaction type enum
enum TransactionType {
  credit,
  debit;

  String get displayName {
    switch (this) {
      case TransactionType.credit:
        return 'Credit';
      case TransactionType.debit:
        return 'Debit';
    }
  }
}

/// Transaction status enum
enum TransactionStatus {
  pending,
  completed,
  failed;

  String get displayName {
    switch (this) {
      case TransactionStatus.pending:
        return 'Pending';
      case TransactionStatus.completed:
        return 'Completed';
      case TransactionStatus.failed:
        return 'Failed';
    }
  }
}

/// Transaction model representing wallet transactions
class WalletTransaction {
  final String transactionId;
  final DateTime date;
  final String jobId;
  final double amount;
  final TransactionStatus status;
  final String? notes;
  final TransactionType type;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final DateTime? failedAt;
  final String? failureReason;
  final bool processingLock;
  final DateTime? lockExpiry;
  final Map<String, dynamic>? bankDetails;

  WalletTransaction({
    required this.transactionId,
    required this.date,
    required this.jobId,
    required this.amount,
    required this.status,
    this.notes,
    required this.type,
    this.createdAt,
    this.completedAt,
    this.failedAt,
    this.failureReason,
    this.processingLock = false,
    this.lockExpiry,
    this.bankDetails,
  });

  factory WalletTransaction.fromMap(String id, Map<String, dynamic> map) {
    // Parse status
    final statusStr = (map['status'] ?? 'pending').toString().toLowerCase();
    TransactionStatus status;
    switch (statusStr) {
      case 'completed':
        status = TransactionStatus.completed;
        break;
      case 'failed':
        status = TransactionStatus.failed;
        break;
      default:
        status = TransactionStatus.pending;
    }

    // Parse type
    final typeStr = (map['type'] ?? 'debit').toString().toLowerCase();
    TransactionType type;
    switch (typeStr) {
      case 'credit':
        type = TransactionType.credit;
        break;
      default:
        type = TransactionType.debit;
    }

    return WalletTransaction(
      transactionId: id,
      date: map['date'] != null
          ? (map['date'] as Timestamp).toDate()
          : DateTime.now(),
      jobId: map['jobId'] ?? '',
      amount: (map['amount'] ?? 0).toDouble(),
      status: status,
      notes: map['notes'],
      type: type,
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
      completedAt: map['completedAt'] != null
          ? (map['completedAt'] as Timestamp).toDate()
          : null,
      failedAt: map['failedAt'] != null
          ? (map['failedAt'] as Timestamp).toDate()
          : null,
      failureReason: map['failureReason'],
      processingLock: map['processingLock'] ?? false,
      lockExpiry: map['lockExpiry'] != null
          ? (map['lockExpiry'] as Timestamp).toDate()
          : null,
      bankDetails: map['bankDetails'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'transactionId': transactionId,
      'date': Timestamp.fromDate(date),
      'jobId': jobId,
      'amount': amount,
      'status': status.displayName,
      'notes': notes,
      'type': type.name,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'failedAt': failedAt != null ? Timestamp.fromDate(failedAt!) : null,
      'failureReason': failureReason,
      'processingLock': processingLock,
      'lockExpiry': lockExpiry != null ? Timestamp.fromDate(lockExpiry!) : null,
      'bankDetails': bankDetails,
    };
  }

  WalletTransaction copyWith({
    String? transactionId,
    DateTime? date,
    String? jobId,
    double? amount,
    TransactionStatus? status,
    String? notes,
    TransactionType? type,
    DateTime? createdAt,
    DateTime? completedAt,
    DateTime? failedAt,
    String? failureReason,
    bool? processingLock,
    DateTime? lockExpiry,
    Map<String, dynamic>? bankDetails,
  }) {
    return WalletTransaction(
      transactionId: transactionId ?? this.transactionId,
      date: date ?? this.date,
      jobId: jobId ?? this.jobId,
      amount: amount ?? this.amount,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      failedAt: failedAt ?? this.failedAt,
      failureReason: failureReason ?? this.failureReason,
      processingLock: processingLock ?? this.processingLock,
      lockExpiry: lockExpiry ?? this.lockExpiry,
      bankDetails: bankDetails ?? this.bankDetails,
    );
  }

  /// Check if transaction is credit (positive amount)
  bool get isCredit => type == TransactionType.credit || amount > 0;

  /// Get absolute amount value
  double get absoluteAmount => amount.abs();
}

/// Bank details model (extended from profile_models.dart)
class BankDetailsExtended {
  final String accountHolderName;
  final String accountNumber;
  final String bankName;
  final String ifscCode;
  final String? upiId;

  BankDetailsExtended({
    required this.accountHolderName,
    required this.accountNumber,
    required this.bankName,
    required this.ifscCode,
    this.upiId,
  });

  factory BankDetailsExtended.fromMap(Map<String, dynamic> map) {
    return BankDetailsExtended(
      accountHolderName: map['accountHolderName'] ?? '',
      accountNumber: map['accountNumber'] ?? '',
      bankName: map['bankName'] ?? '',
      ifscCode: map['ifscCode'] ?? '',
      upiId: map['upiId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'accountHolderName': accountHolderName,
      'accountNumber': accountNumber,
      'bankName': bankName,
      'ifscCode': ifscCode,
      if (upiId != null) 'upiId': upiId,
    };
  }

  bool get isEmpty =>
      accountHolderName.isEmpty &&
      accountNumber.isEmpty &&
      bankName.isEmpty &&
      ifscCode.isEmpty;

  /// Get masked account number for display
  String getMaskedAccountNumber() {
    if (accountNumber.isEmpty) return '';
    final cleaned = accountNumber.replaceAll(RegExp(r"\s+"), '');
    if (cleaned.length <= 4) return cleaned;
    return '****${cleaned.substring(cleaned.length - 4)}';
  }

  /// Get display string for bank details
  String getDisplayString() {
    return '$bankName ${getMaskedAccountNumber()}';
  }
}

