// Wallet Cubit
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/wallet_models.dart';
import '../../../data/services/wallet_service.dart';
import '../../../data/services/bank_service.dart';
import 'wallet_state.dart';

class WalletCubit extends Cubit<WalletState> {
  final WalletService _walletService;
  final BankService _bankService;
  final String companyId;

  WalletCubit({
    required this.companyId,
    WalletService? walletService,
    BankService? bankService,
  })  : _walletService = walletService ?? WalletService(),
        _bankService = bankService ?? BankService(),
        super(WalletInitial());

  /// Load wallet data
  Future<void> loadWallet() async {
    try {
      emit(WalletLoading());

      // Load wallet and bank details in parallel
      final results = await Future.wait([
        _walletService.getWallet(companyId),
        _bankService.getBankDetails(companyId),
        _walletService.getTransactions(companyId, limit: 10),
      ]);

      final wallet = results[0] as Wallet?;
      final bankDetails = results[1] as BankDetailsExtended?;
      final transactions = results[2] as List<WalletTransaction>;

      if (wallet == null) {
        emit(const WalletError('Wallet not found'));
        return;
      }

      emit(WalletLoaded(
        wallet: wallet,
        bankDetails: bankDetails,
        recentTransactions: transactions,
      ));
    } catch (e) {
      emit(WalletError('Failed to load wallet: ${e.toString()}'));
    }
  }

  /// Refresh wallet data
  Future<void> refresh() async {
    await loadWallet();
  }

  /// Request add funds
  Future<void> requestAddFunds(double amount) async {
    try {
      emit(const WalletTransactionInProgress(
        message: 'Initiating fund addition...',
      ));

      final transactionId = await _walletService.requestAddFunds(
        companyId: companyId,
        amount: amount,
      );

      // In a real app, you would integrate with a payment gateway here
      // For now, we'll simulate success after a delay
      await Future.delayed(const Duration(seconds: 2));

      // Complete the transaction
      await _walletService.completeAddFunds(
        companyId: companyId,
        transactionId: transactionId,
        amount: amount,
      );

      // Reload wallet to show updated balance
      await loadWallet();

      final currentState = state;
      if (currentState is WalletLoaded) {
        emit(WalletTransactionSuccess(
          message: 'Successfully added ₹${amount.toStringAsFixed(2)}',
          updatedWallet: currentState.wallet,
        ));

        // Return to loaded state after showing success
        await Future.delayed(const Duration(milliseconds: 500));
        emit(currentState);
      }
    } catch (e) {
      emit(WalletError('Failed to add funds: ${e.toString()}'));
      // Return to previous state
      await loadWallet();
    }
  }

  /// Request withdrawal
  Future<void> requestWithdrawal(double amount) async {
    try {
      final currentState = state;
      if (currentState is! WalletLoaded) {
        emit(const WalletError('Wallet data not loaded'));
        return;
      }

      if (currentState.bankDetails == null || currentState.bankDetails!.isEmpty) {
        emit(const WalletError('Please add bank details before withdrawal'));
        // Return to loaded state
        await Future.delayed(const Duration(seconds: 2));
        emit(currentState);
        return;
      }

      emit(const WalletTransactionInProgress(
        message: 'Processing withdrawal...',
      ));

      final transactionId = await _walletService.requestWithdrawal(
        companyId: companyId,
        amount: amount,
        bankDetails: currentState.bankDetails!,
      );

      // In a real app, you would initiate bank transfer here
      // For now, we'll simulate success after a delay
      await Future.delayed(const Duration(seconds: 2));

      // Complete the withdrawal
      await _walletService.completeWithdrawal(
        companyId: companyId,
        transactionId: transactionId,
      );

      // Reload wallet to show updated balance
      await loadWallet();

      final newState = state;
      if (newState is WalletLoaded) {
        emit(WalletTransactionSuccess(
          message: 'Withdrawal of ₹${amount.toStringAsFixed(2)} initiated',
          updatedWallet: newState.wallet,
        ));

        // Return to loaded state after showing success
        await Future.delayed(const Duration(milliseconds: 500));
        emit(newState);
      }
    } catch (e) {
      emit(WalletError('Failed to withdraw: ${e.toString()}'));
      // Return to previous state
      await loadWallet();
    }
  }

  /// Update bank details
  Future<void> updateBankDetails(BankDetailsExtended bankDetails) async {
    try {
      emit(WalletBankUpdateInProgress());

      await _bankService.updateBankDetails(companyId, bankDetails);

      emit(WalletBankUpdateSuccess(
        message: 'Bank details updated successfully',
        bankDetails: bankDetails,
      ));

      // Reload wallet to show updated bank details
      await Future.delayed(const Duration(milliseconds: 500));
      await loadWallet();
    } catch (e) {
      emit(WalletError('Failed to update bank details: ${e.toString()}'));
      // Return to previous state
      await loadWallet();
    }
  }

  /// Add bank details
  Future<void> addBankDetails(BankDetailsExtended bankDetails) async {
    try {
      emit(WalletBankUpdateInProgress());

      await _bankService.setBankDetails(companyId, bankDetails);

      emit(WalletBankUpdateSuccess(
        message: 'Bank details added successfully',
        bankDetails: bankDetails,
      ));

      // Reload wallet to show updated bank details
      await Future.delayed(const Duration(milliseconds: 500));
      await loadWallet();
    } catch (e) {
      emit(WalletError('Failed to add bank details: ${e.toString()}'));
      // Return to previous state
      await loadWallet();
    }
  }

  /// Remove bank details
  Future<void> removeBankDetails() async {
    try {
      emit(WalletBankUpdateInProgress());

      await _bankService.removeBankDetails(companyId);

      // Reload wallet
      await loadWallet();
    } catch (e) {
      emit(WalletError('Failed to remove bank details: ${e.toString()}'));
      // Return to previous state
      await loadWallet();
    }
  }

  /// Export transactions
  Future<void> exportTransactions() async {
    try {
      await _walletService.exportTransactionsToCsv(companyId: companyId);

      final currentState = state;
      if (currentState is WalletLoaded) {
        // Could emit a success message state here if needed
        // For now, just show it via the UI layer
      }
    } catch (e) {
      emit(WalletError('Failed to export transactions: ${e.toString()}'));
      // Return to previous state
      await loadWallet();
    }
  }

  /// Load more transactions
  Future<void> loadMoreTransactions({int limit = 50}) async {
    try {
      final currentState = state;
      if (currentState is! WalletLoaded) return;

      final transactions = await _walletService.getTransactions(
        companyId,
        limit: limit,
      );

      emit(currentState.copyWith(recentTransactions: transactions));
    } catch (e) {
      // Silently fail, keep current state
      print('Failed to load more transactions: $e');
    }
  }
}

