import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:workforce360_customer_app/presentation/screens/work/job_summary_page.dart';



class WorkPage extends StatefulWidget {
  final String companyId; // This is the employerId used to query jobs
  final String? jobId; // Optional: specific job to display

  const WorkPage({super.key, required this.companyId, this.jobId});

  @override
  State<WorkPage> createState() => _WorkPageState();
}

class _WorkPageState extends State<WorkPage> {
  final DateFormat _timeFmt = DateFormat.jm();
  final DateFormat _dateFmt = DateFormat.yMMMd();
  Set<String> _processedJobs = {}; // Track processed jobs to avoid re-processing

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Work"),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () => _showWorkHistory(),
            tooltip: 'View History',
          ),
        ],
      ),
      body: _buildCurrentWork(),
    );
  }

  /// Show only ONE current job (active or ongoing)
  Widget _buildCurrentWork() {

    return StreamBuilder<QuerySnapshot>(
      stream: widget.jobId != null
          ? FirebaseFirestore.instance
              .collection('job_details')
              .where(FieldPath.documentId, isEqualTo: widget.jobId)
              .snapshots()
          : FirebaseFirestore.instance
              .collection('job_details')
              .where('employerId', isEqualTo: widget.companyId)
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  const Text(
                    'Error Loading Jobs',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {}); // Trigger rebuild
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final allDocs = snapshot.data?.docs ?? [];

        // Filter for active statuses
        final activeDocs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>?;
          final status = (data?['status'] ?? '').toString().toLowerCase();
          return ['searching', 'assigned', 'accepted', 'confirmed', 'pending', 'ongoing'].contains(status);
        }).toList();

        if (activeDocs.isEmpty) {
          return _buildNoCurrentWork();
        }

        // Show the ONE current job
        final doc = activeDocs.first;
        final data = doc.data() as Map<String, dynamic>;
        final jobId = doc.id;

        // Auto-generate OTPs based on job status
        final status = (data['status'] ?? '').toString().toLowerCase();
        _autoGenerateOtps(jobId, status, data);

        return _buildCurrentJobCard(jobId, data);
      },
    );
  }

  /// Auto-generate OTPs based on job status (OLA-style automatic generation)
  void _autoGenerateOtps(String jobId, String status, Map<String, dynamic> data) {
    // Create a unique key for this job's OTP generation state
    final startOtpKey = '$jobId-startOtp';
    final endOtpKey = '$jobId-endOtp';

    // Only auto-generate Start OTP once per job
    if (status == 'assigned' &&
        (data['startOtp'] == null || data['startOtp'].toString().isEmpty) &&
        !_processedJobs.contains(startOtpKey)) {
      _processedJobs.add(startOtpKey);
      _autoGenerateStartOtp(jobId);
    }

    // Only auto-generate End OTP once per job
    if (status == 'ongoing' &&
        (data['endOtp'] == null || data['endOtp'].toString().isEmpty) &&
        !_processedJobs.contains(endOtpKey)) {
      _processedJobs.add(endOtpKey);
      _autoGenerateEndOtp(jobId);
    }
  }

  /// Auto-generate Start OTP (called automatically when job is confirmed)
  Future<void> _autoGenerateStartOtp(String jobId) async {
    try {
      final otp = _generateOtp();
      await FirebaseFirestore.instance.collection('job_details').doc(jobId).update({
        'startOtp': otp,
        'startOtpGeneratedAt': FieldValue.serverTimestamp(),
        'startOtpUsed': false,
      });
    } catch (e) {
      print('Error auto-generating Start OTP: $e');
    }
  }

  /// Auto-generate End OTP (called automatically when work starts)
  Future<void> _autoGenerateEndOtp(String jobId) async {
    try {
      final otp = _generateOtp();
      await FirebaseFirestore.instance.collection('job_details').doc(jobId).update({
        'endOtp': otp,
        'endOtpGeneratedAt': FieldValue.serverTimestamp(),
        'endOtpUsed': false,
      });
    } catch (e) {
      print('Error auto-generating End OTP: $e');
    }
  }

  Widget _buildNoCurrentWork() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.work_outline,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 24),
          Text(
            'No Active Work',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'You don\'t have any ongoing or upcoming jobs.',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () => _showWorkHistory(),
            icon: const Icon(Icons.history),
            label: const Text('View Work History'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentJobCard(String jobId, Map<String, dynamic> data) {
    // Removed unused title and role variables
    // final title = data['title'] ?? data['subCategory'] ?? 'Untitled Job';
    // final role = data['subCategory'] ?? data['category'] ?? 'Worker';

    // Extract location - handle both Map and String formats
    String location = 'No location';
    final locationData = data['location'];
    if (locationData is Map<String, dynamic>) {
      location = locationData['address'] as String? ?? 'No location';
    } else if (locationData is String) {
      location = locationData;
    }

    // Parse timestamps using the same logic as job_screen.dart
    final startAt = _parseTimestamp(data['startAt']);
    final endAt = _parseTimestamp(data['endAt']);
    final assignedAt = _parseTimestamp(data['assignedAt']);
    final duration = data['duration'];
    final durationType = data['durationType'];

    // Calculate display start/end times
    DateTime? scheduledStart;
    DateTime? scheduledEnd;

    if (startAt != null && endAt != null) {
      scheduledStart = startAt;
      scheduledEnd = endAt;
    } else if (assignedAt != null && duration != null) {
      scheduledStart = assignedAt;
      scheduledEnd = _calculateEndTime(
        start: assignedAt,
        duration: duration,
        durationType: durationType,
      );
    }

    final wageField = data['wage'];
    final wage = (wageField != null) ? wageField.toString() : '0';
    final currency = data['currency'] ?? '₹';
    final status = (data['status'] ?? 'searching').toString().toLowerCase();
    final startOtp = data['startOtp']?.toString();
    final endOtp = data['endOtp']?.toString();


    Color statusColor;
    IconData statusIcon;
    String statusText;

    if (status == 'ongoing') {
      statusColor = Colors.purple;
      statusIcon = Icons.play_circle;
      statusText = 'WORK IN PROGRESS';
    } else if (status == 'completed') {
      statusColor = Colors.grey;
      statusIcon = Icons.check_circle;
      statusText = 'COMPLETED';
    } else if (status == 'assigned') {
      statusColor = Colors.green;
      statusIcon = Icons.assignment;
      statusText = 'ASSIGNED';
    } else {
      statusColor = Colors.orange;
      statusIcon = Icons.schedule;
      statusText = status.toUpperCase();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [statusColor.withValues(alpha: 0.1), statusColor.withValues(alpha: 0.05)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: statusColor.withValues(alpha: 0.3), width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, size: 16, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            statusText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Show subcategory (or fallback)
                Text(
                  data['subCategory'] ?? data['category'] ?? 'Worker',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                // Removed role and companyName display
                // Text(
                //   '$role • $companyName',
                //   style: TextStyle(
                //     fontSize: 16,
                //     color: Colors.grey[700],
                //   ),
                // ),
              ],
            ),
          ),
          const SizedBox(height: 20),


          // OTP Display Cards
          if (status == 'assigned' && startOtp != null)
            _buildOtpCard(
              'Start Work OTP',
              startOtp,
              Colors.green,
              'Share this OTP with the worker to start the job',
            ),
          if (status == 'ongoing' && endOtp != null)
            _buildOtpCard(
              'End Work OTP',
              endOtp,
              Colors.orange,
              'Share this OTP with the worker to end the job',
            ),
          if ((status == 'assigned' && startOtp != null) || (status == 'ongoing' && endOtp != null))
            const SizedBox(height: 24),

          // Action Buttons - Only View Summary button for completed jobs
          if (status == 'completed')
            ElevatedButton.icon(
              onPressed: () => _navigateToJobSummary(jobId, data),
              icon: const Icon(Icons.summarize, size: 24),
              label: const Text(
                'View Job Summary',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
              ),
            ),
          // Job Details Card
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Job Details',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildDetailRow(
                    Icons.location_on,
                    'Location',
                    location,
                    Colors.red,
                  ),
                  const Divider(height: 24),
                  if (scheduledStart != null)
                    _buildDetailRow(
                      Icons.access_time,
                      'Scheduled Start',
                      '${_dateFmt.format(scheduledStart)} at ${_timeFmt.format(scheduledStart)}',
                      Colors.blue,
                    ),
                  if (scheduledStart != null) const Divider(height: 24),
                  if (scheduledEnd != null)
                    _buildDetailRow(
                      Icons.timer_off,
                      'Scheduled End',
                      _timeFmt.format(scheduledEnd),
                      Colors.orange,
                    ),
                  if (scheduledEnd != null) const Divider(height: 24),
                  _buildDetailRow(
                    Icons.payments,
                    'Wage',
                    '$currency $wage / hr',
                    Colors.green,
                  ),
                ],
              ),
            ),
          ),


        ],
      ),
    );
  }


  /// Parse timestamp from various formats
  DateTime? _parseTimestamp(dynamic val) {
    if (val is Timestamp) return val.toDate();
    return null;
  }

  /// Calculate end time based on duration
  DateTime? _calculateEndTime({
    required DateTime start,
    required dynamic duration,
    required String? durationType,
  }) {
    final value = int.tryParse(duration?.toString() ?? '');
    if (value == null) return null;

    switch (durationType) {
      case 'hours':
        return start.add(Duration(hours: value));
      case 'days':
        return start.add(Duration(days: value));
      default:
        return null;
    }
  }

  Widget _buildOtpCard(String title, String otp, Color color, String description) {
    return Card(
      elevation: 4,
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.pin, color: color, size: 24),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.copy, color: color),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: otp));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('OTP copied to clipboard'),
                        backgroundColor: color,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  tooltip: 'Copy OTP',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color, width: 2),
              ),
              child: Text(
                otp,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 8,
                  color: color,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }


  /// Generate random 6-digit OTP
  String _generateOtp() {
    final random = Random();
    final otp = (random.nextInt(900000) + 100000).toString(); // 6-digit number
    return otp;
  }

  /// Navigate to Job Summary
  void _navigateToJobSummary(String jobId, Map<String, dynamic> jobData) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => JobSummaryPage(
          jobId: jobId,
          jobData: jobData,
          userId: widget.companyId,
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showWorkHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _WorkHistoryScreen(companyId: widget.companyId),
      ),
    );
  }
}

