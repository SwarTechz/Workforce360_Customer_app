// logic/bloc/dashboard/dashboard_cubit.dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/api_service.dart';
import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  final AuthRepository authRepository;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  DashboardCubit(this.authRepository) : super(DashboardInitial());

  // Load complete dashboard data
  Future<void> loadDashboard(String userId) async {
    emit(DashboardLoading());
    try {
      final futures = await Future.wait([
        authRepository.getUserData(userId),
        _getAvailableJobs(),
        _getNotifications(userId),
        _getEarnings(userId),
        _getWorkHistory(userId),
      ]);

      final userData = futures[0] as Map<String, dynamic>?;
      final jobs = futures[1] as List<Map<String, dynamic>>;
      final notifications = futures[2] as List<Map<String, dynamic>>;
      final earnings = futures[3] as Map<String, dynamic>;
      final workHistory = futures[4] as List<Map<String, dynamic>>;

      if (userData != null) {
        emit(DashboardLoaded(
          userData: userData,
          jobs: jobs,
          notifications: notifications,
          earnings: earnings,
          workHistory: workHistory,
        ));
      } else {
        emit(DashboardError('User data not found'));
      }
    } catch (e) {
      emit(DashboardError('Failed to load dashboard: $e'));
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

  // Specific profile update methods
  Future<void> updateProfilePicture(String userId, String profilePicUrl) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateUserData(userId, {'profilePicUrl': profilePicUrl});
      // Emit success message first
      emit(ProfileUpdated('Profile picture updated successfully'));
      // Then reload the profile data
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      }
    } catch (e) {
      emit(ProfileError('Failed to update profile picture: $e'));
    }
  }

  Future<void> updateSkillCategories(String userId, List<String> skillCategories) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateUserData(userId, {'skillCategories': skillCategories});
      // Emit success message first
      emit(ProfileUpdated('Skill categories updated successfully'));
      // Then reload the profile data
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      }
    } catch (e) {
      emit(ProfileError('Failed to update skill categories: $e'));
    }
  }

  Future<void> updateWage(String userId, String wage) async {
    emit(ProfileUpdating());
    try {
      await authRepository.updateUserData(userId, {'wage': wage});
      // Emit success message first
      emit(ProfileUpdated('Wage updated successfully'));
      // Then reload the profile data
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      }
    } catch (e) {
      emit(ProfileError('Failed to update wage: $e'));
    }
  }

  Future<void> updateSkills(String userId, List<Map<String, dynamic>> skills) async {
    emit(ProfileUpdating());
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({'skills': skills});
      // Reload the profile data after update
      final userData = await authRepository.getUserData(userId);
      if (userData != null) {
        emit(ProfileLoaded(userData));
      }
    } catch (e) {
      emit(ProfileError('Failed to update skills: $e'));
    }
  }

  // Registration operation
  Future<void> registerUser(String userId, Map<String, dynamic> userData) async {
    emit(ProfileUpdating());
    try {
      await authRepository.registerUser(userId, userData);
      // After successful registration, we need to trigger navigation
      // Since main.dart listens to AuthCubit states, we emit a success state
      // that can be handled by the parent or we can call AuthCubit directly
      emit(ProfileLoaded(userData)); // Successfully registered

      // The navigation should be handled by AuthCubit, so we'll need to
      // coordinate with AuthCubit for proper navigation
    } catch (e) {
      emit(ProfileError("Registration failed: $e"));
    }
  }

  // Jobs operations
  Future<void> loadJobs() async {
    emit(JobsLoading());
    try {
      final jobs = await _getAvailableJobs();
      emit(JobsLoaded(jobs));
    } catch (e) {
      emit(JobsError('Failed to load jobs: $e'));
    }
  }

  Future<void> applyForJob(String userId, String jobId) async {
    emit(JobsLoading());
    try {
      await _firestore.collection('jobApplications').add({
        'userId': userId,
        'jobId': jobId,
        'appliedAt': FieldValue.serverTimestamp(),
        'status': 'pending',
      });

      // Reload jobs after applying
      await loadJobs();
    } catch (e) {
      emit(JobsError('Failed to apply for job: $e'));
    }
  }

  // Notifications operations
  Future<void> loadNotifications(String userId) async {
    emit(NotificationsLoading());
    try {
      final notifications = await _getNotifications(userId);
      emit(NotificationsLoaded(notifications));
    } catch (e) {
      emit(NotificationsError('Failed to load notifications: $e'));
    }
  }

  Future<void> markNotificationAsRead(String userId, String notificationId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .doc(notificationId)
          .update({'read': true});

      // Reload notifications
      await loadNotifications(userId);
    } catch (e) {
      emit(NotificationsError('Failed to mark notification as read: $e'));
    }
  }

  // Earnings operations
  Future<void> loadEarnings(String userId) async {
    emit(EarningsLoading());
    try {
      final earnings = await _getEarnings(userId);
      emit(EarningsLoaded(earnings));
    } catch (e) {
      emit(EarningsError('Failed to load earnings: $e'));
    }
  }

  // Work History operations
  Future<void> loadWorkHistory(String userId) async {
    emit(WorkHistoryLoading());
    try {
      final workHistory = await _getWorkHistory(userId);
      emit(WorkHistoryLoaded(workHistory));
    } catch (e) {
      emit(WorkHistoryError('Failed to load work history: $e'));
    }
  }

  // Private helper methods
  /// Fetch available jobs from API (no longer using Firebase)
  Future<List<Map<String, dynamic>>> _getAvailableJobs() async {
    try {
      print('🔄 Loading available jobs from API...');
      final jobs = await CompanyApiService.getAvailableJobs();
      print('✅ Loaded ${jobs.length} jobs from API');
      return jobs;
    } catch (e) {
      print('❌ Error fetching jobs from API: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getNotifications(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('Error fetching notifications: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> _getEarnings(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('earnings')
          .get();

      double totalEarnings = 0;
      double monthlyEarnings = 0;
      double weeklyEarnings = 0;

      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final startOfWeek = now.subtract(Duration(days: now.weekday - 1));

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final amount = (data['amount'] as num?)?.toDouble() ?? 0;
        final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

        totalEarnings += amount;

        if (createdAt != null) {
          if (createdAt.isAfter(startOfMonth)) {
            monthlyEarnings += amount;
          }
          if (createdAt.isAfter(startOfWeek)) {
            weeklyEarnings += amount;
          }
        }
      }

      return {
        'total': totalEarnings,
        'monthly': monthlyEarnings,
        'weekly': weeklyEarnings,
        'transactions': snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList(),
      };
    } catch (e) {
      print('Error fetching earnings: $e');
      return {
        'total': 0.0,
        'monthly': 0.0,
        'weekly': 0.0,
        'transactions': [],
      };
    }
  }

  Future<List<Map<String, dynamic>>> _getWorkHistory(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('workHistory')
          .where('userId', isEqualTo: userId)
          .orderBy('completedAt', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('Error fetching work history: $e');
      return [];
    }
  }

  // Refresh methods
  Future<void> refreshDashboard(String userId) async {
    await loadDashboard(userId);
  }

  Future<void> refreshJobs() async {
    await loadJobs();
  }

  Future<void> refreshNotifications(String userId) async {
    await loadNotifications(userId);
  }

  Future<void> refreshEarnings(String userId) async {
    await loadEarnings(userId);
  }

  Future<void> refreshWorkHistory(String userId) async {
    await loadWorkHistory(userId);
  }
}
