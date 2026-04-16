
// logic/bloc/auth/auth_cubit.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_bloc/flutter_bloc.dart';


import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/api_service.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository authRepository;

  AuthCubit(this.authRepository) : super(AuthInitial());


  Future<void> initializeAuth() async {
    // Emit loading state immediately to show splash screen
    emit(AuthLoading());

    // Check if user is authenticated with Firebase first
    final user = authRepository.currentUser;

    if (user == null) {
      emit(AuthUnauthenticated());
      return;
    }

    // 🔑 Check user registration using API service with Firebase token
    try {
      final registrationResult = await CompanyApiService.checkUserRegistration();

      if (registrationResult['success'] == true) {
        if (registrationResult['isRegistered'] == true) {
          final companyId = registrationResult['companyId'];
          print('✅ User is registered with company ID: $companyId');
          print('🏠 Navigating to home screen...');
          emit(AuthAuthenticated(user.uid, companyId));
        } else {
          print('⚠️ User not registered - needs to complete registration');
          emit(AuthNeedsRegistration(user.uid));
        }
      } else {
        print('❌ Error checking registration: ${registrationResult['error']}');
        // If API fails but user is authenticated, show registration screen
        emit(AuthNeedsRegistration(user.uid));
      }
    } catch (e) {
      print('❌ Error in initializeAuth: $e');
      // If API fails but user is authenticated, show registration screen
      emit(AuthNeedsRegistration(user.uid));
    }
  }


  Future<void> loginWithPhone(String phoneNumber) async {
    emit(OTPSending());
    try {
      await authRepository.sendOtp(phoneNumber);
      emit(OTPSent());
    } catch (e) {
      emit(OTPError(e.toString()));
    }
  }

  Future<void> verifyOtp(String phoneNumber, String otp) async {
    emit(AuthLoading());

    try {
      final userId = await authRepository.verifyOtp(phoneNumber, otp);
      if (userId != null) {
        // 🔑 GET FIREBASE ID TOKEN HERE
        final firebaseUser = FirebaseAuth.instance.currentUser;
        final firebaseToken = await firebaseUser?.getIdToken(true);

        print('🔥 Firebase ID Token: $firebaseToken');
        // Save FCM token after successful login
        await _saveFCMTokenForUser(userId);

        // 🔑 Check user registration using API service instead of Firebase
        try {
          final registrationResult = await CompanyApiService.checkUserRegistration();

          if (registrationResult['success'] == true) {
            if (registrationResult['isRegistered'] == true) {
              final companyId = registrationResult['companyId'];
              print('✅ User is registered with company ID: $companyId');
              print('🏠 Navigating directly to home screen after OTP verification');
              emit(AuthAuthenticated(userId, companyId));
            } else {
              print('⚠️ User not registered - needs to complete registration');
              emit(AuthNeedsRegistration(userId));
            }
          } else {
            print('❌ Error checking registration via API: ${registrationResult['error']}');
            // Fallback to registration if API fails
            emit(AuthNeedsRegistration(userId));
          }
        } catch (e) {
          print('❌ API call failed in verifyOtp: $e');
          // Fallback to registration if API fails
          emit(AuthNeedsRegistration(userId));
        }
      } else {
        emit(AuthUnauthenticated());
      }
    } catch (e) {
      print('❌ OTP Verification Error: $e');
      print('❌ Error type: ${e.runtimeType}');
      emit(OTPError(e.toString()));
    }
  }

  // Save FCM token to both users and companies_users collections
  Future<void> _saveFCMTokenForUser(String userId) async {
    try {
      final fcmToken = await FirebaseMessaging.instance.getToken();

      if (fcmToken == null || fcmToken.isEmpty) {
        print('⚠️ No FCM token available');
        return;
      }

      // TODO: Replace with API service call to save FCM token
      print('✅ FCM Token retrieved: $fcmToken');
      print('📝 Note: FCM token saving should be moved to API service');

      // Commented out Firebase Firestore usage to reduce dependencies
      // final db = FirebaseFirestore.instance;
      //
      // // Save to users collection
      // await db.collection('users').doc(userId).update({'fcmToken': fcmToken});
      // print('✅ FCM Token saved to users: $fcmToken');
      //
      // // Check if user is an employer and save to companies_users
      // try {
      //   final userDoc = await db.collection('users').doc(userId).get();
      //   final userTier = userDoc.data()?['tier'] as int?;
      //   final companyId = userDoc.data()?['companyId'] as String?;
      //
      //   // If tier is 2+ (employer) or companyId exists, save to companies_users
      //   if ((userTier != null && userTier >= 2) || (companyId != null && companyId.isNotEmpty)) {
      //     final finalCompanyId = companyId ?? userId;
      //
      //     await db.collection('companies_users').doc(finalCompanyId).update({
      //       'fcmToken': fcmToken,
      //     });
      //     print('✅ FCM Token saved to companies_users for $finalCompanyId');
      //   } else {
      //     // Try to find company by userId in companies_users
      //     final companyQuery = await db
      //         .collection('companies_users')
      //         .where('userId', isEqualTo: userId)
      //         .limit(1)
      //         .get();
      //
      //     if (companyQuery.docs.isNotEmpty) {
      //       await companyQuery.docs.first.reference.update({'fcmToken': fcmToken});
      //       print('✅ FCM Token saved to companies_users (found by userId)');
      //     }
      //   }
      // } catch (e) {
      //   print('⚠️ Could not save to companies_users: $e');
      //   // Don't throw - main login should still succeed
      // }
    } catch (e) {
      print('❌ Error retrieving FCM token: $e');
      // Don't throw - main login should still succeed
    }
  }

  void logout() {
    authRepository.logout();
    emit(AuthUnauthenticated());
  }

  Future<void> registerUser(String userId, Map<String, dynamic> data) async {
    emit(AuthLoading());
    try {
      await authRepository.registerUser(userId, data);

      // Use API service to get company ID instead of Firebase
      try {
        final registrationResult = await CompanyApiService.checkUserRegistration();

        if (registrationResult['success'] == true && registrationResult['isRegistered'] == true) {
          final companyId = registrationResult['companyId'];
          print('✅ Registration complete, company ID: $companyId');
          emit(AuthAuthenticated(userId, companyId));
        } else {
          print('⚠️ Registration completed but no company found via API');
          emit(AuthAuthenticated(userId, null));
        }
      } catch (e) {
        print('❌ Error checking company after registration: $e');
        emit(AuthAuthenticated(userId, null));
      }
    } catch (e) {
      emit(OTPError("Registration failed: $e"));
    }
  }

  // Profile operations
  Future<void> loadUserProfile(String userId) async {
    emit(ProfileLoading());
    try {
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      } else {
        emit(ProfileError('User profile not found'));
      }
    } catch (e) {
      emit(ProfileError('Failed to load profile: $e'));
    }
  }

  Future<void> updateUserProfile(String userId, Map<String, dynamic> data) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateUserData(userId, data);
      // Reload the profile data after update
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      } else {
        emit(ProfileUpdated('Profile updated successfully'));
      }
    } catch (e) {
      emit(ProfileError('Failed to update profile: $e'));
    }
  }

  // NEW: Proper BLoC method for updating skill categories
  Future<void> updateSkillCategories(String userId, List<String> skillCategories) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateSkillCategories(userId, skillCategories);
      // Reload the profile data to get updated tier information
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      } else {
        emit(ProfileUpdated('Skill categories updated successfully'));
      }
    } catch (e) {
      emit(ProfileError('Failed to update skill categories: $e'));
    }
  }

  // NEW: Proper BLoC method for updating wage
  Future<void> updateWage(String userId, String wage) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateWage(userId, wage);
      // Reload the profile data after update
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      } else {
        emit(ProfileUpdated('Wage updated successfully'));
      }
    } catch (e) {
      emit(ProfileError('Failed to update wage: $e'));
    }
  }

  // NEW: Proper BLoC method for updating profile picture
  Future<void> updateProfilePicture(String userId, String profilePicUrl) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateProfilePicture(userId, profilePicUrl);
      // Reload the profile data after update
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      } else {
        emit(ProfileUpdated('Profile picture updated successfully'));
      }
    } catch (e) {
      emit(ProfileError('Failed to update profile picture: $e'));
    }
  }


  Future<String?> _checkAndGetCompanyId(String userId, String? companyName) async {
    try {
      // Use API service to check registration status
      final registrationResult = await CompanyApiService.checkUserRegistration();

      if (registrationResult['success'] == true && registrationResult['isRegistered'] == true) {
        final companyId = registrationResult['companyId'];
        print('✅ Retrieved Company ID from API: $companyId');
        return companyId;
      } else {
        print('⚠️ No company found via API');
        return null;
      }
    } catch (e) {
      print('❌ Error checking company existence: $e');
      return null;
    }
  }

  // Reset to authenticated state when needed (used after registration completion)
  Future<void> resetToAuthenticated(String userId, {String? companyName}) async {
    print('🔄 Resetting to authenticated state for user: $userId');

    try {
      final companyId = await _checkAndGetCompanyId(userId, companyName);

      if (companyId != null) {
        print('✅ Company registered, navigating to home: $companyId');
        emit(AuthAuthenticated(userId, companyId));
      } else {
        print('⚠️ No company found yet, showing registration screen');
        emit(AuthNeedsRegistration(userId));
      }
    } catch (e) {
      print('❌ Error in resetToAuthenticated: $e');
      emit(OTPError('Error completing registration: $e'));
    }
  }

  // Navigate directly to home screen with existing company ID
  void navigateToHomeWithCompany(String userId, String? companyId) {
    print('🏠 Navigating to home screen with company: $companyId');

    if (companyId != null && companyId.isNotEmpty) {
      emit(AuthAuthenticated(userId, companyId));
    } else {
      print('⚠️ Invalid company ID, showing registration screen');
      emit(AuthNeedsRegistration(userId));
    }
  }
}
