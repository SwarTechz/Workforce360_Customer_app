// Bank repository for bank details operations

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/wallet_models.dart';

/// Repository for bank details operations
class BankRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get bank details from company document
  Future<BankDetailsExtended?> getBankDetails(String companyId) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        if (data.containsKey('bankDetails') && data['bankDetails'] != null) {
          return BankDetailsExtended.fromMap(
            data['bankDetails'] as Map<String, dynamic>,
          );
        }
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load bank details: $e');
    }
  }

  /// Update bank details in company document
  Future<void> updateBankDetails(
    String companyId,
    BankDetailsExtended bankDetails,
  ) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).update({
        'bankDetails': bankDetails.toMap(),
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to update bank details: $e');
    }
  }

  /// Set bank details in company document (create if not exists)
  Future<void> setBankDetails(
    String companyId,
    BankDetailsExtended bankDetails,
  ) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).set({
        'bankDetails': bankDetails.toMap(),
        'updatedAt': Timestamp.now(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to set bank details: $e');
    }
  }

  /// Remove bank details from company document
  Future<void> removeBankDetails(String companyId) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).update({
        'bankDetails': FieldValue.delete(),
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to remove bank details: $e');
    }
  }

  /// Check if bank details exist
  Future<bool> hasBankDetails(String companyId) async {
    try {
      final bankDetails = await getBankDetails(companyId);
      return bankDetails != null && !bankDetails.isEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Stream bank details
  Stream<BankDetailsExtended?> streamBankDetails(String companyId) {
    return _firestore
        .collection('companies_users')
        .doc(companyId)
        .snapshots()
        .map((doc) {
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        if (data.containsKey('bankDetails') && data['bankDetails'] != null) {
          return BankDetailsExtended.fromMap(
            data['bankDetails'] as Map<String, dynamic>,
          );
        }
      }
      return null;
    });
  }

  /// Validate bank details (basic validation)
  bool validateBankDetails(BankDetailsExtended bankDetails) {
    if (bankDetails.isEmpty) return false;
    if (bankDetails.accountHolderName.length < 3) return false;
    if (bankDetails.accountNumber.length < 8) return false;
    if (bankDetails.ifscCode.length != 11) return false;
    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(bankDetails.ifscCode)) {
      return false;
    }
    return true;
  }
}

