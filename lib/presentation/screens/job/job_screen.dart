import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/services/api_service.dart';
import '../chat/chat_page.dart';
import '../work/work_screen.dart';


class JobsPage extends StatefulWidget {
  final String companyId;


  const JobsPage({
    super.key,
    required this.companyId,

  });

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final DateFormat _timeFmt = DateFormat.jm();
  final DateFormat _dateFmt = DateFormat.yMMMd();

  late Future<List<Map<String, dynamic>>> _jobsFuture;

  @override
  void initState() {
    super.initState();
    _jobsFuture = CompanyApiService.getAvailableJobs();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Jobs"),
          bottom: const TabBar(
            labelColor: Colors.blue,
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: "Upcoming"),
              Tab(text: "Past"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _JobsTab(isPast: false, jobsFuture: _jobsFuture),
            _JobsTab(isPast: true, jobsFuture: _jobsFuture),
          ],
        ),
      ),
    );
  }
}

/// Separate widget so we can use FutureBuilder twice cleanly
class _JobsTab extends StatelessWidget {
  final bool isPast;
  final Future<List<Map<String, dynamic>>> jobsFuture;

  const _JobsTab({required this.isPast, required this.jobsFuture});

  @override
  Widget build(BuildContext context) {
    final parent = context.findAncestorStateOfType<_JobsPageState>()!;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: jobsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text('Error: ${snapshot.error}'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    // Refresh jobs
                    (context.findAncestorStateOfType<_JobsPageState>() as dynamic)
                        ?.setState(() {});
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data == null) {
          return Center(
            child: Text(isPast ? "No past jobs yet" : "No upcoming jobs"),
          );
        }

        final allDocs = snapshot.data!;

        // Filter jobs based on status and date
        final docs = allDocs.where((job) {
          final status = (job['status'] ?? "").toString().toLowerCase();
          final scheduledStart = _parseTimestamp(job['scheduled_start_datetime']);
          final now = DateTime.now();

          if (isPast) {
            // Past jobs: completed or cancelled, or scheduled date is in the past
            return status == 'completed' || status == 'cancelled' ||
                   (scheduledStart != null && scheduledStart.isBefore(now));
          } else {
            // Upcoming jobs: not completed/cancelled and scheduled date is in future or no date
            return !(status == 'completed' || status == 'cancelled') &&
                   (scheduledStart == null || scheduledStart.isAfter(now));
          }
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Text(isPast ? "No past jobs yet" : "No upcoming jobs"),
          );
        }

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final jobData = docs[index];
            final jobId = jobData['id'] ?? 'unknown';
            return parent._buildJobCard(
              context: context,
              jobId: jobId,
              job: jobData,
              isPast: isPast,
            );
          },
        );
      },
    );
  }

  /// Helper to parse ISO 8601 datetime strings
  static DateTime? _parseTimestamp(dynamic val) {
    if (val == null) return null;
    if (val is String) {
      try {
        return DateTime.parse(val);
      } catch (e) {
        return null;
      }
    }
    return null;
  }
}

