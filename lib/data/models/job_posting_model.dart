// Job Posting models

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Job location details
class JobLocation {
  final double lat;
  final double lng;
  final String address;
  final String? landmark;

  JobLocation({
    required this.lat,
    required this.lng,
    required this.address,
    this.landmark,
  });

  factory JobLocation.fromMap(Map<String, dynamic> map) {
    return JobLocation(
      lat: (map['lat'] ?? 0.0).toDouble(),
      lng: (map['lng'] ?? 0.0).toDouble(),
      address: map['address'] ?? '',
      landmark: map['landmark'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lat': lat,
      'lng': lng,
      'address': address,
      'landmark': landmark,
    };
  }

  LatLng toLatLng() => LatLng(lat, lng);
}

/// Contact information for the job
class JobContact {
  final String name;
  final String countryCode;
  final String phone;
  final String email;

  JobContact({
    required this.name,
    required this.countryCode,
    required this.phone,
    required this.email,
  });

  factory JobContact.fromMap(Map<String, dynamic> map) {
    return JobContact(
      name: map['name'] ?? '',
      countryCode: map['countryCode'] ?? map['country_code'] ?? '+91',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'countryCode': countryCode,
      'phone': phone,
      'email': email,
    };
  }
}

/// Main job posting model
class JobPosting {
  final String? id;
  final String skillCategory;
  final String subCategory;
  final String? industryType;
  final int? tier;
  final String description;
  final String? startDate;
  final String? startTime;
  final String? endDate;
  final String? endTime;
  final String? duration;
  final String? durationType;
  final String? shift;
  final JobLocation location;
  final String wageType;
  final int wage;
  final int? weeklyWage;
  final int expectedTotal;
  final String paymentTerms;
  final int workers;
  final String? experienceRequired;
  final String? experienceMonths;
  final bool uniformRequired;
  final String? uniformDetails;
  final bool toolProvided;
  final String? toolDetails;
  final String languagePreference;
  final String? specialInstructions;
  final JobContact contact;
  final String createdBy;
  final DateTime? createdAt;
  final String status;

  JobPosting({
    this.id,
    required this.skillCategory,
    required this.subCategory,
    this.industryType,
    this.tier,
    required this.description,
    this.startDate,
    this.startTime,
    this.endDate,
    this.endTime,
    this.duration,
    this.durationType,
    this.shift,
    required this.location,
    required this.wageType,
    required this.wage,
    this.weeklyWage,
    required this.expectedTotal,
    required this.paymentTerms,
    required this.workers,
    this.experienceRequired,
    this.experienceMonths,
    this.uniformRequired = false,
    this.uniformDetails,
    this.toolProvided = false,
    this.toolDetails,
    required this.languagePreference,
    this.specialInstructions,
    required this.contact,
    required this.createdBy,
    this.createdAt,
    this.status = 'searching',
  });

