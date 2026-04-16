// Wallet State
import 'package:equatable/equatable.dart';
import '../../../data/models/wallet_models.dart';

abstract class WalletState extends Equatable {
  const WalletState();

  @override
  List<Object?> get props => [];
}

/// Initial state
class WalletInitial extends WalletState {}

/// Loading state
class WalletLoading extends WalletState {}

/// Loaded state with wallet data
class WalletLoaded extends WalletState {
  final Wallet wallet;
  final BankDetailsExtended? bankDetails;
  final List<WalletTransaction> recentTransactions;

  const WalletLoaded({
    required this.wallet,
    this.bankDetails,
    this.recentTransactions = const [],
  });

  @override
  List<Object?> get props => [wallet, bankDetails, recentTransactions];

  WalletLoaded copyWith({
    Wallet? wallet,
    BankDetailsExtended? bankDetails,
    List<WalletTransaction>? recentTransactions,
  }) {
    return WalletLoaded(
      wallet: wallet ?? this.wallet,
      bankDetails: bankDetails ?? this.bankDetails,
      recentTransactions: recentTransactions ?? this.recentTransactions,
    );
  }
}

/// Transaction in progress
class WalletTransactionInProgress extends WalletState {
  final String message;

  const WalletTransactionInProgress({this.message = 'Processing transaction...'});

  @override
  List<Object?> get props => [message];
}

/// Transaction success
class WalletTransactionSuccess extends WalletState {
  final String message;
  final Wallet updatedWallet;

  const WalletTransactionSuccess({
    required this.message,
    required this.updatedWallet,
  });

  @override
  List<Object?> get props => [message, updatedWallet];
}

/// Bank details update in progress
class WalletBankUpdateInProgress extends WalletState {}

/// Bank details updated
class WalletBankUpdateSuccess extends WalletState {
  final String message;
  final BankDetailsExtended bankDetails;

  const WalletBankUpdateSuccess({
    required this.message,
    required this.bankDetails,
  });

  @override
  List<Object?> get props => [message, bankDetails];
}

/// Error state
class WalletError extends WalletState {
  final String message;

  const WalletError(this.message);

  @override
  List<Object?> get props => [message];
}

