import 'package:flutter/material.dart';

import '../screens/chat/chat_page.dart';

class JobCardWidget extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> jobData;
  final bool isEmployer;
  final String? workerId;

  const JobCardWidget({
    Key? key,
    required this.jobId,
    required this.jobData,
    required this.isEmployer,
    this.workerId,
  }) : super(key: key);

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending_review':
        return Colors.orange;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'assigned':
        return Colors.blue;
      case 'completed':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case 'pending_review':
        return 'PENDING REVIEW';
      case 'approved':
        return 'APPROVED';
      case 'rejected':
        return 'REJECTED';
      case 'assigned':
        return 'ASSIGNED';
      case 'completed':
        return 'COMPLETED';
      default:
        return status.toUpperCase();
    }
  }

  void _openChat(BuildContext context) {
    final userId = isEmployer
        ? (jobData['employerId'] as String)
        : (workerId ?? '');

    final userRole = isEmployer ? 'employer' : 'worker';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatPage(
          jobId: jobId,
          userId: userId,
          userRole: userRole,
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final status = jobData['status'] ?? 'unknown';
    final chatEnabled = jobData['chatEnabled'] == true;
    final location = jobData['location'] as Map<String, dynamic>?;
    final statusColor = _getStatusColor(status);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    jobData['subCategory'] ?? 'Unknown Job',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getStatusLabel(status),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.category, jobData['skillCategory'] ?? 'N/A'),
            _buildInfoRow(Icons.people, '${jobData['workersRequired'] ?? 0} Workers'),
            _buildInfoRow(
              Icons.currency_rupee,
              '₹${jobData['wage']} ${jobData['wageType'] ?? ''}',
            ),
            if (location != null)
              _buildInfoRow(Icons.location_on, location['address'] ?? 'N/A'),
            if (jobData['startDate'] != null && jobData['startDate'].toString().isNotEmpty)
              _buildInfoRow(
                Icons.calendar_today,
                '${jobData['startDate']} ${jobData['startTime'] ?? ''}',
              ),

            // Show rejection reason if rejected
            if (status == 'rejected' && jobData['rejectionReason'] != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, color: Colors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Rejection Reason:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            jobData['rejectionReason'],
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Show chat button if enabled
            if (chatEnabled && ['assigned', 'in_progress'].contains(status)) ...
            [
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openChat(context),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Open Chat'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],

            // Show worker count if assigned
            if (status == 'assigned') ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.blue, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      '${jobData['workersAssigned'] ?? 0} / ${jobData['workersRequired'] ?? 0} workers assigned',
                      style: const TextStyle(
                        color: Colors.blue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[800],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

