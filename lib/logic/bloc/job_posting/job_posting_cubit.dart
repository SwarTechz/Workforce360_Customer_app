// Job Posting Cubit
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/models/job_posting_model.dart';
import '../../../data/services/api_service.dart';
import 'job_posting_state.dart';


class JobPostingCubit extends Cubit<JobPostingState> {
  final String companyId;

  JobPostingCubit({
    required this.companyId,
  }) : super(JobPostingInitial());

  /// Create a new job posting
  Future<void> createJobPosting(
    JobPosting jobPosting, {
    required String companyProfileApiId,
  }) async {
    try {
      if (companyProfileApiId.trim().isEmpty) {
        emit(const JobPostingError('Company profile ID is required to post a job.'));
        return;
      }

      final validationErrors = _validateJobPosting(jobPosting);
      if (validationErrors.isNotEmpty) {
        emit(JobPostingValidationError(validationErrors));
        return;
      }

      emit(const JobPostingCreating(
        progress: 0.3,
        message: 'Validating job details...',
      ));

      emit(const JobPostingCreating(
        progress: 0.6,
        message: 'Preparing job posting...',
      ));

      emit(const JobPostingCreating(
        progress: 0.8,
        message: 'Posting to job portal...',
      ));

      final jobId = await _postToExternalAPI(
        jobPosting,
        companyProfileApiId: companyProfileApiId,
      );

      emit(const JobPostingCreating(
        progress: 0.9,
        message: 'Finalizing...',
      ));

      await Future.delayed(const Duration(milliseconds: 300));

      emit(JobPostingCreated(
        jobId: jobId,
        message: 'Job posted successfully!',
      ));
    } catch (e) {
      emit(JobPostingError('Failed to create job posting: ${e.toString()}'));
    }
  }