  factory JobPosting.fromMap(Map<String, dynamic> map, {String? id}) {
    return JobPosting(
      id: id,
      skillCategory: map['skillCategory'] ?? '',
      subCategory: map['subCategory'] ?? '',
      industryType: map['industryType'],
      tier: map['tier'],
      description: map['description'] ?? '',
      startDate: map['startDate'],
      startTime: map['startTime'],
      endDate: map['endDate'],
      endTime: map['endTime'],
      duration: map['duration'],
      durationType: map['durationType'],
      shift: map['shift'],
      location: JobLocation.fromMap(map['location'] ?? {}),
      wageType: map['wageType'] ?? 'Fixed (₹/day)',
      wage: map['wage'] ?? 0,
      weeklyWage: map['weeklyWage'],
      expectedTotal: map['expectedTotal'] ?? 0,
      paymentTerms: map['paymentTerms'] ?? 'Job Completion',
      workers: map['workers'] ?? 0,
      experienceRequired: map['experienceRequired'],
      experienceMonths: map['experienceMonths'],
      uniformRequired: map['uniformRequired'] ?? false,
      uniformDetails: map['uniformDetails'],
      toolProvided: map['toolProvided'] ?? false,
      toolDetails: map['toolDetails'],
      languagePreference: map['languagePreference'] ?? 'Hindi',
      specialInstructions: map['specialInstructions'],
      contact: JobContact.fromMap(map['contact'] ?? {}),
      createdBy: map['createdBy'] ?? '',
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
      status: map['status'] ?? 'searching',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'skillCategory': skillCategory,
      'subCategory': subCategory,
      'industryType': industryType,
      'tier': tier,
      'description': description,
      'startDate': startDate,
      'startTime': startTime,
      'endDate': endDate,
      'endTime': endTime,
      'duration': duration,
      'durationType': durationType,
      'shift': shift,
      'location': location.toMap(),
      'wageType': wageType,
      'wage': wage,
      'weeklyWage': weeklyWage,
      'expectedTotal': expectedTotal,
      'paymentTerms': paymentTerms,
      'workers': workers,
      'experienceRequired': experienceRequired,
      'experienceMonths': experienceMonths,
      'uniformRequired': uniformRequired,
      'uniformDetails': uniformDetails,
      'toolProvided': toolProvided,
      'toolDetails': toolDetails,
      'languagePreference': languagePreference,
      'specialInstructions': specialInstructions,
      'contact': contact.toMap(),
      'createdBy': createdBy,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'status': status,
    };
  }

  JobPosting copyWith({
    String? id,
    String? skillCategory,
    String? subCategory,
    String? industryType,
    int? tier,
    String? description,
    String? startDate,
    String? startTime,
    String? endDate,
    String? endTime,
    String? duration,
    String? durationType,
    String? shift,
    JobLocation? location,
    String? wageType,
    int? wage,
    int? weeklyWage,
    int? expectedTotal,
    String? paymentTerms,
    int? workers,
    String? experienceRequired,
    String? experienceMonths,
    bool? uniformRequired,
    String? uniformDetails,
    bool? toolProvided,
    String? toolDetails,
    String? languagePreference,
    String? specialInstructions,
    JobContact? contact,
    String? createdBy,
    DateTime? createdAt,
    String? status,
  }) {
    return JobPosting(
      id: id ?? this.id,
      skillCategory: skillCategory ?? this.skillCategory,
      subCategory: subCategory ?? this.subCategory,
      industryType: industryType ?? this.industryType,
      tier: tier ?? this.tier,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      startTime: startTime ?? this.startTime,
      endDate: endDate ?? this.endDate,
      endTime: endTime ?? this.endTime,
      duration: duration ?? this.duration,
      durationType: durationType ?? this.durationType,
      shift: shift ?? this.shift,
      location: location ?? this.location,
      wageType: wageType ?? this.wageType,
      wage: wage ?? this.wage,
      weeklyWage: weeklyWage ?? this.weeklyWage,
      expectedTotal: expectedTotal ?? this.expectedTotal,
      paymentTerms: paymentTerms ?? this.paymentTerms,
      workers: workers ?? this.workers,
      experienceRequired: experienceRequired ?? this.experienceRequired,
      experienceMonths: experienceMonths ?? this.experienceMonths,
      uniformRequired: uniformRequired ?? this.uniformRequired,
      uniformDetails: uniformDetails ?? this.uniformDetails,
      toolProvided: toolProvided ?? this.toolProvided,
      toolDetails: toolDetails ?? this.toolDetails,
      languagePreference: languagePreference ?? this.languagePreference,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      contact: contact ?? this.contact,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
    );
  }
}

/// Skill category data structure
class SkillCategory {
  final String name;
  final String industryType;
  final int tier;
  final List<String> subCategories;

  SkillCategory({
    required this.name,
    required this.industryType,
    required this.tier,
    required this.subCategories,
  });

