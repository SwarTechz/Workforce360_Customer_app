// Job Posting Service

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/job_posting_model.dart';
import '../repositories/job_posting_repository.dart';
import '../../../service/notification_service.dart';

/// Service for job posting business logic
class JobPostingService {
  final JobPostingRepository _repository = JobPostingRepository();
  final NotificationService _notificationService = NotificationService();

  /// Load all skill categories
  Future<List<IndustryData>> loadSkillCategories() async {
    try {
      return await _repository.fetchSkillCategories();
    } catch (e) {
      throw Exception('Failed to load skill categories: $e');
    }
  }

  /// Get all skill category names
  Future<List<String>> getAllSkillCategoryNames() async {
    try {
      return await _repository.getAllSkillCategoryNames();
    } catch (e) {
      throw Exception('Failed to get skill category names: $e');
    }
  }

  /// Get subcategories for a skill category
  Future<List<String>> getSubCategories(String categoryName) async {
    try {
      return await _repository.getSubCategories(categoryName);
    } catch (e) {
      throw Exception('Failed to get subcategories: $e');
    }
  }

  /// Get skill category details (industry type and tier)
  Future<Map<String, dynamic>?> getSkillCategoryDetails(
    String categoryName,
  ) async {
    try {
      return await _repository.getSkillCategoryDetails(categoryName);
    } catch (e) {
      throw Exception('Failed to get skill category details: $e');
    }
  }

  /// Validate job posting data
  String? validateJobPosting({
    required String description,
    required String? skillCategory,
    required String? subCategory,
    required LatLng? location,
    required String address,
    required String wage,
    required String workers,
  }) {
    if (description.isEmpty) {
      return 'Please enter job description';
    }

    if (skillCategory == null || skillCategory.isEmpty) {
      return 'Please select a skill category';
    }

    if (subCategory == null || subCategory.isEmpty) {
      return 'Please select a job title';
    }

    if (location == null) {
      return 'Please select job location';
    }

    if (address.isEmpty) {
      return 'Please enter job address';
    }

    if (wage.isEmpty) {
      return 'Please enter wage amount';
    }

    final wageInt = int.tryParse(wage);
    if (wageInt == null || wageInt <= 0) {
      return 'Please enter a valid wage amount';
    }

    if (workers.isEmpty) {
      return 'Please enter number of workers required';
    }

    final workersInt = int.tryParse(workers);
    if (workersInt == null || workersInt <= 0) {
      return 'Please enter a valid number of workers';
    }

    return null;
  }

  /// Calculate expected total cost
  int calculateExpectedTotal({
    required String wageText,
    required String workersText,
    required String wageType,
    required String durationType,
    required String durationText,
    required DateTime? startDate,
    required DateTime? endDate,
    required TimeOfDay? startTime,
    required TimeOfDay? endTime,
  }) {
    final wage = int.tryParse(wageText) ?? 0;
    final workers = int.tryParse(workersText) ?? 0;
    if (wage == 0 || workers == 0) return 0;

    const double defaultHoursPerDay = 8.0;
    double totalPerWorker = 0.0;

    // Use date range when available
    if (startDate != null && endDate != null) {
      final days = (endDate.difference(startDate).inDays + 1).toDouble();

      if (wageType.contains("Fixed")) {
        // Wage is per day
        totalPerWorker = wage * days;
      } else {
        // Wage is per hour
        double hoursPerDay = defaultHoursPerDay;
        if (startTime != null && endTime != null) {
          final startMinutes = startTime.hour * 60 + startTime.minute;
          final endMinutes = endTime.hour * 60 + endTime.minute;
          final calculated = (endMinutes - startMinutes) / 60.0;
          if (calculated > 0) hoursPerDay = calculated;
        }
        totalPerWorker = wage * (days * hoursPerDay);
      }
    } else if (durationText.isNotEmpty) {
      final dur = double.tryParse(durationText) ?? 0.0;

      if (wageType.contains("Fixed")) {
        // Wage per day: convert duration to days if needed
        double days = durationType == "days" ? dur : (dur / defaultHoursPerDay);
        totalPerWorker = wage * days;
      } else {
        // Wage per hour: convert duration to hours if needed
        double hours = durationType == "hours" ? dur : (dur * defaultHoursPerDay);
        totalPerWorker = wage * hours;
      }
    } else {
      // Fallback: assume one unit (1 day or 8 hours)
      if (wageType.contains("Fixed")) {
        totalPerWorker = wage * 1;
      } else {
        totalPerWorker = wage * defaultHoursPerDay;
      }
    }

    final total = (totalPerWorker * workers).round();
    return total;
  }

