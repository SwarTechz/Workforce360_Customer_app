import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/models/support_ticket_model.dart';
import '../../../data/repositories/support_repository.dart';
import 'create_ticket_screen.dart';
import 'ticket_detail_screen.dart';

class HelpSupportPage extends StatefulWidget {
  final String companyId;
  final String companyName;

  const HelpSupportPage({
    super.key,
    required this.companyId,
    required this.companyName,
  });

  @override
  State<HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends State<HelpSupportPage> {
  final SupportRepository _repository = SupportRepository();
  List<SupportTicket> _tickets = [];
  Map<String, int> _stats = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() => _loading = true);
    try {
      final tickets = await _repository.getTicketsByCompanyId(widget.companyId);
      final stats = await _repository.getTicketStats(widget.companyId);

      if (!mounted) return;
      setState(() {
        _tickets = tickets;
        _stats = stats;
      });
    } catch (e) {
      debugPrint('Error loading tickets: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load tickets: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _createNewTicket() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateTicketScreen(
          companyId: widget.companyId,
          companyName: widget.companyName,
        ),
      ),
    );

    if (result == true) {
      _loadTickets();
    }
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not make phone call'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sendEmail(String email) async {
    final Uri launchUri = Uri(
      scheme: 'mailto',
      path: email,
      query: 'subject=Support Request from ${widget.companyName}',
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open email client'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Help & Support"),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadTickets,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Ticket Statistics
                  if (_stats.isNotEmpty) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your Tickets',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildStatCard(
                                    'Open',
                                    _stats['open'] ?? 0,
                                    Colors.blue,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildStatCard(
                                    'In Progress',
                                    _stats['inProgress'] ?? 0,
                                    Colors.orange,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildStatCard(
                                    'Resolved',
                                    _stats['resolved'] ?? 0,
                                    Colors.green,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildStatCard(
                                    'Total',
                                    _stats['total'] ?? 0,
                                    Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Quick Actions
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.add_circle, color: Colors.blue),
                          title: const Text(
                            "Raise a New Ticket",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: const Text("Submit a support request to admin"),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _createNewTicket,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.email, color: Colors.green),
                          title: const Text("Email Support"),
                          subtitle: const Text("support@workforce360.com"),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _sendEmail('support@workforce360.com'),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.phone, color: Colors.orange),
                          title: const Text("Call Support"),
                          subtitle: const Text("+1 (800) 123-4567"),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _makePhoneCall('+18001234567'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // FAQs
                  Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.help_outline),
                      title: const Text(
                        "Frequently Asked Questions",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      children: [
                        _buildFAQItem(
                          "How do I post a job?",
                          "Go to the 'Job Posting' screen, fill in the required details including job title, description, location, and pay rate, then submit.",
                        ),
                        _buildFAQItem(
                          "How can I track my posted jobs?",
                          "Navigate to the 'Work' tab to see all your posted jobs and their current status.",
                        ),
                        _buildFAQItem(
                          "What happens if I cancel a job?",
                          "If you cancel a job after a worker has accepted it, it may affect your account standing. Please contact support for urgent cancellations.",
                        ),
                        _buildFAQItem(
                          "How do I contact a worker?",
                          "You can use the built-in chat feature from the job details screen to communicate with workers.",
                        ),
                        _buildFAQItem(
                          "When will I be charged?",
                          "You will be charged once the job is completed and verified. Payment details are available in your bank details section.",
                        ),
                        _buildFAQItem(
                          "How do I update my company information?",
                          "Go to the 'Profile' tab where you can edit your company details, upload documents, and manage your account.",
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Recent Tickets
                  if (_tickets.isNotEmpty) ...[
                    const Text(
                      'Recent Tickets',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._tickets.take(5).map((ticket) => _buildTicketCard(ticket)),
                    if (_tickets.length > 5) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          // Could navigate to a full tickets list screen
                          showDialog(
                            context: context,
                            builder: (context) => _buildAllTicketsDialog(),
                          );
                        },
                        child: const Text('View All Tickets'),
                      ),
                    ],
                  ] else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Icon(
                              Icons.inbox,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No support tickets yet',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Create a ticket if you need help',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildStatCard(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFAQItem(String question, String answer) {
    return ExpansionTile(
      title: Text(
        question,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            answer,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTicketCard(SupportTicket ticket) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: ticket.status.color.withValues(alpha: 0.1),
          child: Icon(
            _getIconForCategory(ticket.category),
            color: ticket.status.color,
            size: 20,
          ),
        ),
        title: Text(
          ticket.subject,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              ticket.category.displayName,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: ticket.status.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    ticket.status.displayName,
                    style: TextStyle(
                      fontSize: 11,
                      color: ticket.status.color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TicketDetailScreen(ticket: ticket),
            ),
          );
        },
      ),
    );
  }

  IconData _getIconForCategory(TicketCategory category) {
    switch (category) {
      case TicketCategory.technical:
        return Icons.build;
      case TicketCategory.billing:
        return Icons.attach_money;
      case TicketCategory.jobIssue:
        return Icons.work;
      case TicketCategory.accountIssue:
        return Icons.account_circle;
      case TicketCategory.other:
        return Icons.help_outline;
    }
  }

  Widget _buildAllTicketsDialog() {
    return Dialog(
      child: Container(
        constraints: const BoxConstraints(maxHeight: 500),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'All Tickets',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _tickets.length,
                itemBuilder: (context, index) {
                  return _buildTicketCard(_tickets[index]);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
