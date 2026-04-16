// Refactored bank_wallet_screen.dart using services
// This is an example showing how to migrate the existing screen to use the new architecture

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:workforce360_customer_app/config/app_theme.dart';
import 'package:workforce360_customer_app/data/models/wallet_models.dart';
import 'package:workforce360_customer_app/data/services/bank_service.dart';
import 'package:workforce360_customer_app/data/services/wallet_service.dart';
import 'package:workforce360_customer_app/presentation/screens/bank_details/bank_details_screen.dart';

class WalletBankPageRefactored extends StatefulWidget {
  final String companyId;
  const WalletBankPageRefactored({super.key, required this.companyId});

  @override
  State<WalletBankPageRefactored> createState() => _WalletBankPageRefactoredState();
}

class _WalletBankPageRefactoredState extends State<WalletBankPageRefactored> {
  // Services
  final WalletService _walletService = WalletService();
  final BankService _bankService = BankService();

  // State
  Wallet? wallet;
  BankDetailsExtended? bankDetails;
  bool loading = true;
  bool actionInProgress = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  /// Load wallet and bank data
  Future<void> _loadData() async {
    try {
      final walletData = await _walletService.getWallet(widget.companyId);
      final bankData = await _bankService.getBankDetails(widget.companyId);

      setState(() {
        wallet = walletData;
        bankDetails = bankData;
        loading = false;
      });
    } catch (e) {
      setState(() => loading = false);
      _showError('Failed to load wallet: $e');
    }
  }

  /// Add funds to wallet
  Future<void> _addFunds() async {
    // Check if bank details exist first
    if (bankDetails == null || bankDetails!.isEmpty) {
      final shouldNavigate = await _showBankDetailsRequiredDialog();
      if (shouldNavigate == true) {
        await _navigateToBankDetails();
      }
      return;
    }

    // Get amount from user
    final amount = await _showAmountDialog(title: 'Add Funds');
    if (amount == null || amount <= 0) return;

    setState(() => actionInProgress = true);
    try {
      // Create pending transaction
      final transactionId = await _walletService.requestAddFunds(
        companyId: widget.companyId,
        amount: amount,
      );

      _showMessage(
        'Fund request of ₹${amount.toStringAsFixed(2)} submitted. Complete payment to add funds.',
        backgroundColor: Colors.orange,
      );

      // TODO: Integrate payment gateway here
      // Example:
      // final paymentSuccess = await _openPaymentGateway(transactionId, amount);
      // if (paymentSuccess) {
      //   await _walletService.completeAddFunds(
      //     companyId: widget.companyId,
      //     transactionId: transactionId,
      //     amount: amount,
      //   );
      //   await _loadData();
      //   _showMessage('Funds added successfully!', backgroundColor: Colors.green);
      // } else {
      //   await _walletService.failAddFunds(
      //     companyId: widget.companyId,
      //     transactionId: transactionId,
      //     reason: 'Payment cancelled by user',
      //   );
      //   _showMessage('Payment cancelled', backgroundColor: Colors.red);
      // }

    } catch (e) {
      _showError('Failed to submit fund request: $e');
    } finally {
      setState(() => actionInProgress = false);
    }
  }

  /// Request withdrawal from wallet
  Future<void> _requestWithdraw() async {
    // Check if bank details exist
    if (bankDetails == null || bankDetails!.isEmpty) {
      final shouldNavigate = await _showBankDetailsRequiredDialog();
      if (shouldNavigate == true) {
        await _navigateToBankDetails();
      }
      return;
    }

    // Check minimum balance
    if (wallet == null || wallet!.balance <= 0) {
      _showError('Insufficient balance. Please add funds first.');
      return;
    }

    // Get amount from user
    final amount = await _showAmountDialog(title: 'Request Withdrawal');
    if (amount == null || amount <= 0) return;

    // Validate amount against balance
    if (amount > wallet!.balance) {
      _showError(
        'Insufficient balance. Available: ₹${wallet!.balance.toStringAsFixed(2)}',
      );
      return;
    }

    // Confirm withdrawal
    final confirmed = await _showWithdrawalConfirmationDialog(amount);
    if (confirmed != true) return;

    setState(() => actionInProgress = true);
    try {
      final transactionId = await _walletService.requestWithdrawal(
        companyId: widget.companyId,
        amount: amount,
        bankDetails: bankDetails!,
      );

      // Refresh local data
      await _loadData();

      _showMessage(
        'Withdrawal request of ₹${amount.toStringAsFixed(2)} submitted successfully.',
        backgroundColor: Colors.green,
      );
    } catch (e) {
      _showError(e.toString().replaceAll('Exception: ', ''));
    } finally {
      setState(() => actionInProgress = false);
    }
  }

