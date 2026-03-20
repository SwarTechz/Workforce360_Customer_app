// Wallet service for business logic

import 'package:flutter/services.dart';
import '../models/wallet_models.dart';
import '../repositories/wallet_repository.dart';

/// Service for wallet-related business logic
class WalletService {
  final WalletRepository _repository;

  WalletService({WalletRepository? repository})
      : _repository = repository ?? WalletRepository();

  /// Get wallet data
  Future<Wallet?> getWallet(String companyId) async {
    return await _repository.getWallet(companyId);
  }

  /// Get wallet balance
  Future<double> getBalance(String companyId) async {
    return await _repository.getWalletBalance(companyId);
  }

  /// Stream wallet data
  Stream<Wallet?> watchWallet(String companyId) {
    return _repository.streamWallet(companyId);
  }

  /// Get transactions
  Future<List<WalletTransaction>> getTransactions(
    String companyId, {
    int limit = 50,
  }) async {
    return await _repository.getTransactions(companyId, limit: limit);
  }

  /// Stream transactions
  Stream<List<WalletTransaction>> watchTransactions(
    String companyId, {
    int limit = 50,
  }) {
    return _repository.streamTransactions(companyId, limit: limit);
  }

  /// Request add funds (creates pending transaction)
  /// Returns transaction ID for payment gateway integration
  Future<String> requestAddFunds({
    required String companyId,
    required double amount,
  }) async {
    if (amount <= 0) {
      throw Exception('Amount must be greater than zero');
    }

    final transactionId = await _repository.createPendingTransaction(
      companyId: companyId,
      jobId: 'ADD_FUNDS',
      amount: amount,
      type: TransactionType.credit,
      notes: 'Fund addition requested - awaiting payment gateway confirmation',
    );

    return transactionId;
  }

  /// Complete add funds transaction (called after payment success)
  Future<void> completeAddFunds({
    required String companyId,
    required String transactionId,
    required double amount,
  }) async {
    await _repository.completeTransaction(companyId, transactionId, amount);
  }

  /// Fail add funds transaction (called after payment failure)
  Future<void> failAddFunds({
    required String companyId,
    required String transactionId,
    String? reason,
  }) async {
    await _repository.failTransaction(
      companyId,
      transactionId,
      reason: reason ?? 'Payment failed',
    );
  }

  /// Request withdrawal
  Future<String> requestWithdrawal({
    required String companyId,
    required double amount,
    required BankDetailsExtended bankDetails,
  }) async {
    if (amount <= 0) {
      throw Exception('Amount must be greater than zero');
    }

    if (bankDetails.isEmpty) {
      throw Exception('Bank details are required for withdrawal');
    }

    // Check balance first
    final currentBalance = await getBalance(companyId);
    if (amount > currentBalance) {
      throw Exception(
        'Insufficient balance. Available: ₹${currentBalance.toStringAsFixed(2)}',
      );
    }

    // Generate transaction ID
    final transactionId = DateTime.now().millisecondsSinceEpoch.toString();

    // Deduct balance atomically
    await _repository.deductBalance(
      companyId,
      amount,
      transactionId,
      {
        'bankName': bankDetails.bankName,
        'accountNumber': bankDetails.accountNumber,
        'ifscCode': bankDetails.ifscCode,
        'accountHolderName': bankDetails.accountHolderName,
        if (bankDetails.upiId != null) 'upiId': bankDetails.upiId,
      },
    );

    return transactionId;
  }

  /// Complete withdrawal (called after bank transfer confirmation)
  Future<void> completeWithdrawal({
    required String companyId,
    required String transactionId,
  }) async {
    final transaction = await _repository.getTransaction(companyId, transactionId);
    if (transaction == null) {
      throw Exception('Transaction not found');
    }

    await _repository.completeTransaction(
      companyId,
      transactionId,
      transaction.amount, // Already negative, so no change to balance
    );
  }

  /// Fail withdrawal (refund to wallet)
  Future<void> failWithdrawal({
    required String companyId,
    required String transactionId,
    String? reason,
  }) async {
    final transaction = await _repository.getTransaction(companyId, transactionId);
    if (transaction == null) {
      throw Exception('Transaction not found');
    }

    // Refund the amount back to wallet
    final wallet = await _repository.getWallet(companyId);
    if (wallet != null) {
      await _repository.updateWalletBalance(
        companyId,
        wallet.balance + transaction.amount.abs(),
      );
    }

    // Mark transaction as failed
    await _repository.failTransaction(
      companyId,
      transactionId,
      reason: reason ?? 'Withdrawal failed',
    );
  }

  /// Export transactions to CSV and copy to clipboard
  Future<String> exportTransactionsToCsv({
    required String companyId,
    int limit = 1000,
  }) async {
    final csvContent = await _repository.exportTransactionsToCsv(
      companyId,
      limit: limit,
    );

    // Copy to clipboard
    await Clipboard.setData(ClipboardData(text: csvContent));

    return csvContent;
  }

  /// Validate transaction amount
  bool isValidAmount(String amountText) {
    final value = double.tryParse(amountText.replaceAll(',', ''));
    return value != null && value > 0;
  }

  /// Parse amount from text
  double? parseAmount(String amountText) {
    return double.tryParse(amountText.replaceAll(',', ''));
  }

  /// Format currency for display
  String formatCurrency(double amount, {bool showSymbol = true}) {
    final formatted = amount.toStringAsFixed(2);
    return showSymbol ? '₹$formatted' : formatted;
  }

  /// Get masked account number
  String maskAccountNumber(String accountNumber) {
    if (accountNumber.isEmpty) return '';
    final cleaned = accountNumber.replaceAll(RegExp(r"\s+"), '');
    if (cleaned.length <= 4) return cleaned;
    return '****${cleaned.substring(cleaned.length - 4)}';
  }

  /// Format date for display
  String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}-${_getMonthAbbrev(date.month)}-${date.year}';
  }

  String _getMonthAbbrev(int month) {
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

  /// Get transaction count by status
  Future<Map<TransactionStatus, int>> getTransactionCountByStatus(
    String companyId,
  ) async {
    final transactions = await getTransactions(companyId, limit: 1000);
    final counts = <TransactionStatus, int>{
      TransactionStatus.pending: 0,
      TransactionStatus.completed: 0,
      TransactionStatus.failed: 0,
    };

    for (final transaction in transactions) {
      counts[transaction.status] = (counts[transaction.status] ?? 0) + 1;
    }

    return counts;
  }

  /// Get total credited amount
  Future<double> getTotalCredits(String companyId) async {
    final transactions = await getTransactions(companyId, limit: 1000);
    return transactions
        .where((t) => t.type == TransactionType.credit && t.status == TransactionStatus.completed)
        .fold<double>(0.0, (sum, t) => sum + t.absoluteAmount);
  }

  /// Get total debited amount
  Future<double> getTotalDebits(String companyId) async {
    final transactions = await getTransactions(companyId, limit: 1000);
    return transactions
        .where((t) => t.type == TransactionType.debit && t.status == TransactionStatus.completed)
        .fold<double>(0.0, (sum, t) => sum + t.absoluteAmount);
  }
}

