import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/models/address_model.dart';
import '../../../widgets/form_text_field.dart';
import '../../../widgets/section_header.dart';

import '../../../widgets/terms_conditions_checkbox.dart';
import '../widgets/navigation_buttons.dart';
import '../../job_posting/location_picker_screen.dart';
import '../../../../data/services/api_service.dart';
import '../../../../logic/bloc/auth/auth_cubit.dart';

class Step1CompanyInfo extends StatefulWidget {
  final String userId;
  final Map<String, dynamic> formData;
  final List<AddressModel> addresses;
  final VoidCallback onNext;

  const Step1CompanyInfo({
    super.key,
    required this.userId,
    required this.formData,
    required this.addresses,
    required this.onNext,
  });

  @override
  State<Step1CompanyInfo> createState() => _Step1CompanyInfoState();
}

class _Step1CompanyInfoState extends State<Step1CompanyInfo> with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  late final TextEditingController companyNameController;
  late final TextEditingController gstController;

  // FocusNodes for keyboard navigation (initialized at declaration)
  final FocusNode companyNameFocus = FocusNode();
  final FocusNode industryFocus = FocusNode();
  final FocusNode gstFocus = FocusNode();

  String? selectedIndustryId;
  String? selectedIndustryName;
  List<Map<String, String>> industries = [];
  bool isLocating = false;
  bool _showIndustryError = false;

  // Terms and Conditions states
  bool termsError = false;
  bool agreed = false;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _loadIndustries();
    _printFirebaseToken();

    // Unfocus keyboard when page loads (only once)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).unfocus();
    });
  }

  Future<void> _printFirebaseToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final token = await user.getIdToken(true);
        // Print the token to the console
        // ignore: avoid_print
        print('FIREBASE TOKEN: ' + (token ?? 'No token'));
      } else {
        // ignore: avoid_print
        print('FIREBASE TOKEN: No user logged in');
      }
    } catch (e) {
      // ignore: avoid_print
      print('FIREBASE TOKEN ERROR: ' + e.toString());
    }
  }

  void _initializeControllers() {
    companyNameController = TextEditingController(
      text: widget.formData['companyName'] ?? '',
    );
    gstController = TextEditingController(
      text: widget.formData['gst'] ?? '',
    );
    selectedIndustryId = widget.formData['industryId'];
    selectedIndustryName = widget.formData['industry'];
  }

  Future<void> _loadIndustries() async {
    try {
      final apiIndustries = await CompanyApiService.getIndustryTypeList();
      if (!mounted) return;
      setState(() {
        industries = apiIndustries;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        industries = [];
      });
    }
  }

  void _saveAndNext() {
    final isFormValid = _formKey.currentState!.validate();
    final isIndustryValid = selectedIndustryId != null;

    setState(() {
      _showIndustryError = !isIndustryValid;
    });

    if (!isFormValid || !isIndustryValid) return;

    if (widget.addresses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('⚠️ Please add at least one address to proceed'),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Add Now',
            textColor: Colors.white,
            onPressed: () {
              _showAddEditAddressDialog();
            },
          ),
        ),
      );
      return;
    }

    setState(() {
      termsError = !agreed;
    });
    if (!agreed) return;

    // Save to shared data
    widget.formData['companyName'] = companyNameController.text.trim();
    widget.formData['gst'] = gstController.text.trim();
    widget.formData['industryId'] = selectedIndustryId;
    widget.formData['industry'] = selectedIndustryName;

    // Call API to create company profile
    _createCompanyProfileAndNext();
  }

  Future<void> _createCompanyProfileAndNext() async {

    // Show loading dialog
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      );
    }

    setState(() => isLocating = true);
    try {
      // Get the authenticated phone number
      final user = FirebaseAuth.instance.currentUser;
      final authPhone = widget.formData['authPhone'] ??
                        widget.formData['phone'] ??
                        user?.phoneNumber ?? '';

      if (authPhone.isEmpty) {
        if (mounted) {
          // Removed: ScaffoldMessenger.of(context).showSnackBar(
          //   const SnackBar(
          //     content: Text('Phone number is required'),
          //     backgroundColor: Colors.red,
          //   ),
          // );
        }
        return;
      }


      // Remove +91 from authPhone if present
      String cleanAuthPhone = authPhone.startsWith('+91')
          ? authPhone.substring(3)
          : authPhone;

      // Before API call, assert all addresses have lat/lng
      for (final addr in widget.addresses) {
        assert(addr.lat != null && addr.lng != null, 'Address ${addr.unitName} missing coordinates!');
        if (addr.lat == null || addr.lng == null) {
          throw Exception('Address ${addr.unitName} missing coordinates!');
        }
      }

      // Prepare API request body
      final requestBody = {
        "companyName": widget.formData['companyName'],
        "industryId": widget.formData['industryId'],
        "gstNo": widget.formData['gst'] ?? '',
        "addresses": widget.addresses.map((addr) => {
          "address": addr.address,
          "unitName": addr.unitName,
          "city": addr.city,
          "state": addr.state,
          "pincode": addr.pincode,
          "latitude": addr.lat.toString(),
          "longitude": addr.lng.toString(),
        }).toList(),
        "authPhone": cleanAuthPhone,
      };

      print('📤 Sending company profile to backend API');
      print('   Company: ${requestBody["companyName"]}');
      print('   Industry ID: ${requestBody["industryId"]}');
      print('   Phone: $authPhone');
      print('   Addresses: ${widget.addresses.length}');

      // Call the API to create company profile
      final companyId = await CompanyApiService.createCompanyProfile(requestBody);

      if (!mounted) return;

      // Store companyId in formData for later use
      widget.formData['companyId'] = companyId;

      print('✅ Backend API returned companyId: $companyId');

      if (!mounted) return;

      // Close loading dialog and proceed to next step
      Navigator.of(context).pop();
      setState(() => isLocating = false);
      widget.onNext();
    } catch (e) {
      if (!mounted) return;

      print('❌ Backend API call failed: $e');

      // Close loading dialog on error
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() => isLocating = false);
      }
    }
  }

  @override
  void dispose() {
    companyNameFocus.dispose();
    industryFocus.dispose();
    gstFocus.dispose();
    companyNameController.dispose();
    gstController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Important for AutomaticKeepAliveClientMixin
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.disabled,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: "Company Info"),
                  const SizedBox(height: 16),
                  // FutureBuilder<String?>(
                  //   future: FirebaseAuth.instance.currentUser?.getIdToken(true),
                  //   builder: (context, snapshot) {
                  //     if (snapshot.connectionState == ConnectionState.waiting) {
                  //       return Container(
                  //         padding: const EdgeInsets.all(12),
                  //         decoration: BoxDecoration(
                  //           color: Colors.blue.shade50,
                  //           borderRadius: BorderRadius.circular(8),
                  //         ),
                  //         child: Row(
                  //           children: [
                  //             SizedBox(
                  //               width: 16,
                  //               height: 16,
                  //               child: CircularProgressIndicator(strokeWidth: 2),
                  //             ),
                  //             const SizedBox(width: 12),
                  //             Text('Loading token...', style: TextStyle(fontSize: 12)),
                  //           ],
                  //         ),
                  //       );
                  //     }
                  //
                  //     if (snapshot.hasData && snapshot.data != null) {
                  //       return Container(
                  //         width: double.infinity,
                  //         padding: const EdgeInsets.all(12),
                  //         margin: const EdgeInsets.only(bottom: 16),
                  //         decoration: BoxDecoration(
                  //           color: Colors.blue.shade50,
                  //           border: Border.all(color: Colors.blue.shade200),
                  //           borderRadius: BorderRadius.circular(8),
                  //         ),
                  //         child: Column(
                  //           crossAxisAlignment: CrossAxisAlignment.start,
                  //           children: [
                  //             Row(
                  //               children: [
                  //                 Icon(Icons.key, size: 16, color: Colors.blue.shade700),
                  //                 const SizedBox(width: 8),
                  //                 Text(
                  //                   'Firebase ID Token',
                  //                   style: TextStyle(
                  //                     fontWeight: FontWeight.bold,
                  //                     color: Colors.blue.shade700,
                  //                     fontSize: 12,
                  //                   ),
                  //                 ),
                  //               ],
                  //             ),
                  //             const SizedBox(height: 8),
                  //             SelectableText(
                  //               snapshot.data!,
                  //               style: const TextStyle(
                  //                 fontSize: 10,
                  //                 fontFamily: 'monospace',
                  //               ),
                  //             ),
                  //           ],
                  //         ),
                  //       );
                  //     }
                  //
                  //     return const SizedBox.shrink();
                  //   },
                  // ),

                  // Company Name with red asterisk
                  Text.rich(
                    TextSpan(
                      text: 'Company Name',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: ' *',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  FormTextField(
                    controller: companyNameController,
                    labelText: "Company Name",
                    focusNode: companyNameFocus,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      _CapitalizeFirstLetterFormatter(),
                    ],
                    onFieldSubmitted: (_) {
                      FocusScope.of(context).requestFocus(industryFocus);
                    },
                    validator: (v) => v!.isEmpty ? "Please enter company name" : null,
                  ),
                  const SizedBox(height: 16),

                  // Industry Type with red asterisk
                  Text.rich(
                    TextSpan(
                      text: 'Industry Type',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: ' *',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Focus(
                    focusNode: industryFocus,
                    child: DropdownSearch<String>(
                      popupProps: PopupProps.menu(
                        showSearchBox: true,
                        searchFieldProps: TextFieldProps(
                          decoration: InputDecoration(
                            hintText: "Search industry...",
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        constraints: BoxConstraints(maxHeight: 300),
                      ),
                      items: industries.map((e) => e['name']!).toList(),
                      dropdownDecoratorProps: DropDownDecoratorProps(
                        dropdownSearchDecoration: InputDecoration(
                          labelText: "Industry Type",
                          hintText: "Select or search industry",
                          border: OutlineInputBorder(),
                          errorText: _showIndustryError ? "Please select industry type" : null,
                        ),
                      ),
                      selectedItem: selectedIndustryName,
                      onChanged: (value) {
                        final selected = industries.firstWhere((e) => e['name'] == value);
                        setState(() {
                          selectedIndustryId = selected['id'];
                          selectedIndustryName = selected['name'];
                          _showIndustryError = false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  FormTextField(
                    controller: gstController,
                    labelText: "GST Number (Optional)",
                    hintText: "e.g., 27AABCU9603R1Z5",
                    maxLength: 15,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z]')),
                      LengthLimitingTextInputFormatter(15),
                      _UpperCaseTextFormatter(),
                    ],
                    focusNode: gstFocus,
                    validator: (value) {
                      if (value == null || value.isEmpty) return null;
                      if (value.length != 15) {
                        return "GST must be exactly 15 characters";
                      }
                      final gstRegex = RegExp(
                        r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$'
                      );
                      if (!gstRegex.hasMatch(value)) {
                        return "Invalid GST format";
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Addresses Section (mandatory with asterisk)
                  Text.rich(
                    TextSpan(
                      text: 'Addresses',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: ' *',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  widget.addresses.isEmpty
                      ? const SizedBox.shrink()
                      : Column(
                          children: widget.addresses.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final addr = entry.value;
                            return Card(
                              elevation: 1,
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              color: Theme.of(context).colorScheme.surface,
                              child: ListTile(
                                leading: CircleAvatar(
                                  radius: 20,
                                  backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                                  child: Icon(Icons.business, color: Theme.of(context).colorScheme.primary, size: 18),
                                ),
                                title: Text(
                                  addr.unitName,
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      addr.address,
                                      style: Theme.of(context).textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${addr.city}, ${addr.state}',
                                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                                      ),
                                    ),
                                    // Show pincode if present
                                    if (_extractPincode(addr.address) != null)
                                      Text(
                                        'Pincode:  ${_extractPincode(addr.address)}',
                                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: Theme.of(context).colorScheme.primary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: SizedBox(
                                  width: 80,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: IconButton(
                                          icon: Icon(Icons.edit, color: Theme.of(context).colorScheme.primary, size: 18),
                                          iconSize: 18,
                                          padding: EdgeInsets.zero,
                                          onPressed: () => _showAddEditAddressDialog(
                                            address: addr,
                                            index: idx,
                                          ),
                                        ),
                                      ),
                                      Flexible(
                                        child: IconButton(
                                          icon: Icon(Icons.delete, color: Theme.of(context).colorScheme.error, size: 18),
                                          iconSize: 18,
                                          padding: EdgeInsets.zero,
                                          onPressed: () {
                                            setState(() => widget.addresses.removeAt(idx));
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                  const SizedBox(height: 8),

                  // Add Address button - moved below the address list
                  Center(
                    child: ElevatedButton.icon(
                      icon: Icon(Icons.add_location, color: Theme.of(context).colorScheme.onPrimary, size: 18),
                      label: Text(
                        'Add Address',
                        style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                      onPressed: () async {
                        // Check location permission before showing dialog
                        final hasLocationPermission = await _checkLocationPermissionWithDialog();
                        if (hasLocationPermission) {
                          _showAddEditAddressDialog();
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Terms and Conditions (moved from Step 3)
                  Container(
                    decoration: (termsError)
                        ? BoxDecoration(
                            border: Border.all(
                              color: Theme.of(context).colorScheme.error,
                              width: 2.0,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          )
                        : null,
                    child: Row(
                      children: [
                        Checkbox(
                          value: agreed,
                          onChanged: (val) {
                            setState(() {
                              agreed = val ?? false;
                              if (agreed) {
                                termsError = false;
                              }
                            });
                          },
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const TermsPage(),
                                ),
                              );
                            },
                            child: Text.rich(
                              TextSpan(
                                text: "I agree to the ",
                                style: TextStyle(
                                  color: (termsError)
                                      ? Theme.of(context).colorScheme.error
                                      : null,
                                ),
                                children: [
                                  TextSpan(
                                    text: "Terms and Conditions",
                                    style: TextStyle(
                                      color: (termsError)
                                          ? Theme.of(context).colorScheme.error
                                          : Colors.blue,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                  if (termsError)
                                    TextSpan(
                                      text: " *",
                                      style: TextStyle(
                                        color: Theme.of(context).colorScheme.error,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (termsError) ...[
                    const SizedBox(height: 4),
                    Text(
                      "You must agree to the terms and conditions to proceed.",
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        NavigationButtons(
          onNext: _saveAndNext,
          nextLabel: 'Save & Next',
        ),
      ],
    );
  }

  // Address dialog methods
  // Future<void> _showAddEditAddressDialog({AddressModel? address, int? index}) async {
  //   final isEditing = address != null;
  //
  //   // Check location permission before opening dialog (only for new addresses)
  //   if (!isEditing) {
  //     final hasLocationPermission = await _checkLocationPermissionWithDialog();
  //     if (!hasLocationPermission) {
  //       return; // Don't open dialog if location is not enabled
  //     }
  //   }
  //
  //   // Create controllers OUTSIDE StatefulBuilder so they persist across rebuilds
  //   final unitNameController = TextEditingController(text: address?.unitName ?? '');
  //   final addressController = TextEditingController(text: address?.address ?? '');
  //   final cityController = TextEditingController(text: address?.city ?? '');
  //   final stateController = TextEditingController(text: address?.state ?? '');
  //   final pincodeController = TextEditingController(
  //     text: address?.pincode ?? _extractPincode(address?.address ?? '') ?? '',
  //   );
  //
  //   double? latitude = address?.lat;
  //   double? longitude = address?.lng;
  //   bool dialogIsLocating = false;
  //   String? errorMessage;
  //   bool locationFetched = isEditing; // Show fields if editing existing address
  //
  //   await showDialog<void>(
  //     context: context,
  //     barrierDismissible: false,
  //     builder: (_) {
  //       return StatefulBuilder(builder: (context, setDialogState) {
  //
  //         return AlertDialog(
  //           title: Row(
  //             children: [
  //               Icon(
  //                 isEditing ? Icons.edit_location : Icons.add_location,
  //                 color: Theme.of(context).colorScheme.primary,
  //               ),
  //               const SizedBox(width: 12),
  //               Text(isEditing ? 'Edit Address' : 'Add Address'),
  //             ],
  //           ),
  //           content: SingleChildScrollView(
  //             child: SizedBox(
  //               width: 400,
  //               child: Column(
  //                 mainAxisSize: MainAxisSize.min,
  //                 crossAxisAlignment: CrossAxisAlignment.start,
  //                 children: [
  //                   // Error message display
  //                   if (errorMessage != null) ...[
  //                     Container(
  //                       padding: const EdgeInsets.all(12),
  //                       decoration: BoxDecoration(
  //                         color: Theme.of(context).colorScheme.error.withValues(alpha: 0.1),
  //                         border: Border.all(
  //                           color: Theme.of(context).colorScheme.error,
  //                           width: 1.5,
  //                         ),
  //                         borderRadius: BorderRadius.circular(8),
  //                       ),
  //                       child: Row(
  //                         children: [
  //                           Icon(
  //                             Icons.error_outline,
  //                             color: Theme.of(context).colorScheme.error,
  //                             size: 20,
  //                           ),
  //                           const SizedBox(width: 12),
  //                           Expanded(
  //                             child: Text(
  //                               errorMessage!,
  //                               style: TextStyle(
  //                                 color: Theme.of(context).colorScheme.error,
  //                                 fontSize: 13,
  //                                 fontWeight: FontWeight.w500,
  //                               ),
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                     const SizedBox(height: 12),
  //                   ],
  //
  //                   // Show location buttons only if location is not fetched yet
  //                   if (!locationFetched) ...[
  //                     SizedBox(
  //                       width: double.infinity,
  //                       child: FilledButton.icon(
  //                         onPressed: () async {
  //                           setDialogState(() => dialogIsLocating = true);
  //                           try {
  //                             final coords = await _getCurrentLocationForDialog(
  //                               addressController,
  //                               cityController,
  //                               stateController,
  //                               pincodeController,
  //                             );
  //                             if (coords != null) {
  //                               setDialogState(() {
  //                                 latitude = coords['latitude'] as double;
  //                                 longitude = coords['longitude'] as double;
  //                                 locationFetched = true;
  //                               });
  //                             }
  //                           } catch (e) {
  //                             if (mounted) {
  //                               setDialogState(() {
  //                                 errorMessage = 'Error fetching location: $e';
  //                                 dialogIsLocating = false;
  //                               });
  //                             }
  //                           } finally {
  //                             setDialogState(() => dialogIsLocating = false);
  //                           }
  //                         },
  //                         icon: dialogIsLocating
  //                             ? const SizedBox(
  //                           width: 16,
  //                           height: 16,
  //                           child: CircularProgressIndicator(strokeWidth: 2),
  //                         )
  //                             : const Icon(Icons.my_location),
  //                         label: Text(dialogIsLocating ? 'Locating...' : 'Use My Location'),
  //                       ),
  //                     ),
  //                     const SizedBox(height: 12),
  //                     SizedBox(
  //                       width: double.infinity,
  //                       child: FilledButton.icon(
  //                         onPressed: () async {
  //                           try {
  //                             final coords = await _selectLocationOnMap(
  //                               addressController,
  //                               cityController,
  //                               stateController,
  //                               pincodeController,
  //                             );
  //                             if (coords != null) {
  //                               setDialogState(() {
  //                                 latitude = coords['latitude'] as double;
  //                                 longitude = coords['longitude'] as double;
  //                                 locationFetched = true;
  //                               });
  //                             }
  //                           } catch (e) {
  //                             if (mounted) {
  //                               setDialogState(() {
  //                                 errorMessage = 'Error selecting location: $e';
  //                               });
  //                             }
  //                           }
  //                         },
  //                         icon: const Icon(Icons.map),
  //                         label: const Text('Select on Map'),
  //                       ),
  //                     ),
  //                     const SizedBox(height: 12),
  //                   ],
  //
  //                   // Show fields only after location is fetched
  //                   if (locationFetched) ...[
  //                     Padding(
  //                       padding: const EdgeInsets.only(bottom: 4, left: 2),
  //                       child: Text(
  //                         'Unit Name',
  //                         style: Theme.of(context).textTheme.labelLarge?.copyWith(
  //                           color: Theme.of(context).colorScheme.primary,
  //                           fontWeight: FontWeight.w600,
  //                           letterSpacing: 0.5,
  //                         ),
  //                       ),
  //                     ),
  //                     TextField(
  //                       controller: unitNameController,
  //                       decoration: InputDecoration(
  //                         labelText: 'Enter unit name',
  //                         hintText: 'e.g., Main Office, Branch 1',
  //                         helperText: 'Each address must have a unique unit name.',
  //                         border: OutlineInputBorder(
  //                           borderRadius: BorderRadius.circular(8),
  //                         ),
  //                         prefixIcon: Icon(Icons.business, color: Theme.of(context).colorScheme.primary),
  //                         filled: true,
  //                         fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
  //                       ),
  //                       style: Theme.of(context).textTheme.bodyLarge,
  //                       textCapitalization: TextCapitalization.words,
  //                     ),
  //                     const SizedBox(height: 10),
  //                     Padding(
  //                     padding: const EdgeInsets.only(bottom: 4, left: 2),
  //                     child: Text.rich(
  //                       TextSpan(
  //                         text: 'Address',
  //                         style: Theme.of(context).textTheme.labelLarge?.copyWith(
  //                           color: Theme.of(context).colorScheme.primary,
  //                           fontWeight: FontWeight.w600,
  //                           letterSpacing: 0.5,
  //                         ),
  //                         children: [
  //                           TextSpan(
  //                             text: ' *',
  //                             style: TextStyle(
  //                               color: Colors.red,
  //                               fontSize: 16,
  //                               fontWeight: FontWeight.bold,
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ),
  //                   TextField(
  //                     controller: addressController,
  //                     decoration: InputDecoration(
  //                       labelText: 'Address',
  //                       hintText: 'Use location buttons above to fill',
  //                       border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
  //                       prefixIcon: const Icon(Icons.location_on),
  //                       filled: true,
  //                       fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
  //                     ),
  //                     maxLines: 2,
  //                     readOnly: true,
  //                   ),
  //                   const SizedBox(height: 12),
  //                   Padding(
  //                     padding: const EdgeInsets.only(bottom: 4, left: 2),
  //                     child: Text.rich(
  //                       TextSpan(
  //                         text: 'City',
  //                         style: Theme.of(context).textTheme.labelLarge?.copyWith(
  //                           color: Theme.of(context).colorScheme.primary,
  //                           fontWeight: FontWeight.w600,
  //                           letterSpacing: 0.5,
  //                         ),
  //                         children: [
  //                           TextSpan(
  //                             text: ' *',
  //                             style: TextStyle(
  //                               color: Colors.red,
  //                               fontSize: 16,
  //                               fontWeight: FontWeight.bold,
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ),
  //                   TextField(
  //                     controller: cityController,
  //                     decoration: InputDecoration(
  //                       labelText: 'City',
  //                       hintText: 'Auto-filled from location',
  //                       border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
  //                       prefixIcon: const Icon(Icons.location_city),
  //                       filled: true,
  //                       fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
  //                     ),
  //                     readOnly: true,
  //
  //                   ),
  //                   const SizedBox(height: 12),
  //                   Padding(
  //                     padding: const EdgeInsets.only(bottom: 4, left: 2),
  //                     child: Text.rich(
  //                       TextSpan(
  //                         text: 'State',
  //                         style: Theme.of(context).textTheme.labelLarge?.copyWith(
  //                           color: Theme.of(context).colorScheme.primary,
  //                           fontWeight: FontWeight.w600,
  //                           letterSpacing: 0.5,
  //                         ),
  //                         children: [
  //                           TextSpan(
  //                             text: ' *',
  //                             style: TextStyle(
  //                               color: Colors.red,
  //                               fontSize: 16,
  //                               fontWeight: FontWeight.bold,
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ),
  //                   TextField(
  //                     controller: stateController,
  //                     decoration: InputDecoration(
  //                       labelText: 'State',
  //                       hintText: 'Auto-filled from location',
  //                       border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
  //                       prefixIcon: const Icon(Icons.map),
  //                       filled: true,
  //                       fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
  //                     ),
  //                     readOnly: true,
  //
  //                   ),
  //                   const SizedBox(height: 12),
  //                   Padding(
  //                     padding: const EdgeInsets.only(bottom: 4, left: 2),
  //                     child: Text.rich(
  //                       TextSpan(
  //                         text: 'Pincode',
  //                         style: Theme.of(context).textTheme.labelLarge?.copyWith(
  //                           color: Theme.of(context).colorScheme.primary,
  //                           fontWeight: FontWeight.w600,
  //                           letterSpacing: 0.5,
  //                         ),
  //                         children: [
  //                           TextSpan(
  //                             text: ' *',
  //                             style: TextStyle(
  //                               color: Colors.red,
  //                               fontSize: 16,
  //                               fontWeight: FontWeight.bold,
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ),
  //                   TextField(
  //                     controller: pincodeController,
  //                     decoration: InputDecoration(
  //                       labelText: 'Pincode',
  //                       hintText: 'Auto-filled from location',
  //                       border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
  //                       prefixIcon: const Icon(Icons.pin),
  //                       helperText: 'Automatically filled when you select a location',
  //                       filled: true,
  //                       fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
  //                     ),
  //                     readOnly: true,
  //                   ),
  //                   ] else ...[
  //                     // Show message when location is not fetched yet
  //                     Container(
  //                       padding: const EdgeInsets.all(16),
  //                       decoration: BoxDecoration(
  //                         color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
  //                         borderRadius: BorderRadius.circular(8),
  //                         border: Border.all(
  //                           color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5),
  //                         ),
  //                       ),
  //                       child: Row(
  //                         children: [
  //                           Icon(
  //                             Icons.info_outline,
  //                             color: Theme.of(context).colorScheme.primary,
  //                             size: 20,
  //                           ),
  //                           const SizedBox(width: 12),
  //                           Expanded(
  //                             child: Text(
  //                               'Please use one of the buttons above to fetch your location first',
  //                               style: TextStyle(
  //                                 color: Theme.of(context).colorScheme.onSurface,
  //                                 fontSize: 13,
  //                               ),
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ],
  //
  //                 ],
  //               ),
  //             ),
  //           ),
  //           actions: [
  //             TextButton(
  //               onPressed: () {
  //
  //                 Navigator.pop(context);
  //                 WidgetsBinding.instance.addPostFrameCallback((_) {
  //                   FocusScope.of(context).unfocus();
  //                 });
  //               },
  //               child: const Text('Cancel'),
  //             ),
  //             ElevatedButton(
  //               onPressed: () {
  //                 final newUnitName = unitNameController.text.trim().toLowerCase();
  //                 final newAddress = addressController.text.trim();
  //                 final newCity = cityController.text.trim();
  //                 final newState = stateController.text.trim();
  //                 final newPincode = pincodeController.text.trim();
  //
  //                 // Validation: Unit Name
  //                 if (newUnitName.isEmpty) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Please enter a unit name';
  //                   });
  //                   return;
  //                 }
  //
  //                 // Validation: Address
  //                 if (newAddress.isEmpty) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Please enter an address';
  //                   });
  //                   return;
  //                 }
  //
  //                 // Validation: City
  //                 if (newCity.isEmpty) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Please enter a city';
  //                   });
  //                   return;
  //                 }
  //
  //                 // Validation: State
  //                 if (newState.isEmpty) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Please enter a state';
  //                   });
  //                   return;
  //                 }
  //
  //                 // Validation: Pincode
  //                 if (newPincode.isEmpty) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Please enter a pincode';
  //                   });
  //                   return;
  //                 }
  //
  //                 // Validation: Pincode format (must be 6 digits for India)
  //                 if (!RegExp(r'^\d{6}$').hasMatch(newPincode)) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Pincode must be exactly 6 digits';
  //                   });
  //                   return;
  //                 }
  //
  //                 // Check duplicate unit name
  //                 final isDuplicate = widget.addresses.asMap().entries.any((entry) {
  //                   if (isEditing && index != null && entry.key == index) return false;
  //                   return entry.value.unitName.trim().toLowerCase() == newUnitName;
  //                 });
  //                 if (isDuplicate) {
  //                   setDialogState(() {
  //                     errorMessage = '⚠️ Unit name already exists. Please use a different name';
  //                   });
  //                   return;
  //                 }
  //
  //                 final addressModel = AddressModel(
  //                   unitName: unitNameController.text.trim(),
  //                   address: newAddress,
  //                   city: newCity,
  //                   state: newState,
  //                   pincode: newPincode,
  //                   lat: latitude,
  //                   lng: longitude,
  //                 );
  //
  //                 if (isEditing && index != null) {
  //                   setState(() => widget.addresses[index] = addressModel);
  //                 } else {
  //                   setState(() => widget.addresses.add(addressModel));
  //                 }
  //
  //                 // Store pincode in formData
  //                 if (newPincode.isNotEmpty) {
  //                   widget.formData['pincode'] = newPincode;
  //                 }
  //
  //
  //                 Navigator.pop(context);
  //                 WidgetsBinding.instance.addPostFrameCallback((_) {
  //                   FocusScope.of(context).unfocus();
  //                 });
  //               },
  //               child: Text(isEditing ? 'Save' : 'Add'),
  //             ),
  //           ],
  //         );
  //       });
  //     },
  //   );
  //
  //
  // }
  Future<void> _showAddEditAddressDialog({AddressModel? address, int? index}) async {
    final isEditing = address != null;
    final unitNameController = TextEditingController(text: address?.unitName ?? '');
    final addressController = TextEditingController(text: address?.address ?? '');
    final cityController = TextEditingController(text: address?.city ?? '');
    final stateController = TextEditingController(text: address?.state ?? '');
    final pincodeController = TextEditingController(text: address?.pincode ?? _extractPincode(address?.address ?? '') ?? '');
    bool dialogIsLocating = false;
    String? errorMessage;
    bool locationFetched = isEditing; // Show fields if editing existing address
    double? latitude = address?.lat;
    double? longitude = address?.lng;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return StatefulBuilder(builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_location : Icons.add_location,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Text(isEditing ? 'Edit Address' : 'Add Address'),
              ],
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Error message display
                    if (errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error.withValues(alpha: 0.1),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.error,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Theme.of(context).colorScheme.error,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                errorMessage!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Show location buttons only if location is not fetched yet
                    if (!locationFetched) ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () async {
                            setDialogState(() => dialogIsLocating = true);
                            try {
                              final coords = await _getCurrentLocationForDialog(
                                addressController,
                                cityController,
                                stateController,
                                pincodeController,
                              );
                              if (coords != null) {
                                setDialogState(() {
                                  latitude = coords['latitude'] as double;
                                  longitude = coords['longitude'] as double;
                                  locationFetched = true;
                                });
                              }
                            } finally {
                              setDialogState(() => dialogIsLocating = false);
                            }
                          },
                          icon: dialogIsLocating
                              ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                              : const Icon(Icons.my_location),
                          label: Text(dialogIsLocating ? 'Locating...' : 'Use My Location'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () async {
                            try {
                              final coords = await _selectLocationOnMap(
                                addressController,
                                cityController,
                                stateController,
                                pincodeController,
                              );
                              if (coords != null) {
                                setDialogState(() {
                                  latitude = coords['latitude'] as double;
                                  longitude = coords['longitude'] as double;
                                  locationFetched = true;
                                });
                              }
                            } catch (e) {
                              if (mounted) {
                                setDialogState(() {
                                  errorMessage = 'Error selecting location: $e';
                                });
                              }
                            }
                          },
                          icon: const Icon(Icons.map),
                          label: const Text('Select on Map'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Show fields only after location is fetched
                    if (locationFetched) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, left: 2),
                        child: Text(
                          'Unit Name',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      TextField(
                        controller: unitNameController,
                        decoration: InputDecoration(
                          labelText: 'Enter unit name',
                          hintText: 'e.g., Main Office, Branch 1',
                          helperText: 'Each address must have a unique unit name.',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          prefixIcon: Icon(Icons.business, color: Theme.of(context).colorScheme.primary),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
                        ),
                        style: Theme.of(context).textTheme.bodyLarge,
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, left: 2),
                        child: Text.rich(
                          TextSpan(
                            text: 'Address',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextField(
                        controller: addressController,
                        decoration: InputDecoration(
                          labelText: 'Address',
                          hintText: 'Use location buttons above to fill',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          prefixIcon: const Icon(Icons.location_on),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
                        ),
                        maxLines: 2,
                        //readOnly: true,

                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, left: 2),
                        child: Text.rich(
                          TextSpan(
                            text: 'City',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextField(
                        controller: cityController,
                        decoration: InputDecoration(
                          labelText: 'City',
                          hintText: 'Auto-filled from location',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          prefixIcon: const Icon(Icons.location_city),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
                        ),
                        readOnly: true,

                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, left: 2),
                        child: Text.rich(
                          TextSpan(
                            text: 'State',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextField(
                        controller: stateController,
                        decoration: InputDecoration(
                          labelText: 'State',
                          hintText: 'Auto-filled from location',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          prefixIcon: const Icon(Icons.map),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
                        ),
                        readOnly: true,

                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4, left: 2),
                        child: Text.rich(
                          TextSpan(
                            text: 'Pincode',
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextField(
                        controller: pincodeController,
                        decoration: InputDecoration(
                          labelText: 'Pincode',
                          hintText: 'Auto-filled from location',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          prefixIcon: const Icon(Icons.pin),
                          helperText: 'Automatically filled when you select a location',
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(30),
                        ),
                        readOnly: true,
                      ),
                    ] else ...[
                      // Show message when location is not fetched yet
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Theme.of(context).colorScheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Please use one of the buttons above to fetch your location first',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    FocusScope.of(context).unfocus();
                  });
                },
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final newUnitName = unitNameController.text.trim().toLowerCase();
                  final newAddress = addressController.text.trim();
                  final newCity = cityController.text.trim();
                  final newState = stateController.text.trim();
                  final newPincode = pincodeController.text.trim();

                  // Validation: Unit Name
                  if (newUnitName.isEmpty) {
                    setDialogState(() {
                      errorMessage = '⚠️ Please enter a unit name';
                    });
                    return;
                  }

                  // Validation: Address
                  if (newAddress.isEmpty) {
                    setDialogState(() {
                      errorMessage = '⚠️ Please enter an address';
                    });
                    return;
                  }

                  // Validation: City
                  if (newCity.isEmpty) {
                    setDialogState(() {
                      errorMessage = '⚠️ Please enter a city';
                    });
                    return;
                  }

                  // Validation: State
                  if (newState.isEmpty) {
                    setDialogState(() {
                      errorMessage = '⚠️ Please enter a state';
                    });
                    return;
                  }

                  // Validation: Pincode
                  if (newPincode.isEmpty) {
                    setDialogState(() {
                      errorMessage = '⚠️ Please enter a pincode';
                    });
                    return;
                  }

                  // Validation: Pincode format (must be 6 digits for India)
                  if (!RegExp(r'^\d{6}$').hasMatch(newPincode)) {
                    setDialogState(() {
                      errorMessage = '⚠️ Pincode must be exactly 6 digits';
                    });
                    return;
                  }

                  // Check duplicate unit name
                  final isDuplicate = widget.addresses.asMap().entries.any((entry) {
                    if (isEditing && index != null && entry.key == index) return false;
                    return entry.value.unitName.trim().toLowerCase() == newUnitName;
                  });
                  if (isDuplicate) {
                    setDialogState(() {
                      errorMessage = '⚠️ Unit name already exists. Please use a different name';
                    });
                    return;
                  }

                  final addressModel = AddressModel(
                    unitName: unitNameController.text.trim(),
                    address: newAddress,
                    city: newCity,
                    state: newState,
                    pincode: newPincode,
                    lat: latitude,
                    lng: longitude,
                  );

                  if (isEditing && index != null) {
                    setState(() => widget.addresses[index] = addressModel);
                  } else {
                    setState(() => widget.addresses.add(addressModel));
                  }

                  // Store pincode in formData
                  if (newPincode.isNotEmpty) {
                    widget.formData['pincode'] = newPincode;
                  }

                  Navigator.pop(context);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    FocusScope.of(context).unfocus();
                  });
                },
                child: Text(isEditing ? 'Save' : 'Add'),
              ),
            ],
          );
        });
      },
    );
  }


  // Utility: Extracts a 6-digit pincode from a string (common in India)
  String? _extractPincode(String address) {
    final match = RegExp(r'\b\d{6}\b').firstMatch(address);
    return match?.group(0);
  }

  /// Check location permissions and show dialog if location is disabled
  Future<bool> _checkLocationPermissionWithDialog() async {
    try {
      // Check if location service is enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          // Show dialog asking user to enable location
          final shouldOpenSettings = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              icon: Icon(
                Icons.location_off,
                color: Theme.of(context).colorScheme.error,
                size: 40,
              ),
              title: const Text('Location Services Disabled'),
              content: const Text(
                'Location services are currently disabled. Please enable location services to add an address.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Enable Location'),
                ),
              ],
            ),
          );

          if (shouldOpenSettings == true) {
            await Geolocator.openLocationSettings();
          }
        }
        return false;
      }

      // Check location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // Request permission
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          // Show dialog explaining permission is required
          final shouldOpenSettings = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              icon: Icon(
                Icons.location_off,
                color: Theme.of(context).colorScheme.error,
                size: 40,
              ),
              title: const Text('Location Permission Required'),
              content: const Text(
                'This app needs location permission to add addresses. Please allow location access in app settings.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Open Settings'),
                ),
              ],
            ),
          );

          if (shouldOpenSettings == true) {
            await Geolocator.openAppSettings();
          }
        }
        return false;
      }

      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking location: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      return false;
    }
  }

  Future<Map<String, double>?> _getCurrentLocationForDialog(
    TextEditingController addressController,
    TextEditingController cityController,
    TextEditingController stateController,
    [TextEditingController? pincodeController]
  ) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enable location services')),
          );
        }
        return null;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied')),
          );
        }
        return null;
      }
      final position = await Geolocator.getCurrentPosition();
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        // Update controllers directly without setState to avoid parent widget rebuilds
        addressController.text = [
          place.street,
          place.subLocality,
          place.locality,
        ].where((e) => e != null && e.isNotEmpty).join(', ');
        cityController.text = place.locality ?? '';
        stateController.text = place.administrativeArea ?? '';
        if (pincodeController != null) {
          pincodeController.text = place.postalCode ?? '';
        }

        // Return coordinates
        return {
          'latitude': position.latitude,
          'longitude': position.longitude,
        };
      }
      return null;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get location: $e')),
        );
      }
      return null;
    }
  }

  Future<Map<String, double>?> _selectLocationOnMap(
    TextEditingController addressController,
    TextEditingController cityController,
    TextEditingController stateController,
    [TextEditingController? pincodeController]
  ) async {
    final LatLng? selectedLocation = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (context) => const LocationPickerScreen(
          initialLocation: LatLng(28.6139, 77.2090),
        ),
      ),
    );

    if (selectedLocation != null) {
      try {
        final placemarks = await placemarkFromCoordinates(
          selectedLocation.latitude,
          selectedLocation.longitude,
        );

        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          // Update controllers directly without setState to avoid parent widget rebuilds
          addressController.text = [
            place.street,
            place.subLocality,
            place.locality,
          ].where((e) => e != null && e.isNotEmpty).join(', ');

          cityController.text = place.locality ?? '';
          stateController.text = place.administrativeArea ?? '';
          if (pincodeController != null) {
            pincodeController.text = place.postalCode ?? '';
          }
        }

        // Return coordinates
        return {
          'latitude': selectedLocation.latitude,
          'longitude': selectedLocation.longitude,
        };
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Location error: $e')),
          );
        }
        return null;
      }
    }
    return null;
  }

  @override
  bool get wantKeepAlive => true;
}

class _CapitalizeFirstLetterFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }

    final text = newValue.text;
    final capitalizedText = text[0].toUpperCase() + text.substring(1);

    return TextEditingValue(
      text: capitalizedText,
      selection: newValue.selection,
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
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

/// Helper to fetch pincode from coordinates
Future<String?> getPincodeFromLatLng(double lat, double lng) async {
  try {
    List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
    if (placemarks.isNotEmpty) {
      return placemarks.first.postalCode;
    }
  } catch (e) {
    // Optionally handle error
  }
  return null;
}

