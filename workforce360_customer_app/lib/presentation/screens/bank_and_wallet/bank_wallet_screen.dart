import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:workforce360_customer_app/config/app_theme.dart';
import 'package:workforce360_customer_app/presentation/screens/bank_details/bank_details_screen.dart';

class WalletBankPage extends StatefulWidget {
  final String companyId;
  const WalletBankPage({super.key, required this.companyId});

  @override
  State<WalletBankPage> createState() => _WalletBankPageState();
}

class _WalletBankPageState extends State<WalletBankPage> {
  double walletBalance = 0.0;
  String linkedBank = "";
  Map<String, dynamic>? bankDetails;
  bool loading = true;
  bool actionInProgress = false;

  @override
  void initState() {
    super.initState();
    fetchWalletData();
  }

  /// 🔹 Fetch Wallet + Bank Details from Firestore
  Future<void> fetchWalletData() async {
    try {
      // Fetch wallet balance
      final walletDoc = await FirebaseFirestore.instance.collection("wallets").doc(widget.companyId).get();
      final walletData = walletDoc.data();

      // Fetch bank details from companies_users
      final companyDoc = await FirebaseFirestore.instance.collection("companies_users").doc(widget.companyId).get();
      final companyData = companyDoc.data();
      final fetchedBankDetails = companyData?['bankDetails'] as Map<String, dynamic>?;

      setState(() {
        walletBalance = (walletData?['balance'] ?? 0).toDouble();
        bankDetails = fetchedBankDetails;

        if (bankDetails != null) {
          final bankName = bankDetails!['bankName'] ?? '';
          final accountNum = bankDetails!['accountNumber'] ?? '';
          linkedBank = '$bankName ${_maskAccount(accountNum)}';
        } else {
          linkedBank = walletData?['linkedBank'] ?? 'Not Linked';
        }

        loading = false;
      });
    } catch (e) {
      // keep UI responsive on error
      setState(() {
        loading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load wallet: $e')));
      }
    }
  }

  String _maskAccount(String acc) {
    if (acc.isEmpty) return '';
    final cleaned = acc.replaceAll(RegExp(r"\s+"), '');
    if (cleaned.length <= 4) return cleaned;
    return '****${cleaned.substring(cleaned.length - 4)}';
  }

  /// 🔹 Recent Transactions Stream
  Stream<QuerySnapshot<Map<String, dynamic>>> getTransactions() {
    return FirebaseFirestore.instance
        .collection("wallets")
        .doc(widget.companyId)
        .collection("transactions")
        .orderBy("date", descending: true)
        .limit(50)
        .snapshots();
  }

  String _formatDate(dynamic date) {
    try {
      if (date == null) return '-';
      if (date is Timestamp) {
        final d = date.toDate();
        return '${d.day.toString().padLeft(2, '0')}-${_monthAbbrev(d.month)}-${d.year}';
      }
      if (date is DateTime) {
        final d = date;
        return '${d.day.toString().padLeft(2, '0')}-${_monthAbbrev(d.month)}-${d.year}';
      }
      // assume string
      return date.toString();
    } catch (_) {
      return date.toString();
    }
  }

  String _monthAbbrev(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[(month - 1).clamp(0, 11)];
  }

  Future<void> _exportCsv() async {
    setState(() => actionInProgress = true);

    try {
      // Fetch transactions
      final snap = await FirebaseFirestore.instance
          .collection('wallets')
          .doc(widget.companyId)
          .collection('transactions')
          .orderBy('date', descending: true)
          .limit(1000)
          .get();

      if (snap.docs.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No transactions to export'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        setState(() => actionInProgress = false);
        return;
      }

      // Build CSV content with proper headers and formatting
      final rows = <List<String>>[];

      // Header row
      rows.add(['Date', 'Job ID', 'Type', 'Amount (₹)', 'Status', 'Notes']);

      // Data rows
      for (final doc in snap.docs) {
        final d = doc.data();
        final date = _formatDate(d['date']);
        final jobId = (d['jobId'] ?? '-').toString();
        final type = (d['type'] ?? 'N/A').toString().toUpperCase();
        final amount = (d['amount'] ?? 0).toString();
        final status = (d['status'] ?? 'N/A').toString();
        final notes = (d['notes'] ?? '').toString();

        rows.add([date, jobId, type, amount, status, notes]);
      }

      // Convert to CSV format with proper escaping
      final csvContent = rows.map((r) =>
        r.map((c) => '"${c.replaceAll('"', '""')}"').join(',')
      ).join('\n');

      // Add metadata header
      final metadata = [
        '"Company ID","${widget.companyId}"',
        '"Export Date","${DateTime.now().toString()}"',
        '"Total Transactions","${snap.docs.length}"',
        '"Current Balance","₹${walletBalance.toStringAsFixed(2)}"',
        '', // Empty line
      ].join('\n');

      final fullCsv = metadata + csvContent;

      // Copy to clipboard
      await Clipboard.setData(ClipboardData(text: fullCsv));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${snap.docs.length} transactions exported to clipboard'),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'View',
              textColor: Colors.white,
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('CSV Preview'),
                    content: SingleChildScrollView(
                      child: Text(
                        fullCsv.length > 500
                          ? '${fullCsv.substring(0, 500)}...\n\n[Truncated - Full content copied to clipboard]'
                          : fullCsv,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => actionInProgress = false);
    }
  }

  Future<double?> _showAmountDialog({required String title}) async {
    final controller = TextEditingController();
    return showDialog<double?>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(hintText: 'Amount in ₹'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
              ElevatedButton(
                  onPressed: () {
                    final text = controller.text.trim();
                    final value = double.tryParse(text.replaceAll(',', ''));
                    Navigator.of(context).pop(value);
                  },
                  child: const Text('Submit'))
            ],
          );
        });
  }

