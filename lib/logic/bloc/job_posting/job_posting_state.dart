// Job Posting State
import 'package:equatable/equatable.dart';
import '../../../data/models/job_posting_model.dart';

abstract class JobPostingState extends Equatable {
  const JobPostingState();

  @override
  List<Object?> get props => [];
}

/// Initial state
class JobPostingInitial extends JobPostingState {}

/// Loading state
class JobPostingLoading extends JobPostingState {}

/// Creating job posting
class JobPostingCreating extends JobPostingState {
  final double progress;
  final String message;

  const JobPostingCreating({
    this.progress = 0.0,
    this.message = 'Creating job posting...',
  });

  @override
  List<Object?> get props => [progress, message];
}

/// Job posting created successfully
class JobPostingCreated extends JobPostingState {
  final String jobId;
  final String message;

  const JobPostingCreated({
    required this.jobId,
    required this.message,
  });

  @override
  List<Object?> get props => [jobId, message];
}

/// Job posting loaded (for viewing details)
class JobPostingLoaded extends JobPostingState {
  final JobPosting jobPosting;

  const JobPostingLoaded(this.jobPosting);

  @override
  List<Object?> get props => [jobPosting];
}

/// Job postings list loaded
class JobPostingsListLoaded extends JobPostingState {
  final List<JobPosting> jobPostings;

  const JobPostingsListLoaded(this.jobPostings);

  @override
  List<Object?> get props => [jobPostings];
}

/// Job posting updated
class JobPostingUpdated extends JobPostingState {
  final String message;

  const JobPostingUpdated(this.message);

  @override
  List<Object?> get props => [message];
}

/// Job posting deleted
class JobPostingDeleted extends JobPostingState {
  final String message;

  const JobPostingDeleted(this.message);

  @override
  List<Object?> get props => [message];
}

/// Validation error for job posting form
class JobPostingValidationError extends JobPostingState {
  final Map<String, String> errors;

  const JobPostingValidationError(this.errors);

  @override
  List<Object?> get props => [errors];
}

/// Skill categories loaded
class SkillCategoriesLoaded extends JobPostingState {
  final List<Map<String, dynamic>> skillData;
  final List<String> allSkillCategories;

  const SkillCategoriesLoaded({
    required this.skillData,
    required this.allSkillCategories,
  });

  @override
  List<Object?> get props => [skillData, allSkillCategories];
}

/// Company profile loaded
class CompanyProfileLoaded extends JobPostingState {
  final Map<String, dynamic> profileData;

  const CompanyProfileLoaded(this.profileData);

  @override
  List<Object?> get props => [profileData];
}


/// Error state
class JobPostingError extends JobPostingState {
  final String message;

  const JobPostingError(this.message);

  @override
  List<Object?> get props => [message];
}

