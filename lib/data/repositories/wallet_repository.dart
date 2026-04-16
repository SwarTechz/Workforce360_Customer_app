// Wallet repository for data operations

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/wallet_models.dart';

/// Repository for wallet-related data operations
class WalletRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get wallet data for a company
  Future<Wallet?> getWallet(String companyId) async {
    try {
      final doc = await _firestore
          .collection('wallets')
          .doc(companyId)
          .get();

      if (doc.exists && doc.data() != null) {
        return Wallet.fromMap(doc.data()!);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load wallet: $e');
    }
  }

  /// Get wallet balance
  Future<double> getWalletBalance(String companyId) async {
    try {
      final wallet = await getWallet(companyId);
      return wallet?.balance ?? 0.0;
    } catch (e) {
      throw Exception('Failed to load wallet balance: $e');
    }
  }

  /// Create or initialize wallet
  Future<void> createWallet(String companyId, {double initialBalance = 0.0}) async {
    try {
      final now = Timestamp.now();
      await _firestore.collection('wallets').doc(companyId).set({
        'companyId': companyId,
        'balance': initialBalance,
        'createdAt': now,
        'lastUpdated': now,
      });
    } catch (e) {
      throw Exception('Failed to create wallet: $e');
    }
  }

  /// Update wallet balance
  Future<void> updateWalletBalance(String companyId, double newBalance) async {
    try {
      await _firestore.collection('wallets').doc(companyId).update({
        'balance': newBalance,
        'lastUpdated': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to update wallet balance: $e');
    }
  }

  /// Stream wallet data
  Stream<Wallet?> streamWallet(String companyId) {
    return _firestore
        .collection('wallets')
        .doc(companyId)
        .snapshots()
        .map((doc) {
      if (doc.exists && doc.data() != null) {
        return Wallet.fromMap(doc.data()!);
      }
      return null;
    });
  }

  /// Get transactions for a wallet
  Future<List<WalletTransaction>> getTransactions(
    String companyId, {
    int limit = 50,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('wallets')
          .doc(companyId)
          .collection('transactions')
          .orderBy('date', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => WalletTransaction.fromMap(doc.id, doc.data()))
          .toList();
    } catch (e) {
      throw Exception('Failed to load transactions: $e');
    }
  }

  /// Stream transactions for a wallet
  Stream<List<WalletTransaction>> streamTransactions(
    String companyId, {
    int limit = 50,
  }) {
    return _firestore
        .collection('wallets')
        .doc(companyId)
        .collection('transactions')
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => WalletTransaction.fromMap(doc.id, doc.data()))
            .toList());
  }

  /// Get a single transaction
  Future<WalletTransaction?> getTransaction(
    String companyId,
    String transactionId,
  ) async {
    try {
      final doc = await _firestore
          .collection('wallets')
          .doc(companyId)
          .collection('transactions')
          .doc(transactionId)
          .get();

      if (doc.exists && doc.data() != null) {
        return WalletTransaction.fromMap(doc.id, doc.data()!);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load transaction: $e');
    }
  }

  /// Create a pending transaction
  Future<String> createPendingTransaction({
    required String companyId,
    required String jobId,
    required double amount,
    required TransactionType type,
    String? notes,
    Map<String, dynamic>? bankDetails,
  }) async {
    try {
      final walletRef = _firestore.collection('wallets').doc(companyId);
      final txRef = walletRef.collection('transactions').doc();
      final now = Timestamp.now();

      await _firestore.runTransaction((transaction) async {
        final walletDoc = await transaction.get(walletRef);

        // Ensure wallet document exists
        if (!walletDoc.exists) {
          transaction.set(walletRef, {
            'balance': 0.0,
            'companyId': companyId,
            'createdAt': now,
          });
        }

        // Create pending transaction record
        transaction.set(txRef, {
          'date': now,
          'jobId': jobId,
          'amount': amount,
          'status': TransactionStatus.pending.displayName,
          'notes': notes ?? 'Transaction pending',
          'type': type.name,
          'transactionId': txRef.id,
          'createdAt': now,
          'processingLock': true,
          'lockExpiry': Timestamp.fromDate(
            DateTime.now().add(const Duration(minutes: 5)),
          ),
          if (bankDetails != null) 'bankDetails': bankDetails,
        });
      });

      return txRef.id;
    } catch (e) {
      throw Exception('Failed to create transaction: $e');
    }
  }

  /// Complete a pending transaction (atomic with balance update)
  Future<void> completeTransaction(
    String companyId,
    String transactionId,
    double amount,
  ) async {
    try {
      final walletRef = _firestore.collection('wallets').doc(companyId);
      final txRef = walletRef.collection('transactions').doc(transactionId);

      await _firestore.runTransaction((transaction) async {
        final walletDoc = await transaction.get(walletRef);
        final txDoc = await transaction.get(txRef);

        if (!txDoc.exists) {
          throw Exception('Transaction not found');
        }

        final txData = txDoc.data()!;
        final txStatus = txData['status']?.toString().toLowerCase();

        // Prevent duplicate completion
        if (txStatus == 'completed') {
          throw Exception('Transaction already completed');
        }

        final currentBalance = (walletDoc.data()?['balance'] ?? 0).toDouble();

        // Update wallet balance (add for credit transactions)
        transaction.update(walletRef, {
          'balance': currentBalance + amount,
          'lastUpdated': Timestamp.now(),
        });

        // Update transaction status
        transaction.update(txRef, {
          'status': TransactionStatus.completed.displayName,
          'completedAt': Timestamp.now(),
          'processingLock': false,
        });
      });
    } catch (e) {
      throw Exception('Failed to complete transaction: $e');
    }
  }

  /// Fail a pending transaction
  Future<void> failTransaction(
    String companyId,
    String transactionId, {
    String? reason,
  }) async {
    try {
      final txRef = _firestore
          .collection('wallets')
          .doc(companyId)
          .collection('transactions')
          .doc(transactionId);

      await txRef.update({
        'status': TransactionStatus.failed.displayName,
        'failedAt': Timestamp.now(),
        'failureReason': reason ?? 'Payment failed',
        'processingLock': false,
      });
    } catch (e) {
      throw Exception('Failed to update transaction: $e');
    }
  }

  /// Deduct balance atomically (for withdrawals)
  Future<void> deductBalance(
    String companyId,
    double amount,
    String transactionId,
    Map<String, dynamic>? bankDetails,
  ) async {
    try {
      final walletRef = _firestore.collection('wallets').doc(companyId);
      final txRef = walletRef.collection('transactions').doc(transactionId);
      final now = Timestamp.now();

      await _firestore.runTransaction((transaction) async {
        final walletDoc = await transaction.get(walletRef);

        if (!walletDoc.exists) {
          throw Exception('Wallet not found');
        }

        final currentBalance = (walletDoc.data()?['balance'] ?? 0).toDouble();

        // Atomic balance check
        if (amount > currentBalance) {
          throw Exception(
            'Insufficient balance. Available: ₹${currentBalance.toStringAsFixed(2)}',
          );
        }

        // Deduct balance immediately
        transaction.update(walletRef, {
          'balance': currentBalance - amount,
          'lastUpdated': now,
        });

        // Create withdrawal transaction record
        transaction.set(txRef, {
          'date': now,
          'jobId': 'WITHDRAW',
          'amount': -amount, // Negative for withdrawal
          'status': TransactionStatus.pending.displayName,
          'notes': 'Withdrawal requested',
          'type': TransactionType.debit.name,
          'transactionId': transactionId,
          'createdAt': now,
          'processingLock': true,
          'lockExpiry': Timestamp.fromDate(
            DateTime.now().add(const Duration(minutes: 5)),
          ),
          if (bankDetails != null) 'bankDetails': bankDetails,
        });
      });
    } catch (e) {
      throw Exception('Failed to process withdrawal: $e');
    }
  }

  /// Export transactions to CSV format
  Future<String> exportTransactionsToCsv(String companyId, {int limit = 1000}) async {
    try {
      final snapshot = await _firestore
          .collection('wallets')
          .doc(companyId)
          .collection('transactions')
          .orderBy('date', descending: true)
          .limit(limit)
          .get();

      if (snapshot.docs.isEmpty) {
        throw Exception('No transactions to export');
      }

      final wallet = await getWallet(companyId);

      // Build CSV content with proper headers and formatting
      final rows = <List<String>>[];

      // Header row
      rows.add(['Date', 'Job ID', 'Type', 'Amount (₹)', 'Status', 'Notes']);

      // Data rows
      for (final doc in snapshot.docs) {
        final d = doc.data();
        final date = _formatDate(d['date']);
        final jobId = (d['jobId'] ?? '-').toString();
        final type = (d['type'] ?? 'N/A').toString().toUpperCase();
        final amount = (d['amount'] ?? 0).toString();
        final status = (d['status'] ?? 'N/A').toString();
        final notes = (d['notes'] ?? '').toString();

        rows.add([date, jobId, type, amount, status, notes]);
      }

      // Convert to CSV format with proper escaping
      final csvContent = rows
          .map((r) => r.map((c) => '"${c.replaceAll('"', '""')}"').join(','))
          .join('\n');

      // Add metadata header
      final metadata = [
        '"Company ID","$companyId"',
        '"Export Date","${DateTime.now()}"',
        '"Total Transactions","${snapshot.docs.length}"',
        '"Current Balance","₹${wallet?.balance.toStringAsFixed(2) ?? '0.00'}"',
        '', // Empty line
      ].join('\n');

      return metadata + csvContent;
    } catch (e) {
      throw Exception('Failed to export transactions: $e');
    }
  }

  /// Format date for display
  String _formatDate(dynamic date) {
    try {
      if (date == null) return '-';
      if (date is Timestamp) {
        final d = date.toDate();
        return '${d.day.toString().padLeft(2, '0')}-${_monthAbbrev(d.month)}-${d.year}';
      }
      if (date is DateTime) {
        final d = date;
        return '${d.day.toString().padLeft(2, '0')}-${_monthAbbrev(d.month)}-${d.year}';
      }
      return date.toString();
    } catch (_) {
      return date.toString();
    }
  }

  /// Get month abbreviation
  String _monthAbbrev(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[(month - 1).clamp(0, 11)];
  }
}

