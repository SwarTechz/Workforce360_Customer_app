// Support State
import 'package:equatable/equatable.dart';
import '../../../data/models/support_ticket_model.dart';

abstract class SupportState extends Equatable {
  const SupportState();

  @override
  List<Object?> get props => [];
}

/// Initial state
class SupportInitial extends SupportState {}

/// Loading state
class SupportLoading extends SupportState {}

/// Loaded state with tickets
class SupportLoaded extends SupportState {
  final List<SupportTicket> tickets;
  final Map<String, int> stats;

  const SupportLoaded({
    required this.tickets,
    required this.stats,
  });

  @override
  List<Object?> get props => [tickets, stats];

  SupportLoaded copyWith({
    List<SupportTicket>? tickets,
    Map<String, int>? stats,
  }) {
    return SupportLoaded(
      tickets: tickets ?? this.tickets,
      stats: stats ?? this.stats,
    );
  }
}

/// Creating ticket state
class SupportTicketCreating extends SupportState {}

/// Ticket created successfully
class SupportTicketCreated extends SupportState {
  final String ticketId;
  final String message;

  const SupportTicketCreated({
    required this.ticketId,
    required this.message,
  });

  @override
  List<Object?> get props => [ticketId, message];
}

/// Loading single ticket details
class SupportTicketDetailsLoading extends SupportState {}

/// Single ticket details loaded
class SupportTicketDetailsLoaded extends SupportState {
  final SupportTicket ticket;

  const SupportTicketDetailsLoaded(this.ticket);

  @override
  List<Object?> get props => [ticket];
}

/// Error state
class SupportError extends SupportState {
  final String message;

  const SupportError(this.message);

  @override
  List<Object?> get props => [message];
}