  /// Create a new job posting
  Future<String> createJobPosting({
    required JobPosting jobPosting,
    required BuildContext context,
  }) async {
    try {
      // Create job posting
      final jobId = await _repository.createJobPosting(jobPosting);

      // Create assignedWorkers collection entry (for legacy support/testing)
      await _repository.createAssignedWorkersCollection(
        jobId: jobId,
        jobTitle: jobPosting.subCategory,
        skillCategory: jobPosting.skillCategory,
        wage: jobPosting.wage,
        wageType: jobPosting.wageType,
        location: jobPosting.location,
        startDate: jobPosting.startDate ?? '',
        startTime: jobPosting.startTime ?? '',
        endDate: jobPosting.endDate ?? '',
        endTime: jobPosting.endTime ?? '',
        createdBy: jobPosting.createdBy,
        tier: jobPosting.tier ?? 1,
        assignedWorkers: [jobPosting.createdBy], // Assign to poster for testing
      );

      // Send notifications
      await _sendJobPostingNotifications(jobId, jobPosting);

      return jobId;
    } catch (e) {
      throw Exception('Failed to create job posting: $e');
    }
  }

  /// Send notifications after job posting
  Future<void> _sendJobPostingNotifications(
    String jobId,
    JobPosting jobPosting,
  ) async {
    try {
      // Send job posted notification
      await _notificationService.sendNotification(
        title: "Job Posted Successfully",
        body: "Your job request for '${jobPosting.subCategory}' has been posted and is now visible to workers.",
        payload: {
          "jobId": jobId,
          "companyId": jobPosting.createdBy,
          "type": "job_posted",
        },
      );

      // Send job assignment notification
      await _notificationService.sendJobAssignmentNotification(
        userId: jobPosting.createdBy,
        jobTitle: jobPosting.subCategory,
        jobId: jobId,
        wage: jobPosting.wage.toString(),
      );

      // Send immediate local notification for assignment
      await _notificationService.sendNotification(
        title: "Job Assignment",
        body: "You have been assigned to your job: ${jobPosting.subCategory} - ₹${jobPosting.wage}",
        payload: {
          "jobId": jobId,
          "companyId": jobPosting.createdBy,
          "type": "job_assigned",
        },
      );
    } catch (e) {
      print('Error sending notifications: $e');
      // Don't throw error for notification failures
    }
  }

  /// Update job posting status
  Future<void> updateJobStatus(String jobId, String status) async {
    try {
      await _repository.updateJobStatus(jobId, status);
    } catch (e) {
      throw Exception('Failed to update job status: $e');
    }
  }

  /// Get job posting by ID
  Future<JobPosting?> getJobPosting(String jobId) async {
    try {
      return await _repository.getJobPosting(jobId);
    } catch (e) {
      throw Exception('Failed to get job posting: $e');
    }
  }

  /// Get all job postings for a company
  Future<List<JobPosting>> getCompanyJobPostings(String companyId) async {
    try {
      return await _repository.getJobPostingsByCompany(companyId);
    } catch (e) {
      throw Exception('Failed to get company job postings: $e');
    }
  }

  /// Get job postings by status
  Future<List<JobPosting>> getJobPostingsByStatus(
    String companyId,
    String status,
  ) async {
    try {
      return await _repository.getJobPostingsByStatus(companyId, status);
    } catch (e) {
      throw Exception('Failed to get job postings by status: $e');
    }
  }

  /// Update job posting
  Future<void> updateJobPosting(String jobId, JobPosting jobPosting) async {
    try {
      await _repository.updateJobPosting(jobId, jobPosting);
    } catch (e) {
      throw Exception('Failed to update job posting: $e');
    }
  }

  /// Delete job posting
  Future<void> deleteJobPosting(String jobId) async {
    try {
      await _repository.deleteJobPosting(jobId);
    } catch (e) {
      throw Exception('Failed to delete job posting: $e');
    }
  }

  /// Assign workers to a job
  Future<void> assignWorkersToJob(String jobId, List<String> workerIds) async {
    try {
      await _repository.createAssignedWorkers(jobId, workerIds);
    } catch (e) {
      throw Exception('Failed to assign workers: $e');
    }
  }

  /// Get assigned workers for a job
  Future<List<AssignedWorker>> getAssignedWorkers(String jobId) async {
    try {
      return await _repository.getAssignedWorkers(jobId);
    } catch (e) {
      throw Exception('Failed to get assigned workers: $e');
    }
  }

  /// Update assigned worker status
  Future<void> updateAssignedWorkerStatus(
    String assignedWorkerId,
    String status,
  ) async {
    try {
      await _repository.updateAssignedWorkerStatus(assignedWorkerId, status);
    } catch (e) {
      throw Exception('Failed to update assigned worker status: $e');
    }
  }

  /// Stream job postings for real-time updates
  Stream<List<JobPosting>> watchCompanyJobPostings(String companyId) {
    return _repository.watchJobPostingsByCompany(companyId);
  }

  /// Stream job postings by status
  Stream<List<JobPosting>> watchJobPostingsByStatus(
    String companyId,
    String status,
  ) {
    return _repository.watchJobPostingsByStatus(companyId, status);
  }

  /// Validate phone number format
  bool isValidPhoneNumber(String phone) {
    // Remove any spaces or special characters
    final cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
    // Check if it's a 10-digit number
    return cleanPhone.length == 10 && int.tryParse(cleanPhone) != null;
  }

  /// Validate email format
  bool isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    return emailRegex.hasMatch(email);
  }

  /// Format date for display
  String formatDate(DateTime? date) {
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  /// Format time for display
  String formatTime(TimeOfDay? time) {
    if (time == null) return '';
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

