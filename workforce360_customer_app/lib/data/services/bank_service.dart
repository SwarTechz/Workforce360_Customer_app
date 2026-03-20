// Bank service for bank details business logic

import '../models/wallet_models.dart';
import '../repositories/bank_repository.dart';

/// Service for bank details business logic
class BankService {
  final BankRepository _repository;

  BankService({BankRepository? repository})
      : _repository = repository ?? BankRepository();

  /// Get bank details
  Future<BankDetailsExtended?> getBankDetails(String companyId) async {
    return await _repository.getBankDetails(companyId);
  }

  /// Update bank details
  Future<void> updateBankDetails(
    String companyId,
    BankDetailsExtended bankDetails,
  ) async {
    // Validate before updating
    if (!validateBankDetails(bankDetails)) {
      throw Exception('Invalid bank details');
    }

    await _repository.updateBankDetails(companyId, bankDetails);
  }

  /// Set bank details (create if not exists)
  Future<void> setBankDetails(
    String companyId,
    BankDetailsExtended bankDetails,
  ) async {
    // Validate before setting
    if (!validateBankDetails(bankDetails)) {
      throw Exception('Invalid bank details');
    }

    await _repository.setBankDetails(companyId, bankDetails);
  }

  /// Remove bank details
  Future<void> removeBankDetails(String companyId) async {
    await _repository.removeBankDetails(companyId);
  }

  /// Check if bank details exist and are valid
  Future<bool> hasBankDetails(String companyId) async {
    return await _repository.hasBankDetails(companyId);
  }

  /// Stream bank details
  Stream<BankDetailsExtended?> watchBankDetails(String companyId) {
    return _repository.streamBankDetails(companyId);
  }

  /// Validate bank details
  bool validateBankDetails(BankDetailsExtended bankDetails) {
    return _repository.validateBankDetails(bankDetails);
  }

  /// Validate account holder name
  String? validateAccountHolderName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return 'Account holder name is required';
    }
    if (name.trim().length < 3) {
      return 'Account holder name must be at least 3 characters';
    }
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(name)) {
      return 'Account holder name can only contain letters and spaces';
    }
    return null;
  }

  /// Validate account number
  String? validateAccountNumber(String? accountNumber) {
    if (accountNumber == null || accountNumber.trim().isEmpty) {
      return 'Account number is required';
    }
    final cleaned = accountNumber.replaceAll(RegExp(r"\s+"), '');
    if (cleaned.length < 8 || cleaned.length > 18) {
      return 'Account number must be between 8 and 18 digits';
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(cleaned)) {
      return 'Account number must contain only digits';
    }
    return null;
  }

  /// Validate bank name
  String? validateBankName(String? bankName) {
    if (bankName == null || bankName.trim().isEmpty) {
      return 'Bank name is required';
    }
    if (bankName.trim().length < 3) {
      return 'Bank name must be at least 3 characters';
    }
    return null;
  }

  /// Validate IFSC code
  String? validateIfscCode(String? ifscCode) {
    if (ifscCode == null || ifscCode.trim().isEmpty) {
      return 'IFSC code is required';
    }
    final cleaned = ifscCode.trim().toUpperCase();
    if (cleaned.length != 11) {
      return 'IFSC code must be exactly 11 characters';
    }
    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(cleaned)) {
      return 'Invalid IFSC code format (e.g., SBIN0001234)';
    }
    return null;
  }

  /// Validate UPI ID (optional)
  String? validateUpiId(String? upiId) {
    if (upiId == null || upiId.trim().isEmpty) {
      return null; // UPI is optional
    }
    if (!RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$').hasMatch(upiId)) {
      return 'Invalid UPI ID format (e.g., user@bank)';
    }
    return null;
  }

  /// Get masked account number for display
  String getMaskedAccountNumber(String accountNumber) {
    if (accountNumber.isEmpty) return '';
    final cleaned = accountNumber.replaceAll(RegExp(r"\s+"), '');
    if (cleaned.length <= 4) return cleaned;
    return '****${cleaned.substring(cleaned.length - 4)}';
  }

  /// Format IFSC code (uppercase)
  String formatIfscCode(String ifscCode) {
    return ifscCode.trim().toUpperCase();
  }

  /// Get bank display string
  String getBankDisplayString(BankDetailsExtended bankDetails) {
    return bankDetails.getDisplayString();
  }

  /// Create bank details from form data
  BankDetailsExtended createBankDetails({
    required String accountHolderName,
    required String accountNumber,
    required String bankName,
    required String ifscCode,
    String? upiId,
  }) {
    return BankDetailsExtended(
      accountHolderName: accountHolderName.trim(),
      accountNumber: accountNumber.replaceAll(RegExp(r"\s+"), ''),
      bankName: bankName.trim(),
      ifscCode: formatIfscCode(ifscCode),
      upiId: upiId?.trim().isEmpty ?? true ? null : upiId!.trim(),
    );
  }

  /// Validate all fields at once
  Map<String, String?> validateAllFields({
    String? accountHolderName,
    String? accountNumber,
    String? bankName,
    String? ifscCode,
    String? upiId,
  }) {
    return {
      'accountHolderName': validateAccountHolderName(accountHolderName),
      'accountNumber': validateAccountNumber(accountNumber),
      'bankName': validateBankName(bankName),
      'ifscCode': validateIfscCode(ifscCode),
      'upiId': validateUpiId(upiId),
    };
  }

  /// Check if form is valid
  bool isFormValid({
    String? accountHolderName,
    String? accountNumber,
    String? bankName,
    String? ifscCode,
    String? upiId,
  }) {
    final errors = validateAllFields(
      accountHolderName: accountHolderName,
      accountNumber: accountNumber,
      bankName: bankName,
      ifscCode: ifscCode,
      upiId: upiId,
    );

    return errors['accountHolderName'] == null &&
        errors['accountNumber'] == null &&
        errors['bankName'] == null &&
        errors['ifscCode'] == null &&
        errors['upiId'] == null;
  }
}

