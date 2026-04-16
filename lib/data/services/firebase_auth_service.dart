// data/services/auth_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Store verification IDs per phone number
  final Map<String, String> _verificationIds = {};

  Future<void> sendOtp(String phoneNumber) async {
    final formattedPhone = "+91${phoneNumber.trim()}";
    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: formattedPhone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        await _firebaseAuth.signInWithCredential(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        if (e.code == 'invalid-phone-number' ||
            (e.message != null &&
                e.message!.contains(
                  'We have blocked all requests from this device due to unusual activity. Try again later.',
                )) ||
            (e.message != null &&
                e.message!.contains('TOO_MANY_ATTEMPTS_TRY_LATER')) ||
            (e.message != null && e.message!.contains('not authorized')) ||
            (e.message != null && e.message!.contains('not send')) ||
            (e.message != null &&
                e.message!.contains('This phone number is not allowed'))) {
          throw Exception(
            'Test number not registered in Firebase Console. Please add +91${phoneNumber.trim()} as a test number in Firebase Authentication > Sign-in method > Phone > Phone numbers for testing.',
          );
        }
        throw Exception(e.message ?? 'OTP send failed');
      },
      codeSent: (String verificationId, int? resendToken) {
        _verificationIds[formattedPhone] = verificationId;
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationIds[formattedPhone] = verificationId;
      },
    );
  }

  Future<String?> verifyOtp(String phoneNumber, String otp) async {
    final formattedPhone = "+91${phoneNumber.trim()}";
    final verificationId = _verificationIds[formattedPhone];
    if (verificationId == null) throw Exception("OTP not sent");

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otp,
      );
      final userCredential = await _firebaseAuth.signInWithCredential(credential);
      return userCredential.user?.uid;
    } on FirebaseAuthException catch (e) {
      // Handle Firebase-specific OTP verification errors
      print('🔥 Firebase Auth Exception - Code: ${e.code}, Message: ${e.message}');
      if (e.code == 'invalid-verification-code') {
        throw Exception('Invalid OTP verification code');
      } else if (e.code == 'session-expired') {
        throw Exception('OTP session expired');
      } else if (e.code == 'too-many-requests') {
        throw Exception('Too many incorrect attempts. Please try again later.');
      } else {
        throw Exception(e.message ?? 'OTP verification failed');
      }
    } catch (e) {
      print('❌ OTP Verification Exception: $e');
      throw Exception(e.toString());
    }
  }

  Future<bool> userProfileExists(String userId) async {
    // Check in users collection
    final userDoc = await _firestore.collection("users").doc(userId).get();
    if (userDoc.exists) return true;

    // Also check in companies_users collection
    final companyQuery = await _firestore
        .collection("companies_users")
        .where("userId", isEqualTo: userId)
        .limit(1)
        .get();

    return companyQuery.docs.isNotEmpty;
  }

  Future<void> logout() async {
    await _firebaseAuth.signOut();
  }

  User? get currentUser => _firebaseAuth.currentUser;

  Future<void> registerUser(String userId, Map<String, dynamic> data) async {
    await _firestore.collection("users").doc(userId).set(data);
  }

  Future<Map<String, dynamic>?> getUserData(String userId) async {
    final doc = await _firestore.collection("users").doc(userId).get();
    return doc.exists ? doc.data() : null;
  }

  Future<void> updateUserData(String userId, Map<String, dynamic> data) async {
    await _firestore.collection("users").doc(userId).update(data);
  }

  // NEW: Specific methods for proper BLoC operations
  Future<void> updateSkillCategories(String userId, List<String> skillCategories) async {
    // Get tier for the first skill and update both fields atomically
    String? newTier;
    if (skillCategories.isNotEmpty) {
      final skillDoc = await _firestore
          .collection('skillCategories')
          .where('name', isEqualTo: skillCategories.first)
          .limit(1)
          .get();
      if (skillDoc.docs.isNotEmpty) {
        newTier = skillDoc.docs.first.data()['tier'] as String?;
      }
    }

    await _firestore.collection('users').doc(userId).update({
      'skillCategories': skillCategories,
      'tier': newTier ?? 'Tier 1',
    });
  }

  Future<void> updateWage(String userId, String wage) async {
    await _firestore.collection('users').doc(userId).update({
      'wage': wage,
    });
  }

  Future<void> updateProfilePicture(String userId, String profilePicUrl) async {
    await _firestore.collection('users').doc(userId).update({
      'profilePicUrl': profilePicUrl,
    });
  }
}