  factory SkillCategory.fromMap(Map<String, dynamic> map) {
    // Parse subCategories safely, handling both List<String> and List<Map>
    List<String> parseSubCategories(dynamic subCats) {
      if (subCats == null) return [];
      if (subCats is! List) return [];

      return subCats.map((item) {
        if (item is String) {
          return item;
        } else if (item is Map) {
          // If it's a map, try to extract a name or convert to string
          return item['name']?.toString() ?? item.toString();
        } else {
          return item.toString();
        }
      }).toList();
    }

    return SkillCategory(
      name: map['name']?.toString() ?? '',
      industryType: map['industryType']?.toString() ?? '',
      tier: (map['tier'] is int) ? map['tier'] : int.tryParse(map['tier']?.toString() ?? '1') ?? 1,
      subCategories: parseSubCategories(map['subCategories']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'industryType': industryType,
      'tier': tier,
      'subCategories': subCategories,
    };
  }
}

/// Industry data with all skill categories
class IndustryData {
  final String industryType;
  final List<SkillCategory> skillCategories;

  IndustryData({
    required this.industryType,
    required this.skillCategories,
  });

  factory IndustryData.fromMap(Map<String, dynamic> map) {
    try {
      final skillCategoriesList = map['skillCategories'];
      List<SkillCategory> parsedCategories = [];

      if (skillCategoriesList != null && skillCategoriesList is List) {
        for (var item in skillCategoriesList) {
          try {
            if (item is Map<String, dynamic>) {
              parsedCategories.add(SkillCategory.fromMap(item));
            } else if (item is Map) {
              // Convert Map to Map<String, dynamic>
              final dynamicMap = Map<String, dynamic>.from(item);
              parsedCategories.add(SkillCategory.fromMap(dynamicMap));
            } else {
              print('Warning: Skipping invalid skill category item: $item');
            }
          } catch (e) {
            print('Error parsing skill category item: $e');
            // Continue with next item
          }
        }
      }

      return IndustryData(
        industryType: map['industryType']?.toString() ?? '',
        skillCategories: parsedCategories,
      );
    } catch (e) {
      print('Error in IndustryData.fromMap: $e');
      rethrow;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'industryType': industryType,
      'skillCategories': skillCategories.map((e) => e.toMap()).toList(),
    };
  }

  /// Get all skill category names
  List<String> getAllSkillCategoryNames() {
    return skillCategories.map((e) => e.name).toList();
  }

  /// Get subcategories for a specific skill category
  List<String> getSubCategories(String categoryName) {
    final category = skillCategories.firstWhere(
      (e) => e.name == categoryName,
      orElse: () => SkillCategory(
        name: '',
        industryType: '',
        tier: 1,
        subCategories: [],
      ),
    );
    return category.subCategories;
  }

  /// Get tier for a specific skill category
  int? getTier(String categoryName) {
    final category = skillCategories.firstWhere(
      (e) => e.name == categoryName,
      orElse: () => SkillCategory(
        name: '',
        industryType: '',
        tier: 1,
        subCategories: [],
      ),
    );
    return category.name.isNotEmpty ? category.tier : null;
  }
}

/// Assigned worker data
class AssignedWorker {
  final String? id;
  final String jobId;
  final String workerId;
  final String status;
  final DateTime? confirmationSentAt;
  final DateTime? confirmedAt;
  final DateTime? createdAt;

  AssignedWorker({
    this.id,
    required this.jobId,
    required this.workerId,
    this.status = 'pending_confirmation',
    this.confirmationSentAt,
    this.confirmedAt,
    this.createdAt,
  });

  factory AssignedWorker.fromMap(Map<String, dynamic> map, {String? id}) {
    return AssignedWorker(
      id: id,
      jobId: map['jobId'] ?? '',
      workerId: map['workerId'] ?? '',
      status: map['status'] ?? 'pending_confirmation',
      confirmationSentAt: map['confirmationSentAt'] != null
          ? (map['confirmationSentAt'] as Timestamp).toDate()
          : null,
      confirmedAt: map['confirmedAt'] != null
          ? (map['confirmedAt'] as Timestamp).toDate()
          : null,
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'jobId': jobId,
      'workerId': workerId,
      'status': status,
      'confirmationSentAt': confirmationSentAt != null
          ? Timestamp.fromDate(confirmationSentAt!)
          : FieldValue.serverTimestamp(),
      'confirmedAt': confirmedAt != null
          ? Timestamp.fromDate(confirmedAt!)
          : null,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }
}

