import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/block_record_model.dart';

class BlockHistoryRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get all block records for a company
  Future<List<BlockRecord>> getBlockHistory(String companyId) async {
    try {
      final snapshot = await _firestore
          .collection('block_history')
          .where('companyId', isEqualTo: companyId)
          .orderBy('blockedAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => BlockRecord.fromSnapshot(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to load block history: $e');
    }
  }

  /// Get active block record for a company (if any)
  Future<BlockRecord?> getActiveBlockRecord(String companyId) async {
    try {
      final snapshot = await _firestore
          .collection('block_history')
          .where('companyId', isEqualTo: companyId)
          .where('isActive', isEqualTo: true)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      return BlockRecord.fromSnapshot(snapshot.docs.first);
    } catch (e) {
      throw Exception('Failed to load active block record: $e');
    }
  }

  /// Stream of block records for a company (real-time updates)
  Stream<List<BlockRecord>> streamBlockHistory(String companyId) {
    return _firestore
        .collection('block_history')
        .where('companyId', isEqualTo: companyId)
        .orderBy('blockedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BlockRecord.fromSnapshot(doc))
            .toList());
  }

  /// Get the current account status from company document
  Future<AccountStatus> getAccountStatus(String companyId) async {
    try {
      final doc = await _firestore
          .collection('companies_users')
          .doc(companyId)
          .get();

      if (!doc.exists) {
        throw Exception('Company not found');
      }

      final data = doc.data()!;
      final statusString = data['status'] ?? 'active';
      return AccountStatus.fromString(statusString);
    } catch (e) {
      throw Exception('Failed to load account status: $e');
    }
  }

  /// Add a new block record (admin function)
  Future<void> addBlockRecord(BlockRecord record) async {
    try {
      await _firestore
          .collection('block_history')
          .doc(record.id)
          .set(record.toMap());
    } catch (e) {
      throw Exception('Failed to add block record: $e');
    }
  }

  /// Update an existing block record (admin function)
  Future<void> updateBlockRecord(String recordId, Map<String, dynamic> updates) async {
    try {
      await _firestore
          .collection('block_history')
          .doc(recordId)
          .update(updates);
    } catch (e) {
      throw Exception('Failed to update block record: $e');
    }
  }

  /// Get statistics about blocks
  Future<Map<String, dynamic>> getBlockStatistics(String companyId) async {
    try {
      final records = await getBlockHistory(companyId);

      final totalBlocks = records.length;
      final activeBlocks = records.where((r) => r.isActive).length;
      final resolvedBlocks = records.where((r) => !r.isActive && r.unblockedAt != null).length;

      // Count by reason
      final Map<BlockReason, int> blocksByReason = {};
      for (var record in records) {
        blocksByReason[record.reason] = (blocksByReason[record.reason] ?? 0) + 1;
      }

      return {
        'totalBlocks': totalBlocks,
        'activeBlocks': activeBlocks,
        'resolvedBlocks': resolvedBlocks,
        'blocksByReason': blocksByReason,
      };
    } catch (e) {
      throw Exception('Failed to get block statistics: $e');
    }
  }
}

