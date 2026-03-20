// repositories/registration_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/registration_model.dart';

class RegistrationRepository {
  final FirebaseFirestore _firestore;

  RegistrationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Generate sequential company ID (C001, C002, etc.)
  /// Uses Firestore transaction to prevent race conditions
  Future<String> generateCompanyId() async {
    try {
      // Use a counter document to ensure sequential IDs
      final counterRef = _firestore.collection('counters').doc('companyId');

      return await _firestore.runTransaction<String>((transaction) async {
        final counterDoc = await transaction.get(counterRef);

        int newCount;
        if (!counterDoc.exists) {
          // First company registration
          newCount = 1;
          transaction.set(counterRef, {'count': newCount});
        } else {
          // Increment counter
          final currentCount = counterDoc.data()?['count'] ?? 0;
          newCount = currentCount + 1;
          transaction.update(counterRef, {'count': newCount});
        }

        return 'C${newCount.toString().padLeft(3, '0')}';
      });
    } catch (e) {
      throw Exception("Error generating company ID: $e");
    }
  }

  /// Save company registration to Firestore
  Future<void> saveCompanyRegistration(CompanyRegistration registration) async {
    try {
      await _firestore
          .collection("companies_users")
          .doc(registration.companyId)
          .set(registration.toMap());
    } catch (e) {
      throw Exception("Error saving company registration: $e");
    }
  }

  /// Get company registration by ID
  Future<CompanyRegistration?> getCompanyRegistration(String companyId) async {
    try {
      final doc = await _firestore
          .collection("companies_users")
          .doc(companyId)
          .get();

      if (!doc.exists) return null;
      return CompanyRegistration.fromSnapshot(doc);
    } catch (e) {
      throw Exception("Error fetching company registration: $e");
    }
  }

  /// Get all registrations for a specific user
  Future<List<CompanyRegistration>> getUserRegistrations(String userId) async {
    try {
      final snapshot = await _firestore
          .collection("companies_users")
          .where("userId", isEqualTo: userId)
          .get();

      return snapshot.docs
          .map((doc) => CompanyRegistration.fromSnapshot(doc))
          .toList();
    } catch (e) {
      throw Exception("Error fetching user registrations: $e");
    }
  }


  /// Check if company name already exists
  Future<bool> isCompanyNameExists(String companyName) async {
    try {
      final snapshot = await _firestore
          .collection("companies_users")
          .where("companyName", isEqualTo: companyName)
          .get();

      return snapshot.docs.isNotEmpty;
    } catch (e) {
      throw Exception("Error checking company name: $e");
    }
  }
}

