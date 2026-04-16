// data/repositories/auth_repository.dart

import 'package:firebase_auth/firebase_auth.dart';

import '../services/firebase_auth_service.dart';



class AuthRepository {
  final AuthService _authService;
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  AuthRepository(this._authService);

  User? get currentUser => _authService.currentUser;
  Future<void> sendOtp(String phoneNumber) async {
    await _authService.sendOtp(phoneNumber);
  }
  Future<User?> fetchFirebaseUser(String uid) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user != null && user.uid == uid) {
        // Optionally, reload to ensure the user is still valid
        await user.reload();
        return _firebaseAuth.currentUser;
      }
      return null;
    } catch (e) {
      return null;
    }
  }
  Future<String?> verifyOtp(String phoneNumber, String otp) async {
    return await _authService.verifyOtp(phoneNumber, otp);
  }

  Future<bool> needsRegistration(String userId) async {
    final exists = await _authService.userProfileExists(userId);
    return !exists; // if profile does not exist → needs registration
  }

  void logout() {
    _authService.logout();
  }

  String? get currentUserId => _authService.currentUser?.uid;
  // data/repositories/auth_repository.dart
  Future<void> registerUser(String userId, Map<String, dynamic> data) async {
    await _authService.registerUser(userId, data);
  }

  Future<Map<String, dynamic>?> getUserData(String userId) async {
    return await _authService.getUserData(userId);
  }

  Future<void> updateUserData(String userId, Map<String, dynamic> data) async {
    await _authService.updateUserData(userId, data);
  }

  // NEW: Specific methods for proper BLoC operations
  Future<void> updateSkillCategories(String userId, List<String> skillCategories) async {
    await _authService.updateSkillCategories(userId, skillCategories);
  }

  Future<void> updateWage(String userId, String wage) async {
    await _authService.updateWage(userId, wage);
  }

  Future<void> updateProfilePicture(String userId, String profilePicUrl) async {
    await _authService.updateProfilePicture(userId, profilePicUrl);
  }
}
