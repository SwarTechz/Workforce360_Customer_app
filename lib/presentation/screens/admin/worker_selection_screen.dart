import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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
  final Set<String> _selectedWorkerIds = {};
  bool _isAssigning = false;

  @override
  Widget build(BuildContext context) {
    final jobSkillCategory = widget.jobData['skillCategory'] ?? '';
    final jobSubCategory = widget.jobData['subCategory'] ?? '';
    final workersRequired = widget.jobData['workersRequired'] ?? 1;

    return PopScope(
      canPop: _selectedWorkerIds.isEmpty,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && _selectedWorkerIds.isNotEmpty) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Discard Changes?'),
              content: Text(
                'You have selected ${_selectedWorkerIds.length} worker(s). '
                'Are you sure you want to discard this selection?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('No, Keep Selection'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Yes, Discard'),
                ),
              ],
            ),
          );
          if (confirm == true && context.mounted) {
            Navigator.pop(context);
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Select Workers'),
          elevation: 0,
          actions: [
            if (_selectedWorkerIds.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Center(
                  child: Text(
                    '${_selectedWorkerIds.length}/${_selectedWorkerIds.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            // Job Summary
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Job: $jobSubCategory',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Category: $jobSkillCategory',
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Workers Required: $workersRequired',
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Workers List
            Expanded(
              child: _buildWorkersList(jobSkillCategory, jobSubCategory),
            ),
          ],
        ),
        bottomNavigationBar: _selectedWorkerIds.isNotEmpty
            ? Container(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton.icon(
                  onPressed: _isAssigning ? null : _assignWorkersToJob,
                  icon: const Icon(Icons.check),
                  label: Text(
                    _isAssigning
                        ? 'Assigning...'
                        : 'Assign ${_selectedWorkerIds.length} Worker(s)',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildWorkersList(String jobSkillCategory, String jobSubCategory) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('users')
          .where('skills', arrayContains: {'category': jobSkillCategory})
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Colors.red[400],
                ),
                const SizedBox(height: 16),
                Text('Error: ${snapshot.error}'),
              ],
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final workers = snapshot.data?.docs ?? [];

        if (workers.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.person_off,
                  size: 64,
                  color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                const Text('No workers found for this skill'),
                const SizedBox(height: 8),
                Text(
                  'Skill: $jobSkillCategory',
                  style: TextStyle(
                    color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: workers.length,
          itemBuilder: (context, index) {
            final workerDoc = workers[index];
            final workerId = workerDoc.id;
            final workerData = workerDoc.data() as Map<String, dynamic>;

            return _buildWorkerCard(
              workerId,
              workerData,
              jobSkillCategory,
              jobSubCategory,
            );
          },
        );
      },
    );
  }

  Widget _buildWorkerCard(
    String workerId,
    Map<String, dynamic> workerData,
    String jobSkillCategory,
    String jobSubCategory,
  ) {
    final name = workerData['name'] ?? 'Unknown';
    final phone = workerData['phoneNumber'] ?? 'N/A';
    final profilePicUrl = workerData['profilePicUrl'] as String?;
    final address = workerData['address'] ?? 'N/A';
    final skills = (workerData['skills'] as List<dynamic>?) ?? [];
    final aadhaarUrls = (workerData['aadhaarUrls'] as List<dynamic>?) ?? [];
    final panUrls = (workerData['panUrls'] as List<dynamic>?) ?? [];
    final certificateUrls = (workerData['certificateUrls'] as List<dynamic>?) ?? [];

    // Find matching skill
    Map<String, dynamic>? matchingSkill;
    for (var skill in skills) {
      final skillMap = skill as Map<String, dynamic>;
      if (skillMap['category'] == jobSkillCategory) {
        matchingSkill = skillMap;
        break;
      }
    }

    final isVerified = aadhaarUrls.isNotEmpty && panUrls.isNotEmpty;
    final isSelected = _selectedWorkerIds.contains(workerId);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      elevation: isSelected ? 4 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isSelected
            ? BorderSide(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              )
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            if (isSelected) {
              _selectedWorkerIds.remove(workerId);
            } else {
              _selectedWorkerIds.add(workerId);
            }
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with profile, name, and checkbox
              Row(
                children: [
                  // Profile Picture
                  Container(
                    width: 60,
                    height: 60,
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
                                    size: 30,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                );
                              },
                            )
                          : Container(
                              color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                              child: Icon(
                                Icons.person,
                                size: 30,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Name and Phone
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.phone, size: 14, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                phone,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Checkbox
                  Checkbox(
                    value: isSelected,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          _selectedWorkerIds.add(workerId);
                        } else {
                          _selectedWorkerIds.remove(workerId);
                        }
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              // Verification Status
              Row(
                children: [
                  if (aadhaarUrls.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, size: 14, color: Colors.green[700]),
                          const SizedBox(width: 4),
                          Text(
                            'Aadhaar',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(width: 8),
                  if (panUrls.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, size: 14, color: Colors.blue[700]),
                          const SizedBox(width: 4),
                          Text(
                            'PAN',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (certificateUrls.isNotEmpty)
                    ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.purple.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.card_giftcard, size: 14, color: Colors.purple[700]),
                            const SizedBox(width: 4),
                            Text(
                              'Cert',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.purple[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  const Spacer(),
                  if (!isVerified)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning, size: 14, color: Colors.red[700]),
                          const SizedBox(width: 4),
                          Text(
                            'Not Verified',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              // Location and Address
              Row(
                children: [
                  Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      address,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (matchingSkill != null) ...[
                const SizedBox(height: 12),
                // Skill Details
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Skill: ${matchingSkill['subCategories']?.first ?? 'General'}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.school, size: 12, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text(
                            'Experience: ${matchingSkill['years']}y ${matchingSkill['months']}m',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                          const Spacer(),
                          Icon(Icons.card_giftcard, size: 12, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text(
                            'Tier: ${matchingSkill['tier']}',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.trending_up, size: 12, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text(
                            'Rate: ${matchingSkill['wage']}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[700],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _assignWorkersToJob() async {
    if (_selectedWorkerIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one worker')),
      );
      return;
    }

    setState(() {
      _isAssigning = true;
    });

    try {
      // Update job_details document with assigned workers
      await _firestore.collection('job_details').doc(widget.jobId).update({
        'assignedWorkerIds': List.from(_selectedWorkerIds),
        'workersAssigned': _selectedWorkerIds.length,
        'status': 'assigned',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Also update job_posts document
      await _firestore.collection('job_posts').doc(widget.jobId).update({
        'assignedWorkers': List.from(_selectedWorkerIds),
        'workers': _selectedWorkerIds.length,
        'status': 'assigned',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Successfully assigned ${_selectedWorkerIds.length} worker(s) to the job!',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );

      // Pop back to dashboard
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          Navigator.pop(context, true);
        }
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error assigning workers: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAssigning = false;
        });
      }
    }
  }
}

