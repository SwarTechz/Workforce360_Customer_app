import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../data/models/block_record_model.dart';
import '../../../data/repositories/block_history_repository.dart';

class BlockHistoryPage extends StatefulWidget {
  final String companyId;

  const BlockHistoryPage({Key? key, required this.companyId}) : super(key: key);

  @override
  State<BlockHistoryPage> createState() => _BlockHistoryPageState();
}

class _BlockHistoryPageState extends State<BlockHistoryPage> {
  final BlockHistoryRepository _repository = BlockHistoryRepository();
  bool _isLoading = true;
  List<BlockRecord> _blockRecords = [];
  AccountStatus _currentStatus = AccountStatus.active;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBlockHistory();
  }

  Future<void> _loadBlockHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final records = await _repository.getBlockHistory(widget.companyId);
      final status = await _repository.getAccountStatus(widget.companyId);

      setState(() {
        _blockRecords = records;
        _currentStatus = status;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime date) {
    return DateFormat('MMM dd, yyyy - hh:mm a').format(date);
  }

  Color _getStatusColor(AccountStatus status) {
    switch (status) {
      case AccountStatus.active:
        return Colors.green;
      case AccountStatus.blocked:
        return Colors.red;
      case AccountStatus.suspended:
        return Colors.orange;
      case AccountStatus.underReview:
        return Colors.blue;
    }
  }

  IconData _getReasonIcon(BlockReason reason) {
    switch (reason) {
      case BlockReason.fraudIndustry:
        return Icons.warning;
      case BlockReason.incompletePayment:
        return Icons.payment;
      case BlockReason.disciplinaryAction:
        return Icons.gavel;
      case BlockReason.documentFraud:
        return Icons.description;
      case BlockReason.workerComplaints:
        return Icons.report_problem;
      case BlockReason.contractViolation:
        return Icons.assignment_late;
      case BlockReason.safetyViolations:
        return Icons.health_and_safety;
      case BlockReason.legalIssues:
        return Icons.policy;
      case BlockReason.suspiciousActivity:
        return Icons.error_outline;
      case BlockReason.other:
        return Icons.info_outline;
    }
  }

  Color _getReasonColor(BlockReason reason) {
    switch (reason) {
      case BlockReason.fraudIndustry:
      case BlockReason.documentFraud:
        return Colors.red[700]!;
      case BlockReason.incompletePayment:
        return Colors.orange[700]!;
      case BlockReason.disciplinaryAction:
      case BlockReason.contractViolation:
        return Colors.deepOrange[700]!;
      case BlockReason.workerComplaints:
        return Colors.amber[800]!;
      case BlockReason.safetyViolations:
        return Colors.red[800]!;
      case BlockReason.legalIssues:
        return Colors.purple[700]!;
      case BlockReason.suspiciousActivity:
        return Colors.deepPurple[700]!;
      case BlockReason.other:
        return Colors.grey[700]!;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Block History'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadBlockHistory,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? _buildErrorView()
              : RefreshIndicator(
                  onRefresh: _loadBlockHistory,
                  child: Column(
                    children: [
                      _buildStatusHeader(),
                      Expanded(
                        child: _blockRecords.isEmpty
                            ? _buildEmptyState()
                            : _buildBlockList(),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildStatusHeader() {
    final theme = Theme.of(context);
    final statusColor = _getStatusColor(_currentStatus);
    final isBlocked = _currentStatus == AccountStatus.blocked;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.1),
        border: Border(
          bottom: BorderSide(
            color: statusColor.withValues(alpha: 0.3),
            width: 2,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isBlocked ? Icons.block : Icons.check_circle,
                color: statusColor,
                size: 28,
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current Status',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                    ),
                  ),
                  Text(
                    _currentStatus.displayName,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_blockRecords.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem(
                  'Total Blocks',
                  _blockRecords.length.toString(),
                  Icons.history,
                ),
                _buildStatItem(
                  'Active',
                  _blockRecords.where((r) => r.isActive).length.toString(),
                  Icons.block,
                ),
                _buildStatItem(
                  'Resolved',
                  _blockRecords.where((r) => !r.isActive && r.unblockedAt != null).length.toString(),
                  Icons.check_circle_outline,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 20, color: Colors.grey[600]),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 80,
            color: Colors.green[300],
          ),
          const SizedBox(height: 16),
          Text(
            'No Blocks Recorded',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your account is in good standing',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlockList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _blockRecords.length,
      itemBuilder: (context, index) {
        final record = _blockRecords[index];
        return _buildBlockCard(record);
      },
    );
  }

  Widget _buildBlockCard(BlockRecord record) {
    final theme = Theme.of(context);
    final reasonColor = _getReasonColor(record.reason);
    final isActive = record.isActive;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isActive ? Colors.red.withValues(alpha: 0.5) : Colors.grey.withValues(alpha: 0.2),
          width: isActive ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with reason and status
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: reasonColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getReasonIcon(record.reason),
                    color: reasonColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.reason.displayName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: reasonColor,
                        ),
                      ),
                      if (record.customReason != null)
                        Text(
                          record.customReason!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isActive ? Colors.red : Colors.green,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isActive ? 'ACTIVE' : 'RESOLVED',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            // Description
            if (record.description != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  record.description!,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Block information
            _buildInfoRow(Icons.event, 'Blocked On', _formatDate(record.blockedAt)),
            const SizedBox(height: 8),
            _buildInfoRow(Icons.person, 'Blocked By', record.blockedBy),
            if (record.blockedByEmail != null) ...[
              const SizedBox(height: 8),
              _buildInfoRow(Icons.email, 'Email', record.blockedByEmail!),
            ],

            // Unblock information (if resolved)
            if (!isActive && record.unblockedAt != null) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _buildInfoRow(Icons.event_available, 'Unblocked On', _formatDate(record.unblockedAt!)),
              if (record.unblockedBy != null) ...[
                const SizedBox(height: 8),
                _buildInfoRow(Icons.person_outline, 'Unblocked By', record.unblockedBy!),
              ],
              if (record.unblockReason != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green[200]!),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 16, color: Colors.green[700]),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          record.unblockReason!,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.green[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 80,
              color: Colors.red[300],
            ),
            const SizedBox(height: 16),
            Text(
              'Error Loading Block History',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'An unknown error occurred',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadBlockHistory,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