  /// Export transactions to CSV
  Future<void> _exportCsv() async {
    setState(() => actionInProgress = true);

    try {
      final csvContent = await _walletService.exportTransactionsToCsv(
        companyId: widget.companyId,
        limit: 1000,
      );

      // Count lines to get transaction count
      final lineCount = csvContent.split('\n').length - 6; // Subtract header lines

      _showMessage(
        '$lineCount transactions exported to clipboard',
        backgroundColor: Colors.green,
        action: SnackBarAction(
          label: 'View',
          textColor: Colors.white,
          onPressed: () => _showCsvPreview(csvContent),
        ),
      );
    } catch (e) {
      _showError('Export failed: ${e.toString()}');
    } finally {
      setState(() => actionInProgress = false);
    }
  }

  /// Navigate to bank details page
  Future<void> _navigateToBankDetails() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BankDetailsPage(companyId: widget.companyId),
      ),
    );

    if (result == true || result != null) {
      await _loadData();
    }
  }

  /// Show amount input dialog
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
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final amount = _walletService.parseAmount(controller.text.trim());
                Navigator.of(context).pop(amount);
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  /// Show bank details required dialog
  Future<bool?> _showBankDetailsRequiredDialog() async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bank Details Required'),
        content: const Text('Please add your bank details before proceeding.'),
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
  }

  /// Show withdrawal confirmation dialog
  Future<bool?> _showWithdrawalConfirmationDialog(double amount) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Withdrawal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Amount: ₹${amount.toStringAsFixed(2)}'),
            const SizedBox(height: 8),
            Text('To: ${bankDetails!.getDisplayString()}'),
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
  }

  /// Show CSV preview dialog
  void _showCsvPreview(String csvContent) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('CSV Preview'),
        content: SingleChildScrollView(
          child: Text(
            csvContent.length > 500
                ? '${csvContent.substring(0, 500)}...\n\n[Truncated - Full content copied to clipboard]'
                : csvContent,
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
  }

  /// Show error message
  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  /// Show success message
  void _showMessage(String message, {Color? backgroundColor, SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? Colors.green,
        action: action,
      ),
    );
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Wallet Balance Card
                  _buildWalletBalanceCard(theme),
                  const SizedBox(height: 24),

                  // Transactions Section
                  _buildTransactionsSectionHeader(theme),
                  const SizedBox(height: 16),
                  _buildTransactionsList(),
                  const SizedBox(height: 24),

                  // Action Buttons
                  _buildActionButtons(theme),
                  const SizedBox(height: 24),

                  // Bank Details Section
                  _buildBankDetailsSectionHeader(theme),
                  const SizedBox(height: 16),
                  _buildBankDetailsCard(theme),
                  const SizedBox(height: 16),
                  _buildUpdateBankDetailsButton(theme),
                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  /// Build wallet balance card
  Widget _buildWalletBalanceCard(ThemeData theme) {
    final balance = wallet?.balance ?? 0.0;
    return Material(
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
                  child: Icon(
                    Icons.account_balance_wallet,
                    color: theme.colorScheme.onPrimary,
                    size: 24,
                  ),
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
              _walletService.formatCurrency(balance),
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
    );
  }

  /// Build transactions section header
  Widget _buildTransactionsSectionHeader(ThemeData theme) {
    return Row(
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
    );
  }

  /// Build transactions list with StreamBuilder
  Widget _buildTransactionsList() {
    final theme = Theme.of(context);

    return StreamBuilder<List<WalletTransaction>>(
      stream: _walletService.watchTransactions(widget.companyId, limit: 50),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return _buildEmptyTransactions(theme);
        }

        final transactions = snapshot.data!;
        return _buildTransactionsTable(theme, transactions);
      },
    );
  }

  /// Build empty transactions placeholder
  Widget _buildEmptyTransactions(ThemeData theme) {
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
            Icon(
              Icons.receipt_long_outlined,
              size: 48,
              color: theme.colorScheme.primary.withOpacity(0.6),
            ),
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

  /// Build transactions table
  Widget _buildTransactionsTable(ThemeData theme, List<WalletTransaction> transactions) {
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
                Expanded(flex: 2, child: _buildTableHeader('Date', theme)),
                Expanded(flex: 2, child: _buildTableHeader('Type', theme)),
                Expanded(flex: 2, child: _buildTableHeader('Amount', theme)),
                Expanded(flex: 2, child: _buildTableHeader('Status', theme)),
              ],
            ),
          ),
          const Divider(height: 1),
          // Data Rows
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: transactions.length,
            separatorBuilder: (context, index) => Divider(
              height: 1,
              color: theme.colorScheme.primary.withOpacity(0.2),
            ),
            itemBuilder: (context, index) {
              return _buildTransactionRow(theme, transactions[index]);
            },
          ),
        ],
      ),
    );
  }

  /// Build table header cell
  Widget _buildTableHeader(String text, ThemeData theme) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        color: theme.colorScheme.onSurface,
        fontSize: 13,
      ),
    );
  }

  /// Build transaction row
  Widget _buildTransactionRow(ThemeData theme, WalletTransaction transaction) {
    final dateStr = _walletService.formatDate(transaction.date);
    final statusColor = _getStatusColor(transaction.status);

    return InkWell(
      onTap: transaction.notes != null && transaction.notes!.isNotEmpty
          ? () => _showTransactionDetails(transaction)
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
              child: _buildTypeChip(transaction),
            ),
            Expanded(
              flex: 2,
              child: Text(
                '₹${transaction.absoluteAmount.toStringAsFixed(2)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: transaction.isCredit ? Colors.green.shade700 : Colors.red.shade700,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: _buildStatusChip(transaction.status, statusColor),
            ),
          ],
        ),
      ),
    );
  }

  /// Build type chip
  Widget _buildTypeChip(WalletTransaction transaction) {
    final isCredit = transaction.isCredit;
    return Center(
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
    );
  }

  /// Build status chip
  Widget _buildStatusChip(TransactionStatus status, Color color) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Text(
          status.displayName,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  /// Get status color
  Color _getStatusColor(TransactionStatus status) {
    switch (status) {
      case TransactionStatus.pending:
        return Colors.orange;
      case TransactionStatus.completed:
        return Colors.green;
      case TransactionStatus.failed:
        return Colors.red;
    }
  }

  /// Show transaction details dialog
  void _showTransactionDetails(WalletTransaction transaction) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Transaction Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Date', _walletService.formatDate(transaction.date)),
            const SizedBox(height: 8),
            _buildDetailRow('Type', transaction.type.displayName),
            const SizedBox(height: 8),
            _buildDetailRow('Amount', '₹${transaction.absoluteAmount.toStringAsFixed(2)}'),
            const SizedBox(height: 8),
            _buildDetailRow('Status', transaction.status.displayName),
            const SizedBox(height: 8),
            _buildDetailRow('Notes', transaction.notes ?? '-'),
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

  /// Build action buttons row
  Widget _buildActionButtons(ThemeData theme) {
    return Row(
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
                        valueColor: AlwaysStoppedAnimation<Color>(
                          theme.colorScheme.onPrimary,
                        ),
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
    );
  }

  /// Build bank details section header
  Widget _buildBankDetailsSectionHeader(ThemeData theme) {
    return Row(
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
    );
  }

  /// Build bank details card
  Widget _buildBankDetailsCard(ThemeData theme) {
    if (bankDetails != null && !bankDetails!.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.colorScheme.primary.withOpacity(0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBankDetailRow('Bank Name', bankDetails!.bankName),
              const Divider(height: 24),
              _buildBankDetailRow('Account Holder', bankDetails!.accountHolderName),
              const Divider(height: 24),
              _buildBankDetailRow(
                'Account Number',
                bankDetails!.getMaskedAccountNumber(),
              ),
              const Divider(height: 24),
              _buildBankDetailRow('IFSC Code', bankDetails!.ifscCode),
              if (bankDetails!.upiId != null && bankDetails!.upiId!.isNotEmpty) ...[
                const Divider(height: 24),
                _buildBankDetailRow('UPI ID', bankDetails!.upiId!),
              ],
            ],
          ),
        ),
      );
    } else {
      return _buildEmptyBankDetails(theme);
    }
  }

  /// Build empty bank details placeholder
  Widget _buildEmptyBankDetails(ThemeData theme) {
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
            Icon(
              Icons.account_balance_outlined,
              size: 48,
              color: theme.colorScheme.primary.withOpacity(0.6),
            ),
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
    );
  }

  /// Build update bank details button
  Widget _buildUpdateBankDetailsButton(ThemeData theme) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: actionInProgress ? null : _navigateToBankDetails,
        icon: Icon(
          bankDetails != null && !bankDetails!.isEmpty
              ? Icons.edit_outlined
              : Icons.add_outlined,
        ),
        label: Text(
          bankDetails != null && !bankDetails!.isEmpty
              ? "Update Bank Details"
              : "Add Bank Details",
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: BorderSide(color: theme.colorScheme.primary, width: 1.5),
          foregroundColor: theme.colorScheme.primary,
        ),
      ),
    );
  }

  /// Build detail row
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

  /// Build bank detail row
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