extension on _JobsPageState {
  /// PARSE TIMESTAMP
  DateTime? _parseTimestamp(dynamic val) {
    if (val is String) {
      try {
        return DateTime.parse(val);
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  /// PARSE DATE AND TIME
  DateTime? _parseDateAndTime(String? date, String? time) {
    if (date == null || time == null) return null;

    try {
      final combined = '$date $time'; // 15/12/2025 2:00 PM
      return DateFormat('dd/MM/yyyy h:mm a').parse(combined);
    } catch (e) {
      return null;
    }
  }

  // ...existing code...
  Widget _buildJobCard({
    required BuildContext context,
    required String jobId,
    required Map<String, dynamic> job,
    required bool isPast,
  }) {
    final title = job['description'] ?? 'Untitled Job';
    final company = job['name'] ?? 'Unknown Company';
    final wageField = job['wage'];
    final wage = (wageField != null) ? wageField.toString() : '0';
    final status = (job['status'] ?? 'posted').toString().toLowerCase();

    // API uses scheduled_start_datetime and scheduled_end_datetime
    final startDt = _parseTimestamp(job['scheduled_start_datetime']);
    final endDt = _parseTimestamp(job['scheduled_end_datetime']);

    final duration = job['scheduled_duration'];
    final durationType = job['duration_type'];

    // API returns 'workers' as an integer (number of workers needed)
    final workersNeeded = job['workers'] ?? 0;


    DateTime? displayStart;
    DateTime? displayEnd;

    if (startDt != null && endDt != null) {
      displayStart = startDt;
      displayEnd = endDt;
    }

    String timeRange;

    if (displayStart != null && displayEnd != null) {
      final sameDay =
          displayStart.year == displayEnd.year &&
              displayStart.month == displayEnd.month &&
              displayStart.day == displayEnd.day;

      if (sameDay) {
        timeRange =
        '${_dateFmt.format(displayStart)} | '
            '${_timeFmt.format(displayStart)} - ${_timeFmt.format(displayEnd)}';
      } else {
        timeRange =
        '${_dateFmt.format(displayStart)} | ${_timeFmt.format(displayStart)} '
            '→ ${_dateFmt.format(displayEnd)} | ${_timeFmt.format(displayEnd)}';
      }
    }
    else if (displayStart != null && duration != null) {
      timeRange =
      '${_dateFmt.format(displayStart)} | Duration: $duration ${durationType ?? ''}';
    }
    else {
      timeRange = 'Schedule not set';
    }


    final actions = _getActionsForStatus(context, jobId, job, status, isPast);


    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 3,
      child: InkWell(
        onTap: () {
          // open work page when job is ongoing or confirmed etc.
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => WorkPage(
                companyId: widget.companyId,
                jobId: jobId,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  _statusChip(status),
                ],
              ),
              const SizedBox(height: 4),
              Text(company, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 4),
              Text(timeRange, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 4),
              Text("Wage: ₹$wage",
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13)),
              if (workersNeeded is int && workersNeeded > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    "Workers needed: $workersNeeded",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              const SizedBox(height: 8),

              if (actions.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: actions,
                ),
            ],
          ),
        ),
      ),
    );

  }

  /// ACTION BUTTONS BASED ON STATUS
  List<Widget> _getActionsForStatus(
      BuildContext context,
      String jobId,
      Map<String, dynamic> job,
      String status,
      bool isPast,
      ) {
    if (isPast) {
      return [
        _actionButton(
          label: "Raise Concern",
          icon: Icons.report_problem,
          color: Colors.orange,
          onPressed: () => _raiseConcern(jobId),
        ),
      ];
    }

    switch (status) {
      case 'searching':
      case 'assigned':
      case 'accepted':
      case 'confirmed':
      case 'pending':
        return [
          _actionButton(
            label: "Chat",
            icon: Icons.chat,
            color: Colors.blue,
            onPressed: () => _openChat(jobId, job),
          ),
          _actionButton(
            label: "Start Work",
            icon: Icons.play_arrow,
            color: Colors.green,
            onPressed: () => _startWork(jobId, job),
          ),
          _actionButton(
            label: "Cancel",
            icon: Icons.cancel,
            color: Colors.red,
            onPressed: () => _cancelJob(jobId),
          ),
        ];

      case 'ongoing':
        return [
          _actionButton(
            label: "Chat",
            icon: Icons.chat,
            color: Colors.blue,
            onPressed: () => _openChat(jobId, job),
          ),
          _actionButton(
            label: "End Work",
            icon: Icons.stop,
            color: Colors.orange,
            onPressed: () => _endWork(jobId, job),
          ),
        ];

      default:
        return [];
    }
  }

  /// GENERIC BUTTON WIDGET
  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 13)),
      onPressed: onPressed,
    );
  }

  /// STATUS CHIP COLORING
  Widget _statusChip(String status) {
    Color color;
    switch (status) {
      case 'assigned':
        color = Colors.blue;
        break;
      case 'accepted':
      case 'confirmed':
        color = Colors.green;
        break;
      case 'ongoing':
        color = Colors.purple;
        break;
      case 'completed':
        color = Colors.grey;
        break;
      case 'cancelled':
        color = Colors.red;
        break;
      default:
        color = Colors.blueGrey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }


  /// CHAT PLACEHOLDER
  void _openChat(String jobId, Map<String, dynamic> job) {
    if (job['chatEnabled'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chat is not enabled for this job yet'),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(
          jobId: jobId,
          userId: widget.companyId,
          userRole: 'employer',
        ),
      ),
    );
  }



  /// START WORK → Navigate to WorkPage
  void _startWork(String jobId, Map<String, dynamic> jobData) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkPage(
          companyId: widget.companyId,
          jobId: jobId,
        ),
      ),
    );
  }

  /// END WORK → Navigate to WorkPage
  void _endWork(String jobId, Map<String, dynamic> jobData) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkPage(
          companyId: widget.companyId,
          jobId: jobId,
        ),
      ),
    );
  }

  /// CANCEL JOB (using API)
  Future<void> _cancelJob(String jobId) async {
    try {
      final success = await CompanyApiService.cancelJobPost(jobId);

      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Job cancelled successfully")),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Failed to cancel job")),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
  }

  /// RAISE CONCERN PLACEHOLDER
  void _raiseConcern(String jobId) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Raise concern for $jobId")),
    );
  }


}
