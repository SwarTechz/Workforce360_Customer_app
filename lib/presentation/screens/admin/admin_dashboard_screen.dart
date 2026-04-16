import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({Key? key}) : super(key: key);

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    requestNotificationPermission();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).brightness == Brightness.light
              ? Colors.black
              : Theme.of(context).colorScheme.primary,
          unselectedLabelColor: Theme.of(context).brightness == Brightness.light
              ? Colors.black54
              : Colors.grey[600],
          indicatorColor: Theme.of(context).brightness == Brightness.light
              ? Colors.black
              : Theme.of(context).colorScheme.primary,
          tabs: const [
            Tab(icon: Icon(Icons.work), text: 'Pending Jobs'),
            Tab(icon: Icon(Icons.check_circle), text: 'Assigned Jobs'),
            Tab(icon: Icon(Icons.list), text: 'All Jobs'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPendingJobsList(),
          _buildAssignedJobsList(),
          _buildAllJobsList(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          setState(() {
            print('🔄 Manual refresh triggered');
          });
        },
        tooltip: 'Refresh',
        child: const Icon(Icons.refresh),
      ),
    );
  }

  Widget _buildPendingJobsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('job_details')
          .where('status', isEqualTo: 'pending_review')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        // Debug logging
        print('📋 Pending Jobs - Connection State: ${snapshot.connectionState}');
        if (snapshot.hasError) {
          print('❌ Pending Jobs Error: ${snapshot.error}');
        }
        if (snapshot.hasData) {
          print('✅ Pending Jobs Count: ${snapshot.data?.docs.length}');
          snapshot.data?.docs.forEach((doc) {
            final data = doc.data() as Map<String, dynamic>;
            print('   Job ${doc.id}: status="${data['status']}", subCategory=${data['subCategory']}');
          });
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final jobs = snapshot.data?.docs ?? [];

        if (jobs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.work_off,
                  size: 64,
                  color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No pending jobs',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: jobs.length,
          itemBuilder: (context, index) {
            final jobDoc = jobs[index];
            final jobData = jobDoc.data() as Map<String, dynamic>;
            final jobId = jobDoc.id;

            return _buildJobCard(jobData, jobId, false);
          },
        );
      },
    );
  }
  Future<void> requestNotificationPermission() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('🔔 Notification permission granted');
    } else {
      debugPrint('❌ Notification permission denied');
    }
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📩 Foreground message received');
      debugPrint('Title: ${message.notification?.title}');
      debugPrint('Body: ${message.notification?.body}');
    });

  }
  Widget _buildAssignedJobsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('job_details')
          .where('status', whereIn: ['assigned', 'in_progress', 'completed'])
          .snapshots(),
      builder: (context, snapshot) {
        // Debug logging
        print('📊 Assigned Jobs - Connection State: ${snapshot.connectionState}');
        if (snapshot.hasError) {
          print('❌ Assigned Jobs Error: ${snapshot.error}');
        }
        if (snapshot.hasData) {
          print('✅ Assigned Jobs Count: ${snapshot.data?.docs.length}');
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
                  Text(
                    'Error loading assigned jobs',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red[700]),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final jobs = snapshot.data?.docs ?? [];

        if (jobs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.assignment_turned_in,
                  size: 64,
                  color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No assigned jobs',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: jobs.length,
          itemBuilder: (context, index) {
            final jobDoc = jobs[index];
            final jobData = jobDoc.data() as Map<String, dynamic>;
            final jobId = jobDoc.id;

            return _buildJobCard(jobData, jobId, true);
          },
        );
      },
    );
  }

  Widget _buildAllJobsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('job_details').snapshots(),
      builder: (context, snapshot) {
        // Debug logging
        print('📊 All Jobs - Connection State: ${snapshot.connectionState}');
        if (snapshot.hasError) {
          print('❌ All Jobs Error: ${snapshot.error}');
        }
        if (snapshot.hasData) {
          print('✅ All Jobs Count: ${snapshot.data?.docs.length}');
          // Log each job's status
          snapshot.data?.docs.forEach((doc) {
            final data = doc.data() as Map<String, dynamic>;
            print('   Job ${doc.id}: status="${data['status']}", category=${data['skillCategory']}');
          });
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
                  Text(
                    'Error loading jobs',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red[700]),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final jobs = snapshot.data?.docs ?? [];

        if (jobs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.inbox,
                  size: 64,
                  color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No jobs in database',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: jobs.length,
          itemBuilder: (context, index) {
            final jobDoc = jobs[index];
            final jobData = jobDoc.data() as Map<String, dynamic>;
            final jobId = jobDoc.id;
            final status = jobData['status'] ?? 'unknown';
            final isAssigned = status == 'assigned' || status == 'in_progress' || status == 'completed';

            return _buildJobCard(jobData, jobId, isAssigned);
          },
        );
      },
    );
  }

  Widget _buildJobCard(Map<String, dynamic> jobData, String jobId, bool isAssigned) {
    final skillCategory = jobData['skillCategory'] ?? 'N/A';
    final subCategory = jobData['subCategory'] ?? 'N/A';
    final workers = jobData['workersRequired'] ?? jobData['workers'] ?? 0;
    final wage = jobData['wage'] ?? 0;
    final location = jobData['location'] as Map<String, dynamic>?;
    final address = location?['address'] ?? 'N/A';
    final status = jobData['status'] ?? 'searching';
    final assignedWorkers = jobData['assignedWorkers'] as List<dynamic>?;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showJobDetails(jobData, jobId),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(status, context).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      status.toUpperCase(),
                      style: TextStyle(
                        color: _getStatusColor(status, context),
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.work, color: Theme.of(context).colorScheme.primary),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                subCategory,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                skillCategory,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                ),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Icon(Icons.group, size: 16, color: Theme.of(context).textTheme.bodySmall?.color),
                  const SizedBox(width: 4),
                  Text('$workers workers', style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color)),
                  const SizedBox(width: 16),
                  Icon(Icons.currency_rupee, size: 16, color: Theme.of(context).textTheme.bodySmall?.color),
                  const SizedBox(width: 4),
                  Text('₹$wage', style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.location_on, size: 16, color: Theme.of(context).textTheme.bodySmall?.color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      address,
                      style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (isAssigned && assignedWorkers != null && assignedWorkers.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.person_pin_circle, size: 16, color: Colors.green[600]),
                    const SizedBox(width: 4),
                    Text(
                      '${assignedWorkers.length} worker(s) assigned',
                      style: TextStyle(color: Colors.green[600], fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (!isAssigned)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _navigateToWorkerSelection(jobId, jobData),
                    icon: const Icon(Icons.person_add),
                    label: const Text('Assign Workers'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showAssignedWorkers(jobId, assignedWorkers ?? []),
                    icon: const Icon(Icons.visibility),
                    label: const Text('View Assigned Workers'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status, BuildContext context) {
    switch (status) {
      case 'searching':
        return Colors.orange;
      case 'pending_review':
        return Colors.red;
      case 'assigned':
        return Colors.blue;
      case 'in_progress':
        return Colors.green;
      case 'completed':
        return Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6) ?? Colors.grey;
      default:
        return Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6) ?? Colors.grey;
    }
  }

  void _showJobDetails(Map<String, dynamic> jobData, String jobId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  jobData['subCategory'] ?? 'N/A',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  jobData['skillCategory'] ?? 'N/A',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                  ),
                ),
                const Divider(height: 32),
                _buildDetailRow('Workers Required', '${jobData['workersRequired'] ?? jobData['workers'] ?? 0}'),
                _buildDetailRow('Wage', '₹${jobData['wage'] ?? 0}'),
                _buildDetailRow('Payment Terms', jobData['paymentTerms'] ?? 'N/A'),
                _buildDetailRow('Status', jobData['status'] ?? 'N/A'),
                if (jobData['description'] != null && jobData['description'].toString().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('Description:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(jobData['description']),
                ],
                const SizedBox(height: 24),
                if (jobData['status'] == 'searching')
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _navigateToWorkerSelection(jobId, jobData);
                      },
                      icon: const Icon(Icons.person_add),
                      label: const Text('Assign Workers'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.light
                    ? Colors.grey[700]
                    : Colors.grey[400],
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToWorkerSelection(String jobId, Map<String, dynamic> jobData) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WorkerSelectionScreen(jobId: jobId, jobData: jobData),
      ),
    );
  }

  void _showAssignedWorkers(String jobId, List<dynamic> workerIds) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assigned Workers'),
        content: FutureBuilder<List<Map<String, dynamic>>>(
          future: _fetchWorkerDetails(workerIds.cast<String>()),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Text('Error: ${snapshot.error}');
            }

            final workers = snapshot.data ?? [];

            if (workers.isEmpty) {
              return const Text('No workers assigned');
            }

            return SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: workers.length,
                itemBuilder: (context, index) {
                  final worker = workers[index];
                  final name = worker['name'] ?? 'Unknown';
                  final phone = worker['phoneNumber'] ?? worker['phone'] ?? 'N/A';
                  final profilePicUrl = worker['profilePicUrl'] as String?;
                  final aadhaarUrls = (worker['aadhaarUrls'] as List<dynamic>?) ?? [];
                  final panUrls = (worker['panUrls'] as List<dynamic>?) ?? [];
                  final address = worker['address'] ?? 'N/A';

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // Profile Picture
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                                    width: 2,
                                  ),
                                ),
                                child: ClipOval(
                                  child: profilePicUrl != null && profilePicUrl.isNotEmpty
                                      ? Image.network(
                                          profilePicUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return Container(
                                              color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                                              child: Icon(
                                                Icons.person,
                                                size: 24,
                                                color: Theme.of(context).colorScheme.primary,
                                              ),
                                            );
                                          },
                                        )
                                      : Container(
                                          color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                                          child: Icon(
                                            Icons.person,
                                            size: 24,
                                            color: Theme.of(context).colorScheme.primary,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(Icons.phone, size: 12, color: Colors.grey[600]),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            phone,
                                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.location_on, size: 12, color: Colors.grey[600]),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  address,
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Verification Status
                          Row(
                            children: [
                              if (aadhaarUrls.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.verified, size: 12, color: Colors.green[700]),
                                      const SizedBox(width: 2),
                                      Text(
                                        'Aadhaar',
                                        style: TextStyle(fontSize: 10, color: Colors.green[700]),
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(width: 6),
                              if (panUrls.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.verified, size: 12, color: Colors.blue[700]),
                                      const SizedBox(width: 2),
                                      Text(
                                        'PAN',
                                        style: TextStyle(fontSize: 10, color: Colors.blue[700]),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchWorkerDetails(List<String> workerIds) async {
    final List<Map<String, dynamic>> workers = [];

    for (final workerId in workerIds) {
      try {
        final doc = await _firestore.collection('users').doc(workerId).get();
        if (doc.exists) {
          final userData = doc.data() as Map<String, dynamic>;
          workers.add({
            ...userData,
            'id': workerId,
            'phoneNumber': userData['phoneNumber'] ?? userData['phone'],
            'aadhaarUrls': userData['aadhaarUrls'] ?? [],
            'panUrls': userData['panUrls'] ?? [],
          });
        }
      } catch (e) {
        debugPrint('Error fetching worker $workerId: $e');
      }
    }

    return workers;
  }
}

// Worker Selection Screen
class WorkerSelectionScreen extends StatefulWidget {
  final String jobId;
  final Map<String, dynamic> jobData;

  const WorkerSelectionScreen({
    Key? key,
    required this.jobId,
    required this.jobData,
  }) : super(key: key);

  @override
  State<WorkerSelectionScreen> createState() => _WorkerSelectionScreenState();
}

class _WorkerSelectionScreenState extends State<WorkerSelectionScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Set<String> _selectedWorkers = {};
  bool _isAssigning = false;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final requiredWorkers = widget.jobData['workers'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Workers'),
        actions: [
          if (_selectedWorkers.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Chip(
                  label: Text('${_selectedWorkers.length}/$requiredWorkers'),
                  backgroundColor: _selectedWorkers.length == requiredWorkers
                      ? Colors.green
                      : Theme.of(context).colorScheme.primaryContainer,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search workers...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore.collection('users').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final workers = snapshot.data?.docs ?? [];

                // Filter workers based on search query
                final filteredWorkers = workers.where((doc) {
                  if (_searchQuery.isEmpty) return true;
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final phone = (data['phoneNumber'] ?? '').toString().toLowerCase();
                  return name.contains(_searchQuery) || phone.contains(_searchQuery);
                }).toList();

                if (filteredWorkers.isEmpty) {
                  return const Center(child: Text('No workers available'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredWorkers.length,
                  itemBuilder: (context, index) {
                    final workerDoc = filteredWorkers[index];
                    final workerData = workerDoc.data() as Map<String, dynamic>;
                    final workerId = workerDoc.id;
                    final isSelected = _selectedWorkers.contains(workerId);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: CheckboxListTile(
                        value: isSelected,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _selectedWorkers.add(workerId);
                            } else {
                              _selectedWorkers.remove(workerId);
                            }
                          });
                        },
                        title: Text(workerData['name'] ?? 'Unknown'),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (workerData['phoneNumber'] != null)
                              Text('📞 ${workerData['phoneNumber']}'),
                            if (workerData['skills'] != null && (workerData['skills'] as List).isNotEmpty)
                              Text('🔧 ${_getSkillsDisplay(workerData['skills'] as List)}'),
                          ],
                        ),
                        secondary: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: (workerData['profilePicUrl'] as String?)?.isNotEmpty == true
                                ? Image.network(
                                    workerData['profilePicUrl'] as String,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        color: Theme.of(context).colorScheme.primaryContainer,
                                        child: Center(
                                          child: Text(
                                            (workerData['name'] ?? 'U')[0].toUpperCase(),
                                            style: TextStyle(
                                              color: Theme.of(context).colorScheme.primary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  )
                                : Container(
                                    color: Theme.of(context).colorScheme.primaryContainer,
                                    child: Center(
                                      child: Text(
                                        (workerData['name'] ?? 'U')[0].toUpperCase(),
                                        style: TextStyle(
                                          color: Theme.of(context).colorScheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            onPressed: _selectedWorkers.isEmpty || _isAssigning
                ? null
                : _assignWorkers,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            child: _isAssigning
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text('Assign ${_selectedWorkers.length} Worker(s)'),
          ),
        ),
      ),
    );
  }

  Future<void> _assignWorkers() async {
    setState(() => _isAssigning = true);

    try {
      // Update job status and assigned workers
      await _firestore.collection('job_details').doc(widget.jobId).update({
        'status': 'assigned',
        'assignedWorkers': _selectedWorkers.toList(),
        'assignedAt': FieldValue.serverTimestamp(),
        'workersAssigned': _selectedWorkers.length,

        // 🔥 CHAT ENABLED HERE
        'chatEnabled': true,
      });

      print('✅ Job $widget.jobId updated with assigned workers');

      // --- Notification Logic Start ---
      // Fetch job details to get employerId and job info
      final jobDoc = await _firestore.collection('job_details').doc(widget.jobId).get();
      final jobData = jobDoc.data();

      if (jobData != null) {
        final employerId = jobData['employerId'] as String?;
        final jobTitle = (jobData['subCategory'] ?? 'Job') as String;

        print('📢 Sending notifications for job: $jobTitle (employerId: $employerId)');

        // Notify employer
        if (employerId != null && employerId.isNotEmpty) {
          try {
            print('🔍 Looking for employer with ID: $employerId');

            // Try to fetch from companies_users collection
            final employerDoc = await _firestore
                .collection('companies_users')
                .doc(employerId)
                .get();

            print('📄 Employer doc exists: ${employerDoc.exists}');

            if (employerDoc.exists) {
              final employerData = employerDoc.data();
              print('📋 Employer data keys: ${employerData?.keys.toList()}');

              final employerToken = employerData?['fcmToken'] as String?;
              print('🔑 Employer FCM token: ${employerToken != null ? '✅ Found' : '❌ Not found'}');

              if (employerToken != null && employerToken.isNotEmpty) {
                await sendPushNotification(
                  employerToken,
                  'Workers Assigned',
                  'Workers have been assigned to your job: $jobTitle',
                );
                print('✅ Employer notification sent to $employerId');
              } else {
                print('⚠️ Employer FCM token not found for $employerId');
                print('⚠️ Available employer data: $employerData');
              }
            } else {
              print('❌ Employer document not found in companies_users for $employerId');
              // Try alternative collections if companies_users doesn't work
              try {
                final altDoc = await _firestore.collection('users').doc(employerId).get();
                if (altDoc.exists) {
                  final altData = altDoc.data();
                  final altToken = altData?['fcmToken'] as String?;
                  if (altToken != null && altToken.isNotEmpty) {
                    await sendPushNotification(
                      altToken,
                      'Workers Assigned',
                      'Workers have been assigned to your job: $jobTitle',
                    );
                    print('✅ Employer notification sent from users collection');
                  }
                }
              } catch (altE) {
                print('⚠️ Alternative employer lookup failed: $altE');
              }
            }
          } catch (e) {
            print('❌ Error sending employer notification: $e');
          }
        }

        // Notify assigned workers
        for (final userId in _selectedWorkers) {
          try {
            final workerDoc = await _firestore
                .collection('users')
                .doc(userId)
                .get();

            final workerData = workerDoc.data();
            final workerToken = workerData?['fcmToken'] as String?;

            if (workerToken != null && workerToken.isNotEmpty) {
              await sendPushNotification(
                workerToken,
                'You have been assigned a job',
                'You have been assigned to: $jobTitle',
              );
              print('✅ Worker notification sent to $userId');
            } else {
              print('⚠️ Worker FCM token not found for $userId');
            }
          } catch (e) {
            print('❌ Error sending worker notification for $userId: $e');
          }
        }
      } else {
        print('⚠️ Job data not found for $widget.jobId');
      }
      // --- Notification Logic End ---

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Workers assigned successfully!',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 3),
        ),
      );

      // Navigate back to admin dashboard after showing success message
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          Navigator.pop(context);
        }
      });
    } catch (e) {
      print('❌ Error in _assignWorkers: $e');
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Error assigning workers: $e',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isAssigning = false);
      }
    }
  }

  // Dummy function for sending push notifications
  Future<void> sendPushNotification(
      String token, String title, String body) async {
    final callable =
    FirebaseFunctions.instance.httpsCallable('sendPushNotification');

    await callable.call({
      'token': token,
      'title': title,
      'body': body,
    });
  }


  String _getSkillsDisplay(List skills) {
    if (skills.isEmpty) return '';
    try {
      final skillList = <String>[];
      for (var skill in skills) {
        if (skill is Map<String, dynamic>) {
          final subCategories = skill['subCategories'] as List?;
          if (subCategories != null && subCategories.isNotEmpty) {
            skillList.addAll(subCategories.cast<String>());
          }
        }
      }
      return skillList.isNotEmpty ? skillList.join(', ') : '';
    } catch (e) {
      return '';
    }
  }
  }
