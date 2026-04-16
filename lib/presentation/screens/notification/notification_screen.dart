import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../job/job_screen.dart'; // ✅ Required for DateFormat



class NotificationsPage extends StatelessWidget {
  final String userId;
  final String companyId;
  const NotificationsPage({super.key, required this.userId, required this.companyId});

  // Format timestamp
  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return '';
    DateTime date = timestamp.toDate();
    return DateFormat('MMM d, yyyy • h:mm a').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final FirebaseFirestore firestore = FirebaseFirestore.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Job Notifications"),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: firestore
            .collection('assignedWorkers')
            .where('assignedWorkers', arrayContains: userId)
            .orderBy('assignedAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text("No assigned jobs yet."),
            );
          }

          final assignedJobs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: assignedJobs.length,
            itemBuilder: (context, index) {
              final job = assignedJobs[index].data() as Map<String, dynamic>;
              final jobId = assignedJobs[index].id;
              final status = job['status'] ?? 'pending_confirmation';
              final jobTitle = job['jobTitle'] ?? 'Untitled Job';
              final wage = job['wage'] ?? '-';
              final assignedAt = job['assignedAt'] as Timestamp?;

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
                child: ListTile(
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  title: Text(
                    jobTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      Text("Status: ${status.toString().toUpperCase()}"),
                      Text("Wage: ₹${wage.toString()}"),
                      Text("Assigned: ${_formatTimestamp(assignedAt)}"),
                    ],
                  ),
                  trailing: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => JobsPage(
                            companyId: companyId,

                          ),
                        ),
                      );
                    },
                    child: const Text("View Job"),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