  /// Post job to external API
  Future<String> _postToExternalAPI(
    JobPosting jobPosting, {
    required String companyProfileApiId,
  }) async {
    try {
      print('🚀 Posting job to API...');

      // Format datetime to ISO 8601 with IST timezone (+05:30)
      // Use null if dates are not provided instead of empty strings
      String? scheduledStartDateTime;
      if (jobPosting.startDate != null && jobPosting.startTime != null) {
        scheduledStartDateTime = _formatToISO8601WithIST(jobPosting.startDate!, jobPosting.startTime!);
      }

      String? scheduledEndDateTime;
      if (jobPosting.endDate != null && jobPosting.endTime != null) {
        scheduledEndDateTime = _formatToISO8601WithIST(jobPosting.endDate!, jobPosting.endTime!);
      } else if (jobPosting.startDate != null && jobPosting.startTime != null) {
        scheduledEndDateTime = _formatToISO8601WithIST(jobPosting.startDate!, jobPosting.startTime!);
      }

      print('📅 Datetime values prepared:');
      print('   - startDate: ${jobPosting.startDate}');
      print('   - startTime: ${jobPosting.startTime}');
      print('   - endDate: ${jobPosting.endDate}');
      print('   - endTime: ${jobPosting.endTime}');
      print('   - scheduledStartDateTime: $scheduledStartDateTime');
      print('   - scheduledEndDateTime: $scheduledEndDateTime');

      String scheduledDuration = '';
      String durationType = jobPosting.durationType ?? 'hours';

      // Calculate duration from start and end datetimes
      if (jobPosting.startDate != null && jobPosting.startTime != null &&
          jobPosting.endDate != null && jobPosting.endTime != null) {
        try {
          // Parse start datetime
          final startDateParts = jobPosting.startDate!.split('/');
          final startTimeComponents = _parseTimeString(jobPosting.startTime!);
          final startDateTime = DateTime(
            int.parse(startDateParts[2]), // year
            int.parse(startDateParts[1]), // month
            int.parse(startDateParts[0]), // day
            startTimeComponents['hour']!,
            startTimeComponents['minute']!,
          );

          // Parse end datetime
          final endDateParts = jobPosting.endDate!.split('/');
          final endTimeComponents = _parseTimeString(jobPosting.endTime!);
          final endDateTime = DateTime(
            int.parse(endDateParts[2]), // year
            int.parse(endDateParts[1]), // month
            int.parse(endDateParts[0]), // day
            endTimeComponents['hour']!,
            endTimeComponents['minute']!,
          );

          // Calculate duration based on durationType
          if (durationType.toLowerCase() == 'days') {
            final durationInDays = endDateTime.difference(startDateTime).inDays;
            scheduledDuration = durationInDays.toString();
            print('📊 Calculated duration: $scheduledDuration days');
          } else {
            // Default to hours
            final durationInHours = endDateTime.difference(startDateTime).inHours;
            scheduledDuration = durationInHours.toString();
            print('📊 Calculated duration: $scheduledDuration hours');
          }
        } catch (e) {
          print('❌ Error calculating duration: $e');
          scheduledDuration = jobPosting.duration ?? '1';
        }
      } else {
        // Fallback to manual duration if dates not fully selected
        scheduledDuration = jobPosting.duration ?? '1';
      }

      // Convert experience string to integer (e.g., "2+ years" -> 2)
      int? experienceYears;
      if (jobPosting.experienceRequired != null && jobPosting.experienceRequired!.isNotEmpty) {
        final experienceMatch = RegExp(r'\d+').firstMatch(jobPosting.experienceRequired!);
        experienceYears = experienceMatch != null ? int.tryParse(experienceMatch.group(0)!) : null;
      }

      // Log the IDs being sent to API
      print('📤 Sending to createJobPost API:');
      print('   - companyId: $companyProfileApiId');
      print('   - skillCategoryId: ${jobPosting.skillCategory}');
      print('   - subCategoryId: ${jobPosting.subCategory}');
      print('   - industryTypeId: ${jobPosting.industryType}');
      print('   - tier: ${jobPosting.tier}');

      final result = await CompanyApiService.createJobPost(
        companyId: companyProfileApiId,
        skillCategoryId: jobPosting.skillCategory,
        subCategoryId: jobPosting.subCategory,
        industryTypeId: jobPosting.industryType ?? '',
        tier: jobPosting.tier ?? 1,
        description: jobPosting.description,
        latitude: jobPosting.location.lat,
        longitude: jobPosting.location.lng,
        workAddress: jobPosting.location.address,
        nearbyLandmark: jobPosting.location.landmark,
        scheduledStartDateTime: scheduledStartDateTime,
        scheduledEndDateTime: scheduledEndDateTime,
        scheduledDuration: scheduledDuration,
        durationType: durationType,
        shift: jobPosting.shift,
        workers: jobPosting.workers,
        experienceRequired: experienceYears,
        wage: jobPosting.wage,
        expectedTotal: jobPosting.expectedTotal,
        name: jobPosting.contact.name,
        countryCode: jobPosting.contact.countryCode,
        phoneNumber: jobPosting.contact.phone,
        email: jobPosting.contact.email,
        languagePreference: jobPosting.languagePreference,
        toolProvided: jobPosting.toolProvided,
        toolDetails: jobPosting.toolDetails,
        specialInstructions: jobPosting.specialInstructions,
      );

      if (result['success'] == true) {
        final jobId = result['data']['jobId'] ?? result['jobId'] ?? '';
        print('✅ Job posted successfully to API with ID: $jobId');
        return jobId;
      } else {
        throw Exception('API returned error: ${result['error']}');
      }
    } catch (e) {
      print('❌ Error posting to API: $e');
      rethrow;
    }
  }

  /// Validate job posting
  Map<String, String> _validateJobPosting(JobPosting jobPosting) {
    final errors = <String, String>{};

    if (jobPosting.skillCategory.trim().isEmpty) {
      errors['skillCategory'] = 'Skill category is required';
    }

    if (jobPosting.subCategory.trim().isEmpty) {
      errors['subCategory'] = 'Sub category is required';
    }

    if (jobPosting.description.trim().isNotEmpty &&
        jobPosting.description.trim().length < 10) {
      errors['description'] = 'Description must be at least 10 characters';
    }

    if (jobPosting.workers <= 0) {
      errors['workers'] = 'Number of workers must be greater than 0';
    }

    if (jobPosting.wage <= 0) {
      errors['wage'] = 'Wage must be greater than 0';
    }

    if (jobPosting.location.address.trim().isEmpty) {
      errors['location'] = 'Job location is required';
    }

    if (jobPosting.contact.name.trim().isEmpty) {
      errors['contactName'] = 'Contact name is required';
    }

    if (jobPosting.contact.phone.trim().isEmpty) {
      errors['contactPhone'] = 'Contact phone is required';
    } else if (!_isValidPhone(jobPosting.contact.phone)) {
      errors['contactPhone'] = 'Invalid phone number';
    }

    if (jobPosting.contact.email.trim().isNotEmpty &&
        !_isValidEmail(jobPosting.contact.email)) {
      errors['contactEmail'] = 'Invalid email address';
    }

    final hasStartDateTime = (jobPosting.startDate != null &&
                              jobPosting.startDate!.trim().isNotEmpty) &&
                             (jobPosting.startTime != null &&
                              jobPosting.startTime!.trim().isNotEmpty);
    final hasDuration = jobPosting.duration != null &&
                       jobPosting.duration!.trim().isNotEmpty;

    if (!hasStartDateTime && !hasDuration) {
      errors['timing'] = 'Either start date & time OR duration is required';
    }

    return errors;
  }

