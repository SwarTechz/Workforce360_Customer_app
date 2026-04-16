import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/country_codes.dart';
import '../../../logic/bloc/auth/auth_cubit.dart';
import '../../../logic/bloc/auth/auth_state.dart';
import '../../widgets/auth_button.dart';
import '../../widgets/auth_card.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/otp_dialog.dart';
import '../../widgets/phone_input_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController phoneController = TextEditingController();
  String selectedCountryCode = defaultCountryCode;
  bool _otpDialogShown = false;

  @override
  void dispose() {
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated || state is AuthNeedsRegistration) {
          _closeDialogs();
          return;
        }
        if (state is OTPError) {
          // Show error message as SnackBar
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message ?? 'Invalid OTP. Please try again.'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
          return;
        }
        if (state is OTPSent &&
            !_otpDialogShown &&
            mounted &&
            ModalRoute
                .of(context)
                ?.isCurrent == true) {
          _showOTPDialog();
        } else
        if (state is! OTPSent && state is! AuthLoading && _otpDialogShown) {
          // Reset flag if we're no longer in OTP flow and not loading
          _otpDialogShown = false;
        }
      },
      builder: (context, state) {
        bool isLoading = state is OTPSending;

        return Scaffold(
          backgroundColor: theme.colorScheme.primary,
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AuthCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthHeader(
                      icon: Icons.groups,
                      title: "Welcome Back 👋",
                      subtitle: "Login to Workforce360",
                    ),
                    const SizedBox(height: 20),
                    // Country Code and Phone Number Container
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                      ),
                      child: Row(
                        children: [
                          // Country Code Selection Field
                          GestureDetector(
                            onTap: () => _showCountryPicker(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Country flag
                                  Text(
                                    _getCountryFlag(selectedCountryCode),
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                  const SizedBox(width: 8),
                                  // Country code
                                  Text(
                                    selectedCountryCode,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.expand_more,
                                    size: 20,
                                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Divider
                          Container(
                            height: 28,
                            width: 1,
                            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                          ),
                          const SizedBox(width: 10),
                          // Phone Number Input
                          Expanded(
                            child: TextField(
                              controller: phoneController,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: 'Mobile Number',
                                hintText: 'Enter your number',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              maxLength: 10,
                              onChanged: (value) {
                                setState(() {});
                                // Close keyboard when 10 digits are entered
                                if (value.length == 10) {
                                  FocusScope.of(context).unfocus();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (phoneController.text
                        .trim()
                        .length == 10)
                      AuthButton(
                        text: "Send OTP",
                        isLoading: isLoading,
                        onPressed: () => _sendOTP(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _sendOTP() {
    final phone = phoneController.text.trim();
    // Validate phone number: must be exactly 10 digits and numeric
    if (phone.isNotEmpty && phone.length == 10 &&
        RegExp(r'^\d{10}$').hasMatch(phone)) {
      context.read<AuthCubit>().loginWithPhone(phone);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter a valid 10-digit phone number')),
      );
    }
  }

  void _showOTPDialog() {
    _otpDialogShown = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) =>
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: OTPDialog(
              phoneNumber: phoneController.text.trim(),
              onVerify:
                  (otp) =>
                  context.read<AuthCubit>().verifyOtp(
                    phoneController.text.trim(),
                    otp,
                  ),
              onResendOTP: () {
                // Just trigger the OTP resend, don't close the dialog
                // The dialog's timer will restart automatically
                context.read<AuthCubit>().loginWithPhone(
                  phoneController.text.trim(),
                );
              },
            ),
          ),
    ).then((_) {
      if (mounted) setState(() => _otpDialogShown = false);
    });
  }

  void _closeDialogs() {
    // Close only dialogs, not the entire navigation stack
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Close any open dialogs by checking if we can pop and the current route is a dialog
      while (Navigator.of(context, rootNavigator: true).canPop()) {
        final currentRoute = ModalRoute.of(context);
        // Only pop if current route exists and is a dialog/popup (not a page route)
        if (currentRoute != null && currentRoute.isCurrent) {
          break; // We've reached the actual screen, stop popping
        }
        Navigator.of(context, rootNavigator: true).pop();
      }
    });
  }

  String _getCountryFlag(String code) {
    final country = countryCodes.firstWhere(
          (c) => c['code'] == code,
      orElse: () => countryCodes.first,
    );
    return country['flag'] ?? '🌍';
  }

  void _showCountryPicker() {
    final searchController = TextEditingController();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setModalState) {
              // Filter countries based on search query
              final filteredCountries = countryCodes.where((country) {
                final searchTerm = searchController.text.toLowerCase();
                return country['code']!.toLowerCase().contains(searchTerm) ||
                    country['country']!.toLowerCase().contains(searchTerm);
              }).toList();

              return Container(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Select Country',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => Navigator.pop(context),
                                child: const Icon(Icons.close),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Search field
                          TextField(
                            controller: searchController,
                            decoration: InputDecoration(
                              hintText: 'Search country...',
                              prefixIcon: const Icon(Icons.search),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            onChanged: (value) {
                              setModalState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                    // Country List
                    Expanded(
                      child: filteredCountries.isEmpty
                          ? Center(
                        child: Text(
                          'No countries found',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      )
                          : ListView.builder(
                        itemCount: filteredCountries.length,
                        itemBuilder: (context, index) {
                          final country = filteredCountries[index];
                          return ListTile(
                            leading: Text(
                              country['flag'] ?? '🌍',
                              style: const TextStyle(fontSize: 28),
                            ),
                            title: Text(
                              country['code'] ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            subtitle: Text(country['country'] ?? ''),
                            onTap: () {
                              setState(() {
                                selectedCountryCode =
                                    country['code'] ?? defaultCountryCode;
                              });
                              searchController.dispose();
                              Navigator.pop(context);
                            },
                            selected: selectedCountryCode == country['code'],
                            tileColor: selectedCountryCode == country['code']
                                ? Colors.grey.shade200
                                : null,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
    );
  }
}
