import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/profile_models.dart';
import '../models/registration_model.dart';
import '../models/block_record_model.dart' as block_model;

/// Repository for profile-related data operations
class ProfileRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get company profile data
  Future<CompanyRegistration?> getCompanyProfile(String companyId) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (doc.exists) {
        return CompanyRegistration.fromMap(doc.data()!);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load company profile: $e');
    }
  }

  /// Get raw company data (for fields not in model)
  Future<Map<String, dynamic>?> getCompanyRawData(String companyId) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      throw Exception('Failed to load company data: $e');
    }
  }

  /// Get bank details from company document
  BankDetails? getBankDetails(Map<String, dynamic>? rawData) {
    if (rawData == null || !rawData.containsKey('bankDetails')) {
      return null;
    }

    final bankData = rawData['bankDetails'] as Map<String, dynamic>?;
    if (bankData == null || bankData.isEmpty) {
      return null;
    }

    return BankDetails.fromMap(bankData);
  }

  /// Get account status from company document
  block_model.AccountStatus getAccountStatus(Map<String, dynamic>? rawData) {
    if (rawData == null) {
      return block_model.AccountStatus.active;
    }

    final statusString = rawData['status'] ?? 'active';
    return block_model.AccountStatus.fromString(statusString);
  }

  /// Get profile statistics (ratings and cancellations)
  Future<ProfileStats> getProfileStats(String companyId) async {
    try {
      // Query completed jobs where this company was assigned
      final completedJobsSnapshot = await _firestore
          .collection('jobs')
          .where('assignedCompanyId', isEqualTo: companyId)
          .where('status', isEqualTo: 'completed')
          .get();

      // Query rejected/cancelled jobs
      final cancelledJobsSnapshot = await _firestore
          .collection('jobs')
          .where('assignedCompanyId', isEqualTo: companyId)
          .where('status', whereIn: ['cancelled_by_company', 'rejected_by_worker'])
          .get();

      // Calculate total jobs
      final totalJobs = completedJobsSnapshot.docs.length +
          cancelledJobsSnapshot.docs.length;

      if (totalJobs == 0) {
        return ProfileStats.empty();
      }

      // Calculate average rating from completed jobs
      double totalRating = 0.0;
      int ratedJobsCount = 0;

      for (var doc in completedJobsSnapshot.docs) {
        final data = doc.data();
        if (data.containsKey('companyRating') &&
            data['companyRating'] != null) {
          totalRating += (data['companyRating'] as num).toDouble();
          ratedJobsCount++;
        }
      }

      final avgRating = ratedJobsCount > 0 ? totalRating / ratedJobsCount : 0.0;
      final cancellationRate =
          (cancelledJobsSnapshot.docs.length / totalJobs) * 100;

      return ProfileStats(
        averageRating: avgRating,
        totalRatings: ratedJobsCount,
        cancellationRate: cancellationRate,
        totalJobs: totalJobs,
        cancelledJobs: cancelledJobsSnapshot.docs.length,
      );
    } catch (e) {
      throw Exception('Failed to load profile stats: $e');
    }
  }

  /// Update company address
  Future<void> updateAddress({
    required String companyId,
    required String address,
    required String city,
    required String state,
  }) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).update({
        'address': address,
        'city': city,
        'state': state,
      });
    } catch (e) {
      throw Exception('Failed to update address: $e');
    }
  }

  /// Update contact person details
  Future<void> updateContactDetails({
    required String companyId,
    required String name,
    required String phone,
    String countryCode = '+91',
  }) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).update({
        'contactPersonName': name,
        'phone': phone,
        'countryCode': countryCode,
      });
    } catch (e) {
      throw Exception('Failed to update contact details: $e');
    }
  }

  /// Update logo URL
  Future<void> updateLogoUrl({
    required String companyId,
    required String logoUrl,
  }) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).update({
        'logoUrl': logoUrl,
      });
    } catch (e) {
      throw Exception('Failed to update logo: $e');
    }
  }

  /// Add document URL to a specific field
  Future<void> addDocumentUrl({
    required String companyId,
    required String field,
    required String url,
  }) async {
    try {
      await _firestore.collection('companies_users').doc(companyId).update({
        field: FieldValue.arrayUnion([url])
      });
    } catch (e) {
      throw Exception('Failed to add document URL: $e');
    }
  }

  /// Add or update address in addresses list
  Future<void> addOrUpdateAddress({
    required String companyId,
    required Map<String, dynamic> addressData,
    int? index,
  }) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (!doc.exists) {
        throw Exception('Company not found');
      }

      final data = doc.data()!;
      final addresses = List<Map<String, dynamic>>.from(data['addresses'] ?? []);

      if (index != null && index >= 0 && index < addresses.length) {
        // Update existing address
        addresses[index] = addressData;
      } else {
        // Add new address
        addresses.add(addressData);
      }

      await _firestore.collection('companies_users').doc(companyId).update({
        'addresses': addresses,
      });
    } catch (e) {
      throw Exception('Failed to save address: $e');
    }
  }

  /// Delete address from addresses list
  Future<void> deleteAddress({
    required String companyId,
    required int index,
  }) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (!doc.exists) {
        throw Exception('Company not found');
      }

      final data = doc.data()!;
      final addresses = List<Map<String, dynamic>>.from(data['addresses'] ?? []);

      if (index >= 0 && index < addresses.length) {
        addresses.removeAt(index);
        await _firestore.collection('companies_users').doc(companyId).update({
          'addresses': addresses,
        });
      } else {
        throw Exception('Invalid address index');
      }
    } catch (e) {
      throw Exception('Failed to delete address: $e');
    }
  }

  /// Update registered phone number
  Future<void> updateRegisteredPhoneNumber({
    required String companyId,
    required String registeredPhoneNumber,
  }) async {
    try {
      await _firestore
          .collection('companies_users')
          .doc(companyId)
          .update({
            'registeredPhoneNumber': registeredPhoneNumber,
          });
    } catch (e) {
      throw Exception('Failed to update registered phone number: $e');
    }
  }
}
