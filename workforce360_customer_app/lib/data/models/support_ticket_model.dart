// data/models/support_ticket_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum TicketCategory {
  technical,
  billing,
  jobIssue,
  accountIssue,
  other,
}

enum TicketPriority {
  low,
  medium,
  high,
  urgent,
}

enum TicketStatus {
  open,
  inProgress,
  resolved,
  closed,
}

class SupportTicket {
  final String? id;
  final String companyId;
  final String companyName;
  final String subject;
  final String description;
  final TicketCategory category;
  final TicketPriority priority;
  final TicketStatus status;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? adminResponse;
  final DateTime? respondedAt;
  final List<String> attachmentUrls;

  SupportTicket({
    this.id,
    required this.companyId,
    required this.companyName,
    required this.subject,
    required this.description,
    required this.category,
    required this.priority,
    this.status = TicketStatus.open,
    required this.createdAt,
    this.updatedAt,
    this.adminResponse,
    this.respondedAt,
    this.attachmentUrls = const [],
  });

  factory SupportTicket.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SupportTicket(
      id: doc.id,
      companyId: data['companyId'] ?? '',
      companyName: data['companyName'] ?? '',
      subject: data['subject'] ?? '',
      description: data['description'] ?? '',
      category: _categoryFromString(data['category']),
      priority: _priorityFromString(data['priority']),
      status: _statusFromString(data['status']),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      adminResponse: data['adminResponse'],
      respondedAt: (data['respondedAt'] as Timestamp?)?.toDate(),
      attachmentUrls: List<String>.from(data['attachmentUrls'] ?? []),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'companyId': companyId,
      'companyName': companyName,
      'subject': subject,
      'description': description,
      'category': category.name,
      'priority': priority.name,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'adminResponse': adminResponse,
      'respondedAt': respondedAt != null ? Timestamp.fromDate(respondedAt!) : null,
      'attachmentUrls': attachmentUrls,
    };
  }

  static TicketCategory _categoryFromString(String? category) {
    switch (category) {
      case 'technical':
        return TicketCategory.technical;
      case 'billing':
        return TicketCategory.billing;
      case 'jobIssue':
        return TicketCategory.jobIssue;
      case 'accountIssue':
        return TicketCategory.accountIssue;
      default:
        return TicketCategory.other;
    }
  }

  static TicketPriority _priorityFromString(String? priority) {
    switch (priority) {
      case 'low':
        return TicketPriority.low;
      case 'medium':
        return TicketPriority.medium;
      case 'high':
        return TicketPriority.high;
      case 'urgent':
        return TicketPriority.urgent;
      default:
        return TicketPriority.medium;
    }
  }

  static TicketStatus _statusFromString(String? status) {
    switch (status) {
      case 'open':
        return TicketStatus.open;
      case 'inProgress':
        return TicketStatus.inProgress;
      case 'resolved':
        return TicketStatus.resolved;
      case 'closed':
        return TicketStatus.closed;
      default:
        return TicketStatus.open;
    }
  }

  SupportTicket copyWith({
    String? id,
    String? companyId,
    String? companyName,
    String? subject,
    String? description,
    TicketCategory? category,
    TicketPriority? priority,
    TicketStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? adminResponse,
    DateTime? respondedAt,
    List<String>? attachmentUrls,
  }) {
    return SupportTicket(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      companyName: companyName ?? this.companyName,
      subject: subject ?? this.subject,
      description: description ?? this.description,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      adminResponse: adminResponse ?? this.adminResponse,
      respondedAt: respondedAt ?? this.respondedAt,
      attachmentUrls: attachmentUrls ?? this.attachmentUrls,
    );
  }
}

// Extension for category display
extension TicketCategoryExtension on TicketCategory {
  String get displayName {
    switch (this) {
      case TicketCategory.technical:
        return 'Technical Issue';
      case TicketCategory.billing:
        return 'Billing & Payments';
      case TicketCategory.jobIssue:
        return 'Job Related';
      case TicketCategory.accountIssue:
        return 'Account Issue';
      case TicketCategory.other:
        return 'Other';
    }
  }
}

// Extension for priority display
extension TicketPriorityExtension on TicketPriority {
  String get displayName {
    switch (this) {
      case TicketPriority.low:
        return 'Low';
      case TicketPriority.medium:
        return 'Medium';
      case TicketPriority.high:
        return 'High';
      case TicketPriority.urgent:
        return 'Urgent';
    }
  }

  Color get color {
    switch (this) {
      case TicketPriority.low:
        return Colors.green;
      case TicketPriority.medium:
        return Colors.orange;
      case TicketPriority.high:
        return Colors.deepOrange;
      case TicketPriority.urgent:
        return Colors.red;
    }
  }
}

// Extension for status display
extension TicketStatusExtension on TicketStatus {
  String get displayName {
    switch (this) {
      case TicketStatus.open:
        return 'Open';
      case TicketStatus.inProgress:
        return 'In Progress';
      case TicketStatus.resolved:
        return 'Resolved';
      case TicketStatus.closed:
        return 'Closed';
    }
  }

  Color get color {
    switch (this) {
      case TicketStatus.open:
        return Colors.blue;
      case TicketStatus.inProgress:
        return Colors.orange;
      case TicketStatus.resolved:
        return Colors.green;
      case TicketStatus.closed:
        return Colors.grey;
    }
  }
}

