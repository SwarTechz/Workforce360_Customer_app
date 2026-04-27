import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sms_autofill/sms_autofill.dart';

import '../../logic/bloc/auth/auth_cubit.dart';
import '../../logic/bloc/auth/auth_state.dart';

class OTPDialog extends StatefulWidget {
  final String phoneNumber;
  final Function(String otp) onVerify;
  final VoidCallback onResendOTP;
  final int initialCountdown;

  const OTPDialog({
    super.key,
    required this.phoneNumber,
    required this.onVerify,
    required this.onResendOTP,
    this.initialCountdown = 60,
  });

  @override
  State<OTPDialog> createState() => _OTPDialogState();
}

class _OTPDialogState extends State<OTPDialog> with CodeAutoFill {
  final TextEditingController otpController = TextEditingController();
  late int countdown;
  Timer? timer;
  bool isOTPValid = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    countdown = widget.initialCountdown;
    _startTimer();
    otpController.addListener(_onOTPChanged);
    
    // Start listening for SMS auto-fill
    listenForCode();
  }

  void _onOTPChanged() {
    setState(() {
      isOTPValid = otpController.text.trim().length == 6;
      // Clear error message when user starts typing
      if (errorMessage != null) {
        errorMessage = null;
      }
    });

    // Close keyboard when 6 digits are entered
    if (otpController.text.length == 6) {
      FocusScope.of(context).unfocus();
    }
  }

  @override
  void codeUpdated() {
    // Called when SMS is auto-filled
    final autoFilledCode = code;
    if (autoFilledCode != null && autoFilledCode.isNotEmpty) {
      setState(() {
        isOTPValid = autoFilledCode.length == 6;
        // Clear error message when auto-fill updates
        if (errorMessage != null) {
          errorMessage = null;
        }
      });

      // Auto-submit when 6 digits are auto-filled
      if (autoFilledCode.length == 6) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onVerify(autoFilledCode);
          }
        });
      }
    }
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (countdown > 0) {
        setState(() => countdown--);
      } else {
        timer?.cancel();
        timer = null;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    otpController.removeListener(_onOTPChanged);
    otpController.dispose();
    timer?.cancel();
    cancel(); // Cancel auto-fill listener
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocConsumer<AuthCubit, AuthState>(
      listenWhen: (previous, current) {
        // Listen to all state changes to ensure we catch errors
        return true;
      },
      listener: (context, state) {
        print('🔍 OTPDialog listener - State: ${state.runtimeType}');
        if (state is AuthNeedsRegistration || state is AuthAuthenticated) {
          print('✅ OTP verified successfully - closing dialog');
          Navigator.of(context).pop();
        }
        if (state is OTPError) {
          print('❌ OTP Error received: ${state.message}');
          // Parse the error message to provide user-friendly feedback
          final userFriendlyMessage = _getUserFriendlyErrorMessage(state.message);
          print('📝 Converted message: $userFriendlyMessage');
          setState(() {
            errorMessage = userFriendlyMessage;
            otpController.clear();
          });
        }
      },
      builder: (context, state) {
        bool isLoading = state is AuthLoading;

        return AlertDialog(
          title: const Text("Enter OTP"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Error Message Display
              if (errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    border: Border.all(color: Colors.red, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error, color: Colors.red, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
               TextField(
                 controller: otpController,
                 keyboardType: TextInputType.number,
                 inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                 maxLength: 6,
                 enabled: !isLoading,
                 decoration: InputDecoration(
                   labelText: "OTP",
                   counterText: "",
                   hintText: "Enter or receive 6-digit OTP",
                   border: OutlineInputBorder(
                     borderRadius: BorderRadius.circular(8),
                     borderSide: BorderSide(
                       color: errorMessage != null ? Colors.red : theme.colorScheme.outline,
                     ),
                   ),
                   enabledBorder: OutlineInputBorder(
                     borderRadius: BorderRadius.circular(8),
                     borderSide: BorderSide(
                       color: errorMessage != null ? Colors.red : theme.colorScheme.outline,
                       width: errorMessage != null ? 2 : 1,
                     ),
                   ),
                   focusedBorder: OutlineInputBorder(
                     borderRadius: BorderRadius.circular(8),
                     borderSide: BorderSide(
                       color: errorMessage != null ? Colors.red : theme.colorScheme.primary,
                       width: 2,
                     ),
                   ),
                 ),
               ),
              const SizedBox(height: 8),
              Text(
                countdown > 0
                    ? "Resend OTP in $countdown sec"
                    : "You can resend OTP now",
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            if (countdown <= 0)
              TextButton(
                onPressed: () {
                  widget.onResendOTP();
                  countdown = widget.initialCountdown;
                  _startTimer();
                  setState(() => errorMessage = null);
                },
                child: const Text("Resend OTP"),
              ),
            TextButton(
              onPressed:
              isLoading || !isOTPValid
                  ? null
                  : () {
                final code = otpController.text.trim();
                widget.onVerify(code);
              },
              child:
              isLoading
                  ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Text("Verify"),
            ),
          ],
        );
      },
    );
  }

  /// Convert technical error messages to user-friendly messages
  String _getUserFriendlyErrorMessage(String technicalError) {
    final errorLower = technicalError.toLowerCase();

    // Incorrect OTP (wrong code)
    if (errorLower.contains('invalid-verification-code') ||
        errorLower.contains('invalid code') ||
        errorLower.contains('wrong code') ||
        errorLower.contains('credential') ||
        errorLower.contains('sms code')) {
      return '❌ Incorrect OTP. Please enter the correct 6-digit code sent to your phone.';
    }

    // OTP expired
    if (errorLower.contains('expire') ||
        errorLower.contains('session') ||
        errorLower.contains('expired')) {
      return '⏰ OTP has expired. Please request a new one by clicking "Resend OTP".';
    }

    // Network/connectivity issues
    if (errorLower.contains('network') ||
        errorLower.contains('connection') ||
        errorLower.contains('timeout')) {
      return '🌐 Network error. Please check your internet connection and try again.';
    }

    // Too many attempts
    if (errorLower.contains('too many') ||
        errorLower.contains('temporarily blocked') ||
        errorLower.contains('try again later')) {
      return '🔒 Too many incorrect attempts. Please try again later.';
    }

    // Default message
    return '❌ OTP verification failed. Please check the code and try again.';
  }
}
