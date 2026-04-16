// Help & Support Screen - BLoC Version
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../logic/bloc/support/support_cubit.dart';
import '../../../logic/bloc/support/support_state.dart';
import '../../../data/models/support_ticket_model.dart';
import 'create_ticket_screen_bloc.dart';
import 'ticket_detail_screen.dart';

class HelpSupportPageBloc extends StatelessWidget {
  final String companyId;
  final String companyName;

  const HelpSupportPageBloc({
    super.key,
    required this.companyId,
    required this.companyName,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SupportCubit(companyId: companyId)..loadTickets(),
      child: _HelpSupportPageContent(companyName: companyName),
    );
  }
}

class _HelpSupportPageContent extends StatelessWidget {
  final String companyName;

  const _HelpSupportPageContent({required this.companyName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<SupportCubit>().refresh(),
          ),
        ],
      ),
      body: BlocConsumer<SupportCubit, SupportState>(
        listener: (context, state) {
          if (state is SupportError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          } else if (state is SupportTicketCreated) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is SupportLoading || state is SupportInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is SupportTicketCreating) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Creating ticket...'),
                ],
              ),
            );
          }

          if (state is SupportLoaded) {
            return _buildContent(context, state);
          }

          return const Center(child: Text('No support data available'));
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _navigateToCreateTicket(context),
        icon: const Icon(Icons.add),
        label: const Text('New Ticket'),
      ),
    );
  }

  Widget _buildContent(BuildContext context, SupportLoaded state) {
    return RefreshIndicator(
      onRefresh: () => context.read<SupportCubit>().refresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Stats Cards
            _buildStatsCards(state.stats),
            const SizedBox(height: 24),

            // Quick Actions
            _buildQuickActions(context),
            const SizedBox(height: 24),

            // Recent Tickets
            _buildTicketsSection(context, state.tickets),
            const SizedBox(height: 24),

            // FAQs
            _buildFAQsSection(),
            const SizedBox(height: 24),

            // Contact Support
            _buildContactSection(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCards(Map<String, int> stats) {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Open',
            stats['open'] ?? 0,
            Colors.blue,
            Icons.support_agent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'In Progress',
            stats['inProgress'] ?? 0,
            Colors.orange,
            Icons.pending_actions,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Resolved',
            stats['resolved'] ?? 0,
            Colors.green,
            Icons.check_circle,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, int count, Color color, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Actions',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionButton(
                    context,
                    'Create Ticket',
                    Icons.add_circle_outline,
                    Colors.blue,
                    () => _navigateToCreateTicket(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildQuickActionButton(
                    context,
                    'Call Support',
                    Icons.phone,
                    Colors.green,
                    () => _callSupport(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionButton(
    BuildContext context,
    String label,
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildTicketsSection(BuildContext context, List<SupportTicket> tickets) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your Tickets',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (tickets.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No support tickets yet'),
              ),
            ),
          )
        else
          ...tickets.take(5).map((ticket) => _buildTicketCard(context, ticket)),
        if (tickets.length > 5)
          TextButton(
            onPressed: () {
              // Navigate to all tickets page
            },
            child: const Text('View All Tickets'),
          ),
      ],
    );
  }

  Widget _buildTicketCard(BuildContext context, SupportTicket ticket) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: ticket.priority.color,
          child: Icon(
            _getTicketIcon(ticket.category),
            color: Colors.white,
            size: 20,
          ),
        ),
        title: Text(
          ticket.subject,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ticket.category.displayName,
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Created: ${_formatDate(ticket.createdAt)}',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        trailing: _buildStatusChip(ticket.status),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TicketDetailScreen(
                ticket: ticket,
              ),
            ),
          ).then((_) => context.read<SupportCubit>().refresh());
        },
      ),
    );
  }

  Widget _buildStatusChip(TicketStatus status) {
    final color = status.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildFAQsSection() {
    final faqs = [
      {
        'question': 'How do I post a new job?',
        'answer':
            'Go to the Jobs tab, tap the + button, fill in the job details, and submit.',
      },
      {
        'question': 'How do I add funds to my wallet?',
        'answer':
            'Navigate to Bank & Wallet, tap "Add Funds", enter the amount, and complete the payment.',
      },
      {
        'question': 'How long does it take to get a response?',
        'answer':
            'We typically respond to support tickets within 24 hours on business days.',
      },
      {
        'question': 'Can I edit or cancel a job posting?',
        'answer':
            'Yes, you can edit or cancel jobs from the Jobs tab before workers are assigned.',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Frequently Asked Questions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...faqs.map((faq) => _buildFAQItem(faq['question']!, faq['answer']!)),
      ],
    );
  }

  Widget _buildFAQItem(String question, String answer) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(
          question,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(answer),
          ),
        ],
      ),
    );
  }

  Widget _buildContactSection(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Contact Support',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.email, color: Colors.blue),
              title: const Text('Email'),
              subtitle: const Text('support@workforce360.com'),
              onTap: () => _launchEmail(),
            ),
            ListTile(
              leading: const Icon(Icons.phone, color: Colors.green),
              title: const Text('Phone'),
              subtitle: const Text('+91 1800 123 4567'),
              onTap: () => _callSupport(),
            ),
            ListTile(
              leading: const Icon(Icons.access_time, color: Colors.orange),
              title: const Text('Support Hours'),
              subtitle: const Text('Mon-Fri: 9 AM - 6 PM IST'),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getTicketIcon(TicketCategory category) {
    switch (category) {
      case TicketCategory.technical:
        return Icons.bug_report;
      case TicketCategory.billing:
        return Icons.account_balance_wallet;
      case TicketCategory.jobIssue:
        return Icons.work;
      case TicketCategory.accountIssue:
        return Icons.person;
      case TicketCategory.other:
        return Icons.help;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}-${_monthAbbrev(date.month)}-${date.year}';
  }

  String _monthAbbrev(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[(month - 1).clamp(0, 11)];
  }

  void _navigateToCreateTicket(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateTicketScreenBloc(
          companyId: context.read<SupportCubit>().companyId,
          companyName: companyName,
        ),
      ),
    ).then((_) => context.read<SupportCubit>().refresh());
  }

  Future<void> _launchEmail() async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: 'support@workforce360.com',
      query: 'subject=Support Request',
    );
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    }
  }

  Future<void> _callSupport() async {
    final Uri phoneUri = Uri(scheme: 'tel', path: '+911800123 4567');
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    }
  }
}


