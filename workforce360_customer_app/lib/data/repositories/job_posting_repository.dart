// Job Posting Repository

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/job_posting_model.dart';

/// Repository for job posting data operations
class JobPostingRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Create a new job posting
  Future<String> createJobPosting(JobPosting jobPosting) async {
    try {
      // Create job posting with pending_review status
      final jobData = jobPosting.toMap();
      jobData['status'] = 'pending_review';
      jobData['createdAt'] = FieldValue.serverTimestamp();

      final docRef = await _firestore
          .collection('job_posts')
          .add(jobData);

      final jobId = docRef.id;

      // Create job_details document for display in both apps
      await _firestore.collection('job_details').doc(jobId).set({
        'jobId': jobId,
        'employerId': jobPosting.createdBy,
        'skillCategory': jobPosting.skillCategory,
        'subCategory': jobPosting.subCategory,
        'industryType': jobPosting.industryType,
        'tier': jobPosting.tier,
        'description': jobPosting.description,
        'location': jobPosting.location.toMap(),
        'startDate': jobPosting.startDate,
        'startTime': jobPosting.startTime,
        'endDate': jobPosting.endDate,
        'endTime': jobPosting.endTime,
        'duration': jobPosting.duration,
        'durationType': jobPosting.durationType,
        'shift': jobPosting.shift,
        'wage': jobPosting.wage,
        'wageType': jobPosting.wageType,
        'weeklyWage': jobPosting.weeklyWage,
        'expectedTotal': jobPosting.expectedTotal,
        'paymentTerms': jobPosting.paymentTerms,
        'workersRequired': jobPosting.workers,
        'workersAssigned': 0,
        'experienceRequired': jobPosting.experienceRequired,
        'experienceMonths': jobPosting.experienceMonths,
        'uniformRequired': jobPosting.uniformRequired,
        'uniformDetails': jobPosting.uniformDetails,
        'toolProvided': jobPosting.toolProvided,
        'toolDetails': jobPosting.toolDetails,
        'languagePreference': jobPosting.languagePreference,
        'specialInstructions': jobPosting.specialInstructions,
        'contact': jobPosting.contact.toMap(),
        'status': 'pending_review',
        'rejectionReason': null,
        'assignedWorkerIds': [],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'chatEnabled': false,
      });

      return jobId;
    } catch (e) {
      throw Exception('Failed to create job posting: $e');
    }
  }

  /// Get a single job posting by ID
  Future<JobPosting?> getJobPosting(String jobId) async {
    try {
      final doc = await _firestore
          .collection('job_posts')
          .doc(jobId)
          .get();

      if (doc.exists) {
        return JobPosting.fromMap(doc.data()!, id: doc.id);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get job posting: $e');
    }
  }

  /// Get all job postings created by a specific company
  Future<List<JobPosting>> getJobPostingsByCompany(String companyId) async {
    try {
      final snapshot = await _firestore
          .collection('job_posts')
          .where('createdBy', isEqualTo: companyId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => JobPosting.fromMap(doc.data(), id: doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to get job postings: $e');
    }
  }

  /// Get job postings by status
  Future<List<JobPosting>> getJobPostingsByStatus(
    String companyId,
    String status,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('job_posts')
          .where('createdBy', isEqualTo: companyId)
          .where('status', isEqualTo: status)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => JobPosting.fromMap(doc.data(), id: doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to get job postings by status: $e');
    }
  }

  /// Update job posting status
  Future<void> updateJobStatus(String jobId, String status) async {
    try {
      await _firestore
          .collection('job_posts')
          .doc(jobId)
          .update({'status': status});
    } catch (e) {
      throw Exception('Failed to update job status: $e');
    }
  }

  /// Update job posting
  Future<void> updateJobPosting(String jobId, JobPosting jobPosting) async {
    try {
      await _firestore
          .collection('job_posts')
          .doc(jobId)
          .update(jobPosting.toMap());
    } catch (e) {
      throw Exception('Failed to update job posting: $e');
    }
  }

  /// Delete job posting
  Future<void> deleteJobPosting(String jobId) async {
    try {
      await _firestore
          .collection('job_posts')
          .doc(jobId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete job posting: $e');
    }
  }

  /// Fetch all skill categories from Firestore
  Future<List<IndustryData>> fetchSkillCategories() async {
    try {
      print('Fetching skill categories from Firestore...');

      final snapshot = await _firestore
          .collection('skillCategories')
          .get();

      print('Fetched ${snapshot.docs.length} documents from skillCategories collection');

      if (snapshot.docs.isEmpty) {
        print('Warning: skillCategories collection is empty');
        return [];
      }

      final industries = <IndustryData>[];
      for (var doc in snapshot.docs) {
        try {
          final data = doc.data();
          print('Processing document ${doc.id}');
          print('Document keys: ${data.keys}');
          print('Document industryType: ${data['industryType']}');

          // Check skillCategories structure
          if (data.containsKey('skillCategories')) {
            final skillCats = data['skillCategories'];
            print('skillCategories type: ${skillCats.runtimeType}');
            if (skillCats is List && skillCats.isNotEmpty) {
              print('First skill category type: ${skillCats[0].runtimeType}');
              if (skillCats[0] is Map) {
                final firstCat = skillCats[0] as Map;
                print('First skill category keys: ${firstCat.keys}');
                if (firstCat.containsKey('subCategories')) {
                  final subCats = firstCat['subCategories'];
                  print('subCategories type: ${subCats.runtimeType}');
                  if (subCats is List && subCats.isNotEmpty) {
                    print('First subCategory type: ${subCats[0].runtimeType}');
                  }
                }
              }
            }
          }

          industries.add(IndustryData.fromMap(data));
          print('Successfully parsed document ${doc.id}');
        } catch (e, stackTrace) {
          print('Error parsing document ${doc.id}: $e');
          print('Stack trace: $stackTrace');
          // Continue with other documents
        }
      }

      print('Successfully parsed ${industries.length} industries');
      return industries;
    } catch (e, stackTrace) {
      print('Error fetching skill categories: $e');
      print('Stack trace: $stackTrace');
      throw Exception('Failed to fetch skill categories: $e');
    }
  }

  /// Get all skill category names
  Future<List<String>> getAllSkillCategoryNames() async {
    try {
      final industries = await fetchSkillCategories();
      return industries
          .expand((industry) => industry.getAllSkillCategoryNames())
          .toList();
    } catch (e) {
      throw Exception('Failed to get skill category names: $e');
    }
  }

  /// Get subcategories for a specific skill category
  Future<List<String>> getSubCategories(String categoryName) async {
    try {
      final industries = await fetchSkillCategories();
      for (var industry in industries) {
        final subCategories = industry.getSubCategories(categoryName);
        if (subCategories.isNotEmpty) {
          return subCategories;
        }
      }
      return [];
    } catch (e) {
      throw Exception('Failed to get subcategories: $e');
    }
  }

  /// Get industry type and tier for a skill category
  Future<Map<String, dynamic>?> getSkillCategoryDetails(
    String categoryName,
  ) async {
    try {
      final industries = await fetchSkillCategories();
      for (var industry in industries) {
        final category = industry.skillCategories.firstWhere(
          (e) => e.name == categoryName,
          orElse: () => SkillCategory(
            name: '',
            industryType: '',
            tier: 1,
            subCategories: [],
          ),
        );
        if (category.name.isNotEmpty) {
          return {
            'industryType': category.industryType,
            'tier': category.tier,
          };
        }
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get skill category details: $e');
    }
  }

  /// Create assigned worker records
  Future<void> createAssignedWorkers(
    String jobId,
    List<String> workerIds,
  ) async {
    try {
      final batch = _firestore.batch();
      final assignedWorkersCol = _firestore.collection('assigned_workers');

      for (var workerId in workerIds) {
        final docRef = assignedWorkersCol.doc();
        final assignedWorker = AssignedWorker(
          jobId: jobId,
          workerId: workerId,
        );
        batch.set(docRef, assignedWorker.toMap());
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Failed to create assigned workers: $e');
    }
  }

  /// Get assigned workers for a job
  Future<List<AssignedWorker>> getAssignedWorkers(String jobId) async {
    try {
      final snapshot = await _firestore
          .collection('assigned_workers')
          .where('jobId', isEqualTo: jobId)
          .get();

      return snapshot.docs
          .map((doc) => AssignedWorker.fromMap(doc.data(), id: doc.id))
          .toList();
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
      final updateData = <String, dynamic>{
        'status': status,
      };

      if (status == 'confirmed') {
        updateData['confirmedAt'] = FieldValue.serverTimestamp();
      }

      await _firestore
          .collection('assigned_workers')
          .doc(assignedWorkerId)
          .update(updateData);
    } catch (e) {
      throw Exception('Failed to update assigned worker status: $e');
    }
  }

  /// Create assignedWorkers collection entry (for legacy support)
  Future<void> createAssignedWorkersCollection({
    required String jobId,
    required String jobTitle,
    required String skillCategory,
    required int wage,
    required String wageType,
    required JobLocation location,
    required String startDate,
    required String startTime,
    required String endDate,
    required String endTime,
    required String createdBy,
    required int tier,
    required List<String> assignedWorkers,
  }) async {
    try {
      await _firestore.collection('assignedWorkers').add({
        'jobId': jobId,
        'assignedWorkers': assignedWorkers,
        'jobTitle': jobTitle,
        'skillCategory': skillCategory,
        'wage': wage,
        'wageType': wageType,
        'location': location.toMap(),
        'startDate': startDate,
        'startTime': startTime,
        'endDate': endDate,
        'endTime': endTime,
        'assignedAt': FieldValue.serverTimestamp(),
        'status': 'assigned',
        'createdBy': createdBy,
        'tier': tier,
      });
    } catch (e) {
      throw Exception('Failed to create assigned workers collection: $e');
    }
  }

  /// Stream of job postings for real-time updates
  Stream<List<JobPosting>> watchJobPostingsByCompany(String companyId) {
    return _firestore
        .collection('job_posts')
        .where('createdBy', isEqualTo: companyId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => JobPosting.fromMap(doc.data(), id: doc.id))
            .toList());
  }

  /// Stream of job postings by status
  Stream<List<JobPosting>> watchJobPostingsByStatus(
    String companyId,
    String status,
  ) {
    return _firestore
        .collection('job_posts')
        .where('createdBy', isEqualTo: companyId)
        .where('status', isEqualTo: status)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => JobPosting.fromMap(doc.data(), id: doc.id))
            .toList());
  }

  /// Get company profile data
  Future<Map<String, dynamic>?> getCompanyProfile(String companyId) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get company profile: $e');
    }
  }

  /// Admin: Approve job posting
  Future<void> approveJob(String jobId) async {
    try {
      await _firestore.collection('job_details').doc(jobId).update({
        'status': 'approved',
        'chatEnabled': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _firestore.collection('job_posts').doc(jobId).update({
        'status': 'approved',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to approve job: $e');
    }
  }

  /// Admin: Reject job posting
  Future<void> rejectJob(String jobId, String reason) async {
    try {
      await _firestore.collection('job_details').doc(jobId).update({
        'status': 'rejected',
        'rejectionReason': reason,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _firestore.collection('job_posts').doc(jobId).update({
        'status': 'rejected',
        'rejectionReason': reason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to reject job: $e');
    }
  }

  /// Get jobs by status from job_details collection
  Stream<QuerySnapshot> getJobsByStatus(String status) {
    return _firestore
        .collection('job_details')
        .where('status', isEqualTo: status)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get jobs for employer from job_details collection
  Stream<QuerySnapshot> getEmployerJobs(String employerId) {
    return _firestore
        .collection('job_details')
        .where('employerId', isEqualTo: employerId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Assign worker to job
  Future<void> assignWorkerToJob(String jobId, String workerId) async {
    try {
      await _firestore.collection('job_details').doc(jobId).update({
        'assignedWorkerIds': FieldValue.arrayUnion([workerId]),
        'workersAssigned': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to assign worker: $e');
    }
  }

  /// Check if chat is enabled for job
  Future<bool> isChatEnabled(String jobId) async {
    try {
      final doc = await _firestore.collection('job_details').doc(jobId).get();
      if (doc.exists) {
        return doc.data()?['chatEnabled'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }
}


