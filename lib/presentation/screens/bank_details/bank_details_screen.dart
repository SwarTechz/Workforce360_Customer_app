import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../data/services/api_service.dart';

// Custom text formatter to convert input to uppercase
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

class BankDetailsPage extends StatefulWidget {
  final String companyId;
  const BankDetailsPage({super.key, required this.companyId});

  @override
  State<BankDetailsPage> createState() => _BankDetailsPageState();
}

class _BankDetailsPageState extends State<BankDetailsPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController accountHolderController = TextEditingController();
  final TextEditingController accountNumberController = TextEditingController();
  final TextEditingController ifscController = TextEditingController();
  final TextEditingController bankNameController = TextEditingController();
  final TextEditingController upiController = TextEditingController();

  // FocusNodes to track when field editing is complete
  final FocusNode accountHolderFocusNode = FocusNode();
  final FocusNode accountNumberFocusNode = FocusNode();
  final FocusNode ifscFocusNode = FocusNode();
  final FocusNode bankNameFocusNode = FocusNode();
  final FocusNode upiFocusNode = FocusNode();

  bool _isLoading = false;
  bool _isLoadingData = true;
  bool _hasBankDetails = false; // Track if bank details already exist

  // Field validation states for instant validation with green tick
  bool _isAccountHolderValid = false;
  bool _isAccountNumberValid = false;
  bool _isIfscValid = false;
  bool _isBankNameValid = false;
  bool _isUpiValid = false;

  // Track which fields have been touched (lost focus at least once)
  bool _accountHolderTouched = false;
  bool _accountNumberTouched = false;
  bool _ifscTouched = false;
  bool _bankNameTouched = false;
  bool _upiTouched = false;

  @override
  void initState() {
    super.initState();
    _loadBankDetails();
    _setupValidationListeners();
  }

  void _setupValidationListeners() {
    // Account Holder
    accountHolderController.addListener(() {
      if (_accountHolderTouched) {
        setState(() {
          _isAccountHolderValid = _validateAccountHolder(accountHolderController.text) == null;
        });
      }
    });
    accountHolderFocusNode.addListener(() {
      if (!accountHolderFocusNode.hasFocus) {
        setState(() {
          _accountHolderTouched = true;
          _isAccountHolderValid = _validateAccountHolder(accountHolderController.text) == null;
        });
      }
    });

    // Account Number
    accountNumberController.addListener(() {
      if (_accountNumberTouched) {
        setState(() {
          _isAccountNumberValid = _validateAccountNumber(accountNumberController.text) == null;
        });
      }
    });
    accountNumberFocusNode.addListener(() {
      if (!accountNumberFocusNode.hasFocus) {
        setState(() {
          _accountNumberTouched = true;
          _isAccountNumberValid = _validateAccountNumber(accountNumberController.text) == null;
        });
      }
    });

    // IFSC
    ifscController.addListener(() {
      if (_ifscTouched) {
        setState(() {
          _isIfscValid = _validateIfsc(ifscController.text) == null;
        });
      }
    });
    ifscFocusNode.addListener(() {
      if (!ifscFocusNode.hasFocus) {
        setState(() {
          _ifscTouched = true;
          _isIfscValid = _validateIfsc(ifscController.text) == null;
        });
      }
    });

    // Bank Name
    bankNameController.addListener(() {
      if (_bankNameTouched) {
        setState(() {
          _isBankNameValid = _validateBankName(bankNameController.text) == null;
        });
      }
    });
    bankNameFocusNode.addListener(() {
      if (!bankNameFocusNode.hasFocus) {
        setState(() {
          _bankNameTouched = true;
          _isBankNameValid = _validateBankName(bankNameController.text) == null;
        });
      }
    });

    // UPI
    upiController.addListener(() {
      if (_upiTouched) {
        setState(() {
          _isUpiValid = _validateUpi(upiController.text) == null;
        });
      }
    });
    upiFocusNode.addListener(() {
      if (!upiFocusNode.hasFocus) {
        setState(() {
          _upiTouched = true;
          _isUpiValid = _validateUpi(upiController.text) == null;
        });
      }
    });
  }

  String? _validateAccountHolder(String? v) {
    if (v == null || v.trim().isEmpty) {
      return "Please enter account holder name";
    }
    if (!RegExp(r'^[A-Za-z ]{2,}$').hasMatch(v.trim())) {
      return "Enter a valid name";
    }
    return null;
  }

  String? _validateAccountNumber(String? v) {
    if (v == null || v.trim().isEmpty) {
      return "Please enter account number";
    }
    final trimmedValue = v.trim();
    if (trimmedValue.length < 9 || trimmedValue.length > 18) {
      return "Account number should be 9–18 digits";
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(trimmedValue)) {
      return "Account number should contain only digits";
    }
    return null;
  }

  String? _validateIfsc(String? v) {
    if (v == null || v.trim().isEmpty) {
      return "Please enter IFSC code";
    }
    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(v.trim().toUpperCase())) {
      return "Invalid IFSC format (eg.HDFC0001234)";
    }
    return null;
  }

  String? _validateBankName(String? v) {
    if (v == null || v.trim().isEmpty) {
      return "Please enter bank name";
    }
    return null;
  }

  String? _validateUpi(String? v) {
    if (v != null && v.trim().isNotEmpty) {
      if (!RegExp(r'^[\w.-]{2,}@[\w]{2,}$').hasMatch(v.trim())) {
        return "Invalid UPI format (e.g., name@upi)";
      }
    }
    return null;
  }

  @override
  void dispose() {
    accountHolderController.dispose();
    accountNumberController.dispose();
    ifscController.dispose();
    bankNameController.dispose();
    upiController.dispose();
    accountHolderFocusNode.dispose();
    accountNumberFocusNode.dispose();
    ifscFocusNode.dispose();
    bankNameFocusNode.dispose();
    upiFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadBankDetails() async {
    try {
      print('📋 Loading bank details from API...');

      final result = await CompanyApiService.getCompanyProfile();

      print('📦 API Result: $result');

      if (!mounted) return;

      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>;

        print('📄 Profile Data Keys: ${data.keys.toList()}');
        print('🏦 Raw bankDetails: ${data['bankDetails']}');

        final bankDetailsList = data['bankDetails'] as List?;

        print('📊 Bank Details List: $bankDetailsList');
        print('📊 Bank Details List Length: ${bankDetailsList?.length ?? 0}');

        // If bank details exist, populate the first one
        if (bankDetailsList != null && bankDetailsList.isNotEmpty) {
          final bankDetails = bankDetailsList[0] as Map<String, dynamic>;

          print('✅ Bank details found!');
          print('   Full object: $bankDetails');
          print('   Bank Name: ${bankDetails['bank_name']}');
          print('   Account Holder: ${bankDetails['account_holder_name']}');
          print('   Account Number: ${bankDetails['account_number']}');
          print('   IFSC Code: ${bankDetails['ifsc_code']}');
          print('   UPI ID: ${bankDetails['upi_id']}');

          setState(() {
            _hasBankDetails = true; // Mark that bank details exist
          });

          accountHolderController.text = bankDetails['account_holder_name'] ?? '';
          accountNumberController.text = bankDetails['account_number'] ?? '';
          ifscController.text = bankDetails['ifsc_code'] ?? '';
          bankNameController.text = bankDetails['bank_name'] ?? '';
          upiController.text = bankDetails['upi_id'] ?? '';

          print('✅ Form fields populated successfully');
          print('   Holder Controller: ${accountHolderController.text}');
          print('   Number Controller: ${accountNumberController.text}');
          print('   IFSC Controller: ${ifscController.text}');
          print('   Bank Controller: ${bankNameController.text}');
        } else {
          print('ℹ️ No bank details found, using empty form');
          print('   bankDetailsList is null: ${bankDetailsList == null}');
          print('   bankDetailsList is empty: ${bankDetailsList?.isEmpty ?? true}');
          setState(() {
            _hasBankDetails = false; // Mark that bank details don't exist
          });
        }
      } else {
        print('⚠️ Failed to load profile: ${result['error']}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not load bank details: ${result['error']}'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('❌ Error loading bank details: $e');
      print('❌ Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading bank details: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    }
  }

  Future<void> _saveBankDetails() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      print('💾 Saving bank details...');
      print('   Bank Name: ${bankNameController.text.trim()}');
      print('   Account Holder: ${accountHolderController.text.trim()}');
      print('   Account Number: ${accountNumberController.text.trim()}');
      print('   IFSC Code: ${ifscController.text.trim().toUpperCase()}');
      print('   UPI ID: ${upiController.text.trim().isEmpty ? "(empty)" : upiController.text.trim()}');
      print('   Has existing bank details: $_hasBankDetails');

      Map<String, dynamic> result;

      // Use CREATE endpoint if no bank details exist, otherwise use UPDATE
      if (_hasBankDetails) {
        print('📝 Using PATCH /update_company_bank_details');
        result = await CompanyApiService.updateCompanyBankDetails(
          bankName: bankNameController.text.trim(),
          accountHolderName: accountHolderController.text.trim(),
          accountNumber: accountNumberController.text.trim(),
          ifscCode: ifscController.text.trim().toUpperCase(),
          upiId: upiController.text.trim().isEmpty ? null : upiController.text.trim(),
        );
      } else {
        print('✨ Using POST /create_company_bank_details');
        result = await CompanyApiService.createCompanyBankDetails(
          bankName: bankNameController.text.trim(),
          accountHolderName: accountHolderController.text.trim(),
          accountNumber: accountNumberController.text.trim(),
          ifscCode: ifscController.text.trim().toUpperCase(),
          upiId: upiController.text.trim().isEmpty ? null : upiController.text.trim(),
        );
      }

      print('💾 Save Result: $result');

      if (!mounted) return;

      if (result['success'] == true) {
        print('✅ Bank details saved successfully!');

        // Update the flag to indicate bank details now exist
        setState(() {
          _hasBankDetails = true;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result['message'] ?? 'Bank details saved successfully',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
        print('🔙 Navigating back to profile...');
        Navigator.pop(context, true);
      } else {
        print('❌ Save failed: ${result['error']}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result['message'] ?? result['error'] ?? 'Failed to save bank details',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e, stackTrace) {
      print('❌ Error saving bank details: $e');
      print('❌ Stack trace: $stackTrace');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Error saving: ${e.toString()}",
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? hintText,
    bool isOptional = false,
    bool isValid = false,
    bool showValidation = false,
    FocusNode? focusNode,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
          prefixIcon: Icon(icon, color: Theme.of(context).primaryColor),
          suffixIcon: showValidation && controller.text.isNotEmpty
              ? (isValid
                  ? Icon(Icons.check_circle, color: Colors.green)
                  : null)
              : (isOptional
                  ? Icon(Icons.info_outline, color: Theme.of(context).hintColor)
                  : null),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: showValidation && controller.text.isNotEmpty && isValid
                  ? Colors.green
                  : Theme.of(context).dividerColor,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: showValidation && controller.text.isNotEmpty && isValid
                  ? Colors.green
                  : Theme.of(context).primaryColor,
              width: 2,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.red),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.red, width: 2),
          ),
          filled: true,
          fillColor: Theme.of(context).cardColor,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        textCapitalization:
        label.contains('Name') || label.contains('Bank')
            ? TextCapitalization.words
            : TextCapitalization.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text("Bank Details")),
      body:
      _isLoadingData
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 16),
            Text(
              "Loading bank details...",
              style: TextStyle(
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
          ],
        ),
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                elevation: 4,
                color: Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.account_balance,
                            color: Theme.of(context).primaryColor,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            "Banking Information",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color:
                              Theme.of(
                                context,
                              ).textTheme.titleLarge?.color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildTextField(
                        controller: accountHolderController,
                        focusNode: accountHolderFocusNode,
                        label: "Account Holder Name",
                        icon: Icons.person,
                        hintText: "Enter full name as per bank records",
                        isValid: _isAccountHolderValid,
                        showValidation: _accountHolderTouched,
                        validator: _validateAccountHolder,
                      ),
                      _buildTextField(
                        controller: accountNumberController,
                        focusNode: accountNumberFocusNode,
                        label: "Account Number",
                        icon: Icons.account_balance_wallet,
                        keyboardType: TextInputType.number,
                        hintText: "Enter your bank account number",
                        isValid: _isAccountNumberValid,
                        showValidation: _accountNumberTouched,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(18),
                        ],
                        validator: _validateAccountNumber,
                      ),
                      _buildTextField(
                        controller: ifscController,
                        focusNode: ifscFocusNode,
                        label: "IFSC Code",
                        icon: Icons.code,
                        hintText: "e.g., SBIN0001234",
                        isValid: _isIfscValid,
                        showValidation: _ifscTouched,
                        inputFormatters: [
                          UpperCaseTextFormatter(),
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[A-Z0-9]'),
                          ),
                          LengthLimitingTextInputFormatter(11),
                        ],
                        validator: _validateIfsc,
                      ),
                      _buildTextField(
                        controller: bankNameController,
                        focusNode: bankNameFocusNode,
                        label: "Bank Name",
                        icon: Icons.business,
                        hintText: "Enter your bank name",
                        isValid: _isBankNameValid,
                        showValidation: _bankNameTouched,
                        validator: _validateBankName,
                      ),
                      _buildTextField(
                        controller: upiController,
                        focusNode: upiFocusNode,
                        label: "UPI ID (Optional)",
                        icon: Icons.payment,
                        hintText: "e.g., username@paytm",
                        isOptional: true,
                        isValid: _isUpiValid,
                        showValidation: _upiTouched,
                        validator: _validateUpi,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveBankDetails,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor:
                    Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 4,
                    disabledBackgroundColor:
                    Theme.of(context).disabledColor,
                    disabledForegroundColor: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.38),
                  ),
                  child:
                  _isLoading
                      ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                          AlwaysStoppedAnimation<Color>(
                            Theme.of(
                              context,
                            ).colorScheme.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        "Saving...",
                        style: TextStyle(
                          color:
                          Theme.of(
                            context,
                          ).colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.save,
                        size: 20,
                        color:
                        Theme.of(
                          context,
                        ).colorScheme.onPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "Save Bank Details",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color:
                          Theme.of(
                            context,
                          ).colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color:
                  Theme.of(context).brightness == Brightness.dark
                      ? Theme.of(
                    context,
                  ).primaryColor.withValues(alpha: 0.1)
                      : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(
                      context,
                    ).primaryColor.withValues(alpha: 0.3)
                        : Colors.blue.shade200,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info,
                      color:
                      Theme.of(context).brightness ==
                          Brightness.dark
                          ? Theme.of(context).primaryColor
                          : Colors.blue.shade700,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Your bank details are securely stored and will be used for salary payments and reimbursements.",
                        style: TextStyle(
                          fontSize: 14,
                          color:
                          Theme.of(
                            context,
                          ).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
