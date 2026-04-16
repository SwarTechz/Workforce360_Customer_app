import 'package:flutter/material.dart';
import 'rate_experience_page.dart';
import 'raise_concern_page.dart';

class JobSummaryPage extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> jobData;
  final String userId;

  const JobSummaryPage({
    super.key,
    required this.jobId,
    required this.jobData,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    final title = jobData['title'] ?? 'Untitled Job';
    final worker = jobData['workerName'] ?? 'Worker';
    final role = jobData['subCategory'] ?? jobData['category'] ?? 'Worker';
    final duration = jobData['actualDuration'] ?? 0; // in minutes
    final wage = (jobData['wage'] ?? 0.0) as num;
    final currency = jobData['currency'] ?? 'USD';

    final hours = duration / 60.0;
    final earnings = (hours * wage).toStringAsFixed(2);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        // Prevent back navigation, force user to use Done button
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Job Completed'),
          automaticallyImplyLeading: false,
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Success Icon
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  size: 80,
                  color: Colors.green,
                ),
              ),
              const SizedBox(height: 24),

              // Completion Message
              const Text(
                'Work Completed Successfully!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Great job! Here\'s your work summary.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 32),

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
                      _buildDetailRow('Job', title),
                      const Divider(height: 24),
                      _buildDetailRow('Worker', '$worker ($role)'),
                      const Divider(height: 24),
                      _buildDetailRow(
                        'Duration',
                        '${(duration / 60).toStringAsFixed(1)} hrs',
                      ),
                      const Divider(height: 24),
                      _buildDetailRow(
                        'Earnings',
                        '$currency $earnings',
                        valueColor: Colors.green,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Action Buttons
              const Text(
                'What\'s Next?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // Give Rating Button
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RateExperiencePage(
                        jobId: jobId,
                        jobData: jobData,
                        userId: userId,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.star, color: Colors.orange),
                label: const Text('Give Rating'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Colors.orange, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Raise Concern Button
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RaiseConcernPage(
                        jobId: jobId,
                        jobData: jobData,
                        userId: userId,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.report_problem, color: Colors.red),
                label: const Text('Raise Concern'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Colors.red, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Done Button
              ElevatedButton(
                onPressed: () {
                  // Navigate back to work list (remove all intermediate screens)
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 16,
            color: Colors.grey[700],
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: valueColor ?? Colors.black87,
          ),
        ),
      ],
    );
  }
}