/// Work History Screen - Shows completed and past jobs
class _WorkHistoryScreen extends StatelessWidget {
  final String companyId;
  final DateFormat _dateFmt = DateFormat.yMMMd();

  _WorkHistoryScreen({required this.companyId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Work History'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('job_details')
            .where('employerId', isEqualTo: companyId)
            .where('status', isEqualTo: 'completed')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.history,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No work history',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              return _buildHistoryCard(data);
            },
          );
        },
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> data) {
    // Removed unused title and companyName variables
    // final title = data['title'] ?? data['subCategory'] ?? 'Untitled Job';
    // final companyName = data['companyName'] ?? data['contact']?['name'] ?? 'Company';

    // Extract location - handle both Map and String formats
    String location = 'No location';
    final locationData = data['location'];
    if (locationData is Map<String, dynamic>) {
      location = locationData['address'] as String? ?? 'No location';
    } else if (locationData is String) {
      location = locationData;
    }

    final startAt = data['startAt'] as Timestamp?;
    final assignedAt = data['assignedAt'] as Timestamp?;
    final scheduledStart = startAt ?? assignedAt;
    final wageField = data['wage'];
    final wage = (wageField != null) ? wageField.toString() : '0';
    final currency = data['currency'] ?? '₹';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(), // Removed title display
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 14, color: Colors.green),
                      SizedBox(width: 4),
                      Text(
                        'COMPLETED',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Removed companyName display
            // Text(
            //   companyName,
            //   style: TextStyle(color: Colors.grey[700]),
            // ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    location,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (scheduledStart != null)
              Row(
                children: [
                  const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    _dateFmt.format(scheduledStart.toDate()),
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Text(
              '$currency $wage / hr',
              style: const TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

