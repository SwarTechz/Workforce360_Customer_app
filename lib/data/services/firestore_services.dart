// services/firestore_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final _firestore = FirebaseFirestore.instance;

  Future<bool> checkUserExists(String uid) async {
    final doc = await _firestore.collection("users").doc(uid).get();
    return doc.exists;
  }

  Future<void> saveRegistration(String uid, Map<String, dynamic> data) async {
    await _firestore.collection("registrations").doc(uid).set(data);
  }

  Future<void> saveUser(String uid, Map<String, dynamic> data) async {
    await _firestore.collection("users").doc(uid).set(data);
  }

  Future<List<String>> getDropdownItems(String collectionName) async {
    try {
      final snapshot = await _firestore.collection(collectionName).get();
      return snapshot.docs.map((doc) => doc["name"].toString()).toList();
    } catch (e) {
      throw Exception("Failed to load $collectionName: $e");
    }
  }

  Future<Map<String, dynamic>> fetchSkillData() async {
    try {
      final snapshot = await _firestore.collection('skillCategories').get();

      final skillData = snapshot.docs.map((doc) => doc.data()).toList().cast<Map<String, dynamic>>();

      // Extract all skill category names
      final allSkillCategories = skillData
          .expand((industry) => (industry['skillCategories'] as List))
          .map((e) => e['name'].toString())
          .toList();

      return {
        'skillData': skillData,
        'allSkillCategories': allSkillCategories,
      };
    } catch (e) {
      throw Exception("Error fetching skill data: $e");
    }
  }

  Future<void> addSkillToProfile(String userId, Map<String, dynamic> newSkill, List<dynamic> currentSkills) async {
    try {
      // Check if skill already exists (avoid duplicates)
      bool skillExists = currentSkills.any((s) =>
      s['category'] == newSkill['category'] &&
          s['industryType'] == newSkill['industryType']
      );

      if (skillExists) {
        throw Exception('This skill category is already added');
      }

      // Add the new skill to the array
      currentSkills.add(newSkill);

      // Update the user document in Firestore with the new skills array
      await _firestore
          .collection('users')
          .doc(userId)
          .update({'skills': currentSkills});
    } catch (e) {
      throw Exception('Failed to add skill: $e');
    }
  }

  Future<void> updateUserCertificates(String userId, List<String> newUrls, Map<String, dynamic>? userData) async {
    try {
      // Get existing certificate URLs
      List<String> existingUrls = [];

      if (userData?['certificateUrls'] != null) {
        existingUrls = List<String>.from(userData!['certificateUrls']);
      } else if (userData?['certificateUrl'] != null) {
        // Handle single certificate URL (legacy)
        existingUrls.add(userData!['certificateUrl']);
      }

      // Combine existing and new URLs
      existingUrls.addAll(newUrls);

      // Update user document in Firestore collection
      await _firestore
          .collection('users')
          .doc(userId)
          .update({'certificateUrls': existingUrls});
    } catch (e) {
      throw Exception('Failed to update user certificates: $e');
    }
  }

  Future<void> deleteSkillFromProfile(String userId, Map<String, dynamic> skill, List<dynamic> currentSkills) async {
    try {
      // Remove the specific skill from the array
      currentSkills.removeWhere((s) =>
      s['category'] == skill['category'] &&
          s['industryType'] == skill['industryType']
      );

      // Update the user document in Firestore with the new skills array
      await _firestore
          .collection('users')
          .doc(userId)
          .update({'skills': currentSkills});
    } catch (e) {
      throw Exception('Failed to delete skill: $e');
    }
  }

  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      return doc.exists ? doc.data() : null;
    } catch (e) {
      throw Exception('Failed to load user profile: $e');
    }
  }

  Future<Map<String, dynamic>?> getCompanyProfile(String companyId) async {
    try {
      final doc = await _firestore.collection('companies_users').doc(companyId).get();
      return doc.exists ? doc.data() : null;
    } catch (e) {
      throw Exception('Failed to load company profile: $e');
    }
  }
}