  Future<void> _addFunds() async {
    // Check if bank details exist first
    if (bankDetails == null ||
        (bankDetails!['accountNumber'] ?? '').toString().isEmpty) {
      // Show dialog asking to add bank details first
      final shouldNavigate = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Bank Details Required'),
          content: const Text('Please add your bank details before adding funds.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Add Bank Details'),
            ),
          ],
        ),
      );

      if (shouldNavigate == true) {
        final result = await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BankDetailsPage(companyId: widget.companyId)),
        );
        if (result == true || result != null) {
          await fetchWalletData();
        }
      }
      return;
    }

    // Get amount from user
    final amount = await _showAmountDialog(title: 'Add Funds');
    if (amount == null || amount <= 0) return;

    setState(() => actionInProgress = true);
    try {
      final walletRef = FirebaseFirestore.instance
          .collection('wallets')
          .doc(widget.companyId);

      final txRef = walletRef.collection('transactions').doc();
      final now = Timestamp.now();

      // Use Firestore transaction to ensure atomicity
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final walletDoc = await transaction.get(walletRef);

        // Ensure wallet document exists
        if (!walletDoc.exists) {
          transaction.set(walletRef, {
            'balance': 0.0,
            'companyId': widget.companyId,
            'createdAt': now,
          });
        }

        // Create pending transaction record
        transaction.set(txRef, {
          'date': now,
          'jobId': 'ADD_FUNDS',
          'amount': amount,
          'status': 'Pending',
          'notes': 'Fund addition requested - awaiting payment gateway confirmation',
          'type': 'credit',
          'transactionId': txRef.id,
          'createdAt': now,
          'processingLock': true,
          'lockExpiry': Timestamp.fromDate(DateTime.now().add(const Duration(minutes: 5))),
        });
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fund request of ₹${amount.toStringAsFixed(2)} submitted. Complete payment to add funds.'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 4),
          ),
        );
      }

      // TODO: Integrate payment gateway here
      // 1. Call payment gateway API (Razorpay, Stripe, PayPal, etc.)
      // 2. On payment success callback, call:
      //    await _completeTransaction(txRef.id, amount);
      // 3. On payment failure callback, call:
      //    await _failTransaction(txRef.id, reason: 'Payment cancelled by user');
      //
      // Example with Razorpay:
      // final options = {
      //   'key': 'YOUR_KEY',
      //   'amount': (amount * 100).toInt(), // amount in paise
      //   'name': 'Add Funds',
      //   'order_id': txRef.id,
      // };
      // _razorpay.open(options);
      //
      // In success handler:
      // await _completeTransaction(response.orderId, amount);

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit fund request: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => actionInProgress = false);
    }
  }

  Future<void> _requestWithdraw() async {
    // Check if bank details exist first
    if (bankDetails == null ||
        (bankDetails!['accountNumber'] ?? '').toString().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add your bank details before requesting withdrawal.'),
          backgroundColor: Colors.red,
        ),
      );

      // Optionally navigate to bank details
      final shouldNavigate = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Bank Details Required'),
          content: const Text('Bank details are required to process withdrawals. Would you like to add them now?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Add Bank Details'),
            ),
          ],
        ),
      );

      if (shouldNavigate == true) {
        final result = await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BankDetailsPage(companyId: widget.companyId)),
        );
        if (result == true || result != null) {
          await fetchWalletData();
        }
      }
      return;
    }

    // Check minimum balance
    if (walletBalance <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Insufficient balance. Please add funds first.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Get amount from user
    final amount = await _showAmountDialog(title: 'Request Withdrawal');
    if (amount == null || amount <= 0) return;

    // Validate amount against balance (preliminary check)
    if (amount > walletBalance) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Insufficient balance. Available: ₹${walletBalance.toStringAsFixed(2)}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Confirm withdrawal
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Withdrawal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Amount: ₹${amount.toStringAsFixed(2)}'),
            const SizedBox(height: 8),
            Text('To: ${bankDetails!['bankName']} ${_maskAccount(bankDetails!['accountNumber']?.toString() ?? '')}'),
            const SizedBox(height: 8),
            const Text(
              'Withdrawal will be processed within 2-3 business days.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => actionInProgress = true);
    try {
      final walletRef = FirebaseFirestore.instance
          .collection('wallets')
          .doc(widget.companyId);

      final txRef = walletRef.collection('transactions').doc();
      final now = Timestamp.now();

      // Use Firestore transaction to ensure atomicity and prevent race conditions
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final walletDoc = await transaction.get(walletRef);

        if (!walletDoc.exists) {
          throw Exception('Wallet not found');
        }

        final currentBalance = (walletDoc.data()?['balance'] ?? 0).toDouble();

        // Atomic balance check
        if (amount > currentBalance) {
          throw Exception('Insufficient balance. Available: ₹${currentBalance.toStringAsFixed(2)}');
        }

        // Deduct balance immediately
        transaction.update(walletRef, {
          'balance': currentBalance - amount,
          'lastUpdated': now,
        });

        // Create withdrawal transaction record
        transaction.set(txRef, {
          'date': now,
          'jobId': 'WITHDRAW',
          'amount': -amount, // Negative for withdrawal
          'status': 'Pending',
          'notes': 'Withdrawal requested to ${bankDetails!['bankName']} ${_maskAccount(bankDetails!['accountNumber']?.toString() ?? '')}',
          'type': 'debit',
          'transactionId': txRef.id,
          'createdAt': now,
          'processingLock': true,
          'lockExpiry': Timestamp.fromDate(DateTime.now().add(const Duration(minutes: 5))),
          'bankDetails': {
            'bankName': bankDetails!['bankName'],
            'accountNumber': bankDetails!['accountNumber'],
            'ifscCode': bankDetails!['ifscCode'],
            'accountHolderName': bankDetails!['accountHolderName'],
          },
        });
      });

      // Refresh local balance
      await fetchWalletData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Withdrawal request of ₹${amount.toStringAsFixed(2)} submitted successfully.'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Withdrawal request failed: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => actionInProgress = false);
    }
  }

  /// 🔹 Complete a pending transaction (called after payment confirmation)
  /// This should be called by payment gateway callback/webhook
  Future<void> _completeTransaction(String transactionId, double amount) async {
    try {
      final walletRef = FirebaseFirestore.instance
          .collection('wallets')
          .doc(widget.companyId);

      final txRef = walletRef.collection('transactions').doc(transactionId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final walletDoc = await transaction.get(walletRef);
        final txDoc = await transaction.get(txRef);

        if (!txDoc.exists) {
          throw Exception('Transaction not found');
        }

        final txData = txDoc.data()!;
        final txStatus = txData['status']?.toString().toLowerCase();

        // Prevent duplicate completion
        if (txStatus == 'completed') {
          throw Exception('Transaction already completed');
        }

        final currentBalance = (walletDoc.data()?['balance'] ?? 0).toDouble();

        // Update wallet balance (add for credit transactions)
        transaction.update(walletRef, {
          'balance': currentBalance + amount,
          'lastUpdated': Timestamp.now(),
        });

        // Update transaction status
        transaction.update(txRef, {
          'status': 'Completed',
          'completedAt': Timestamp.now(),
          'processingLock': false,
        });
      });

      // Refresh local data
      await fetchWalletData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to complete transaction: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// 🔹 Fail a pending transaction (called if payment fails)
  /// This should be called by payment gateway callback/webhook
  Future<void> _failTransaction(String transactionId, {String? reason}) async {
    try {
      final txRef = FirebaseFirestore.instance
          .collection('wallets')
          .doc(widget.companyId)
          .collection('transactions')
          .doc(transactionId);

      await txRef.update({
        'status': 'Failed',
        'failedAt': Timestamp.now(),
        'failureReason': reason ?? 'Payment failed',
        'processingLock': false,
      });

      // Refresh local data
      await fetchWalletData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update transaction: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _updateBankDetails() async {
    // Navigate to bank details page
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BankDetailsPage(companyId: widget.companyId)),
    );

    // Refresh data if bank details were updated
    if (result == true || result != null) {
      await fetchWalletData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text("Bank / Wallet")),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

                // ----------------- WALLET BALANCE -----------------
                Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(16),
                  shadowColor: theme.colorScheme.primary.withOpacity(0.4),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primary,
                          theme.colorScheme.primary.withOpacity(0.8),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.brandBlack.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.account_balance_wallet, color: theme.colorScheme.onPrimary, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              "Wallet Balance",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "₹ ${walletBalance.toStringAsFixed(2)}",
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onPrimary,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Available Balance",
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onPrimary.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ----------------- TRANSACTIONS LIST -----------------
                Row(
                  children: [
                    Icon(Icons.receipt_long, size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      "Recent Transactions",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: getTransactions(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: theme.colorScheme.primary.withOpacity(0.3)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            children: [
                              Icon(Icons.receipt_long_outlined, size: 48, color: theme.colorScheme.primary.withOpacity(0.6)),
                              const SizedBox(height: 12),
                              Text(
                                'No transactions yet',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: theme.colorScheme.onSurface.withOpacity(0.7),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    var docs = snapshot.data!.docs;

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: theme.colorScheme.primary.withOpacity(0.3)),
                      ),
                      child: Column(
                        children: [
                          // Header
                          Container(
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withOpacity(0.1),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(12),
                                topRight: Radius.circular(12),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    "Date",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    "Type",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    "Amount",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    "Status",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          // Data Rows
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: docs.length,
                            separatorBuilder: (context, index) => Divider(height: 1, color: theme.colorScheme.primary.withOpacity(0.2)),
                            itemBuilder: (context, index) {
                              final d = docs[index].data();
                              final dateStr = _formatDate(d['date']);
                              final amount = (d['amount'] ?? 0).toDouble();
                              final status = (d['status'] ?? '').toString();
                              final type = (d['type'] ?? 'debit').toString().toLowerCase();
                              final notes = (d['notes'] ?? '').toString();

                              final isCredit = type == 'credit' || amount > 0;
                              final statusColor = status.toLowerCase() == 'pending'
                                  ? Colors.orange
                                  : status.toLowerCase() == 'completed'
                                      ? Colors.green
                                      : status.toLowerCase() == 'failed'
                                          ? Colors.red
                                          : Colors.grey;

                              return InkWell(
                                onTap: notes.isNotEmpty
                                    ? () {
                                        showDialog(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: const Text('Transaction Details'),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                _buildDetailRow('Date', dateStr),
                                                const SizedBox(height: 8),
                                                _buildDetailRow('Type', type.toUpperCase()),
                                                const SizedBox(height: 8),
                                                _buildDetailRow('Amount', '₹${amount.abs().toStringAsFixed(2)}'),
                                                const SizedBox(height: 8),
                                                _buildDetailRow('Status', status),
                                                const SizedBox(height: 8),
                                                _buildDetailRow('Notes', notes),
                                              ],
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.of(context).pop(),
                                                child: const Text('Close'),
                                              ),
                                            ],
                                          ),
                                        );
                                      }
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          dateStr,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Center(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: isCredit ? Colors.green.shade50 : Colors.red.shade50,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: isCredit ? Colors.green.shade200 : Colors.red.shade200,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                                                  size: 12,
                                                  color: isCredit ? Colors.green.shade700 : Colors.red.shade700,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isCredit ? 'Credit' : 'Debit',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: isCredit ? Colors.green.shade700 : Colors.red.shade700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          '₹${amount.abs().toStringAsFixed(2)}',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: isCredit ? Colors.green.shade700 : Colors.red.shade700,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Center(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: statusColor.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: statusColor.withOpacity(0.3)),
                                            ),
                                            child: Text(
                                              status,
                                              style: TextStyle(
                                                color: statusColor,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                // ----------------- ACTION BUTTONS -----------------
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ElevatedButton.icon(
                          onPressed: actionInProgress ? null : _addFunds,
                          icon: const Icon(Icons.add_circle_outline),
                          label: const Text("Add Funds"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ElevatedButton.icon(
                          onPressed: actionInProgress ? null : _requestWithdraw,
                          icon: const Icon(Icons.arrow_circle_up_outlined),
                          label: const Text("Withdraw"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.secondary,
                            foregroundColor: theme.colorScheme.onSecondary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ElevatedButton.icon(
                          onPressed: actionInProgress ? null : _exportCsv,
                          icon: actionInProgress
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.onPrimary),
                                  ),
                                )
                              : const Icon(Icons.download_outlined),
                          label: Text(actionInProgress ? "Working..." : "Export"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary.withOpacity(0.8),
                            foregroundColor: theme.colorScheme.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ----------------- BANK DETAILS -----------------
                Row(
                  children: [
                    Icon(Icons.account_balance, size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      "Linked Bank Account",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Show structured bank details if available
                if (bankDetails != null) ...[
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBankDetailRow('Bank Name', bankDetails!['bankName'] ?? '-'),
                          const Divider(height: 24),
                          _buildBankDetailRow('Account Holder', bankDetails!['accountHolderName'] ?? '-'),
                          const Divider(height: 24),
                          _buildBankDetailRow('Account Number', _maskAccount(bankDetails!['accountNumber']?.toString() ?? '')),
                          const Divider(height: 24),
                          _buildBankDetailRow('IFSC Code', bankDetails!['ifscCode'] ?? '-'),
                          if (bankDetails!['upiId'] != null && bankDetails!['upiId'].toString().isNotEmpty) ...[
                            const Divider(height: 24),
                            _buildBankDetailRow('UPI ID', bankDetails!['upiId']),
                          ],
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          Icon(Icons.account_balance_outlined, size: 48, color: theme.colorScheme.primary.withValues(alpha: 0.6)),
                          const SizedBox(height: 12),
                          Text(
                            'No bank account linked',
                            style: TextStyle(
                              fontSize: 16,
                              color: theme.colorScheme.onSurface.withOpacity(0.7),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add your bank details to enable transactions',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: actionInProgress ? null : _updateBankDetails,
                    icon: Icon(bankDetails != null ? Icons.edit_outlined : Icons.add_outlined),
                    label: Text(bankDetails != null ? "Update Bank Details" : "Add Bank Details"),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: BorderSide(color: theme.colorScheme.primary, width: 1.5),
                      foregroundColor: theme.colorScheme.primary,
                    ),
                  ),
                ),

                const SizedBox(height: 30),
              ]),
            ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            '$label:',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface.withOpacity(0.6),
              fontSize: 13,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBankDetailRow(String label, String value) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            '$label:',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface.withOpacity(0.6),
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