  /// Validate phone number
  bool _isValidPhone(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
    return cleaned.length >= 10 && cleaned.length <= 15;
  }

  /// Validate email
  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  /// Reset to initial state
  void reset() {
    emit(JobPostingInitial());
  }

  /// Format date and time to ISO 8601 with IST timezone (+05:30)
  /// Input: date in "dd/MM/yyyy" format and time in "HH:mm AM/PM" or "HH:mm" format
  /// Output: "2026-02-15T09:00:00+05:30"
  String _formatToISO8601WithIST(String date, String time) {
    try {
      // Parse date: "dd/MM/yyyy" -> extract components
      final dateParts = date.split('/');
      final day = dateParts[0];
      final month = dateParts[1];
      final year = dateParts[2];

      // Parse time: "HH:mm AM/PM" or "HH:mm" -> extract components
      // Handle both "3:46 PM" and "15:46" formats
      int hour = 0;
      int minute = 0;

      if (time.contains('AM') || time.contains('PM')) {
        // 12-hour format with AM/PM (e.g., "3:46 PM")
        final isPM = time.contains('PM');
        final timeWithoutPeriod = time.replaceAll(RegExp(r'\s(AM|PM)'), '');
        final timeParts = timeWithoutPeriod.split(':');

        hour = int.parse(timeParts[0]);
        minute = int.parse(timeParts[1]);

        // Convert to 24-hour format
        if (isPM && hour != 12) {
          hour += 12;
        } else if (!isPM && hour == 12) {
          hour = 0;
        }
      } else {
        // 24-hour format (e.g., "15:46")
        final timeParts = time.split(':');
        hour = int.parse(timeParts[0]);
        minute = int.parse(timeParts[1]);
      }

      // Format to ISO 8601 with IST timezone
      // Format: YYYY-MM-DDTHH:MM:SS+05:30
      final hourStr = hour.toString().padLeft(2, '0');
      final minuteStr = minute.toString().padLeft(2, '0');
      return '$year-$month-${day}T$hourStr:$minuteStr:00+05:30';
    } catch (e) {
      print('❌ Error formatting datetime: $e');
      return '$date $time';
    }
  }

  /// Parse time string in "HH:mm AM/PM" or "HH:mm" format
  /// Returns map with 'hour' and 'minute' keys in 24-hour format
  Map<String, int> _parseTimeString(String time) {
    try {
      int hour = 0;
      int minute = 0;

      if (time.contains('AM') || time.contains('PM')) {
        // 12-hour format with AM/PM (e.g., "3:46 PM")
        final isPM = time.contains('PM');
        final timeWithoutPeriod = time.replaceAll(RegExp(r'\s(AM|PM)'), '');
        final timeParts = timeWithoutPeriod.split(':');

        hour = int.parse(timeParts[0]);
        minute = int.parse(timeParts[1]);

        // Convert to 24-hour format
        if (isPM && hour != 12) {
          hour += 12;
        } else if (!isPM && hour == 12) {
          hour = 0;
        }
      } else {
        // 24-hour format (e.g., "15:46")
        final timeParts = time.split(':');
        hour = int.parse(timeParts[0]);
        minute = int.parse(timeParts[1]);
      }

      return {'hour': hour, 'minute': minute};
    } catch (e) {
      print('❌ Error parsing time: $e');
      return {'hour': 0, 'minute': 0};
    }
  }
}

