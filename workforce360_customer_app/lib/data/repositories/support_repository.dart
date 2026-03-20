// data/repositories/support_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/support_ticket_model.dart';

class SupportRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'support_tickets';

  // Create a new support ticket
  Future<String> createTicket(SupportTicket ticket) async {
    try {
      final docRef = await _firestore.collection(_collection).add(ticket.toFirestore());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create support ticket: $e');
    }
  }

  // Get all tickets for a company
  Future<List<SupportTicket>> getTicketsByCompanyId(String companyId) async {
    try {
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('companyId', isEqualTo: companyId)
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => SupportTicket.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch support tickets: $e');
    }
  }

  // Get a single ticket by ID
  Future<SupportTicket?> getTicketById(String ticketId) async {
    try {
      final docSnapshot = await _firestore.collection(_collection).doc(ticketId).get();
      if (docSnapshot.exists) {
        return SupportTicket.fromFirestore(docSnapshot);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch ticket: $e');
    }
  }

  // Stream tickets for real-time updates
  Stream<List<SupportTicket>> streamTicketsByCompanyId(String companyId) {
    return _firestore
        .collection(_collection)
        .where('companyId', isEqualTo: companyId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => SupportTicket.fromFirestore(doc))
            .toList());
  }

  // Update ticket status (used by admin, but customer can see updates)
  Future<void> updateTicketStatus(String ticketId, TicketStatus status) async {
    try {
      await _firestore.collection(_collection).doc(ticketId).update({
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update ticket status: $e');
    }
  }

  // Get ticket statistics for a company
  Future<Map<String, int>> getTicketStats(String companyId) async {
    try {
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('companyId', isEqualTo: companyId)
          .get();

      int open = 0;
      int inProgress = 0;
      int resolved = 0;
      int closed = 0;

      for (var doc in querySnapshot.docs) {
        final ticket = SupportTicket.fromFirestore(doc);
        switch (ticket.status) {
          case TicketStatus.open:
            open++;
            break;
          case TicketStatus.inProgress:
            inProgress++;
            break;
          case TicketStatus.resolved:
            resolved++;
            break;
          case TicketStatus.closed:
            closed++;
            break;
        }
      }

      return {
        'open': open,
        'inProgress': inProgress,
        'resolved': resolved,
        'closed': closed,
        'total': querySnapshot.docs.length,
      };
    } catch (e) {
      throw Exception('Failed to fetch ticket stats: $e');
    }
  }
}

