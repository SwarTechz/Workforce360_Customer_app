// auth_state.dart
import 'package:equatable/equatable.dart';

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final String userId;
  final String? companyId;
  const AuthAuthenticated(this.userId,  this.companyId,);

  @override
  List<Object?> get props => [userId, companyId];
}

class AuthUnauthenticated extends AuthState {}

class AuthNeedsRegistration extends AuthState {
  final String userId;
  const AuthNeedsRegistration(this.userId);

  @override
  List<Object?> get props => [userId];
}

// OTP related states
class OTPSending extends AuthState {}

class OTPSent extends AuthState {}

class OTPError extends AuthState {
  final String message;
  const OTPError(this.message);

  @override
  List<Object?> get props => [message];
}

// Profile related states (these can be moved to DashboardState in the future)
class ProfileLoading extends AuthState {}

class ProfileLoaded extends AuthState {
  final Map<String, dynamic> userData;
  const ProfileLoaded(this.userData);

  @override
  List<Object?> get props => [userData];
}

class ProfileUpdating extends AuthState {}

class ProfileUpdated extends AuthState {
  final String message;
  const ProfileUpdated(this.message);

  @override
  List<Object?> get props => [message];
}

class ProfileError extends AuthState {
  final String message;
  const ProfileError(this.message);

  @override
  List<Object?> get props => [message];
}
