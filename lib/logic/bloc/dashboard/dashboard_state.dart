// logic/bloc/dashboard/dashboard_state.dart
abstract class DashboardState {}

class DashboardInitial extends DashboardState {}

class DashboardLoading extends DashboardState {}

class DashboardLoaded extends DashboardState {
  final Map<String, dynamic> userData;
  final List<Map<String, dynamic>> jobs;
  final List<Map<String, dynamic>> notifications;
  final Map<String, dynamic> earnings;
  final List<Map<String, dynamic>> workHistory;

  DashboardLoaded({
    required this.userData,
    required this.jobs,
    required this.notifications,
    required this.earnings,
    required this.workHistory,
  });
}

class DashboardError extends DashboardState {
  final String message;

  DashboardError(this.message);
}

// Profile specific states
class ProfileLoading extends DashboardState {}

class ProfileLoaded extends DashboardState {
  final Map<String, dynamic> userData;

  ProfileLoaded(this.userData);
}

class ProfileUpdating extends DashboardState {}

class ProfileUpdated extends DashboardState {
  final String message;

  ProfileUpdated(this.message);
}

class ProfileError extends DashboardState {
  final String message;

  ProfileError(this.message);
}

// Jobs specific states
class JobsLoading extends DashboardState {}

class JobsLoaded extends DashboardState {
  final List<Map<String, dynamic>> jobs;

  JobsLoaded(this.jobs);
}

class JobsError extends DashboardState {
  final String message;

  JobsError(this.message);
}

// Notifications specific states
class NotificationsLoading extends DashboardState {}

class NotificationsLoaded extends DashboardState {
  final List<Map<String, dynamic>> notifications;

  NotificationsLoaded(this.notifications);
}

class NotificationsError extends DashboardState {
  final String message;

  NotificationsError(this.message);
}

// Earnings specific states
class EarningsLoading extends DashboardState {}

class EarningsLoaded extends DashboardState {
  final Map<String, dynamic> earnings;

  EarningsLoaded(this.earnings);
}

class EarningsError extends DashboardState {
  final String message;

  EarningsError(this.message);
}

// Work History specific states
class WorkHistoryLoading extends DashboardState {}

class WorkHistoryLoaded extends DashboardState {
  final List<Map<String, dynamic>> workHistory;

  WorkHistoryLoaded(this.workHistory);
}

class WorkHistoryError extends DashboardState {
  final String message;

  WorkHistoryError(this.message);
}
