import 'package:flutter/material.dart';
import '../../../data/models/address_model.dart';
import 'steps/step_1_company_info.dart';
import 'steps/step_2_contact_info.dart';
import 'steps/step_3_documents.dart';
import 'widgets/step_indicator.dart';

/// Registration Flow Screen - Clean 3-Step Approach
///
/// This is the primary entry point for the company registration flow.
/// It orchestrates a 3-step registration process with:
/// - Step 1: Company Information (name, industry, GST, addresses)
/// - Step 2: Contact Information (contact person, phone, email)
/// - Step 3: Document Upload (certificates, ID, logo)
///
/// All data is shared between steps via _formData and _addresses.
/// Navigation is smooth with PageView transitions.

class RegistrationFlowScreen extends StatefulWidget {
  final String userId;

  const RegistrationFlowScreen({super.key, required this.userId});

  @override
  State<RegistrationFlowScreen> createState() => _RegistrationFlowScreenState();
}

class _RegistrationFlowScreenState extends State<RegistrationFlowScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;

  // Shared data between steps
  final Map<String, dynamic> _formData = {};
  final List<AddressModel> _addresses = [];

  void _nextStep() {
    if (_currentStep < 2) {
      setState(() => _currentStep++);
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _skipStep() {
    _nextStep();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentStep > 0) {
          _previousStep();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Company Registration'),
          automaticallyImplyLeading: _currentStep == 0,
          actions: null,
        ),
        body: Column(
          children: [
            // Step Indicator - Shows progress (1/2/3)
            StepIndicator(currentStep: _currentStep),

            // Step Content - PageView for smooth transitions
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  // Step 1: Company Information
                  Step1CompanyInfo(
                    userId: widget.userId,
                    formData: _formData,
                    addresses: _addresses,
                    onNext: _nextStep,
                  ),

                  // Step 2: Contact Information
                  Step2ContactInfo(
                    formData: _formData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                    isOptional: true,
                  ),

                  // Step 3: Document Upload
                  Step3Documents(
                    userId: widget.userId,
                    formData: _formData,
                    addresses: _addresses,
                    onBack: _previousStep,
                    isOptional: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

