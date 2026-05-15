import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:dropdown_search/dropdown_search.dart';

import '../../../core/constants/country_codes.dart';
import '../../../data/services/api_service.dart';
import '../../../data/models/registration_model.dart';
import '../../../data/models/profile_models.dart';
import '../../../data/models/address_model.dart';
import '../../../data/models/location_data_model.dart';
import '../../../data/models/block_record_model.dart' as block_model;
import '../../../data/services/profile_service.dart';
import '../../widgets/document_preview_card.dart';
import '../bank_details/bank_details_screen.dart';
import '../block_history/block_history_page.dart';
import '../job_posting/location_picker_screen.dart';

/// Helper class to manage upload dialog state
class _UploadState {
  bool isUploading = false;
  String? uploadedFileUrl;
  String? errorMessage;
}

class ProfilePage extends StatefulWidget {
  final String companyId;

  const ProfilePage({super.key, required this.companyId});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ProfileService _profileService = ProfileService();


  static const String _mainOfficeUnitName = 'Main Office';

  CompanyRegistration? _company;
  BankDetails? _bankDetails;
  ProfileStats _stats = ProfileStats.empty();
  block_model.AccountStatus _accountStatus = block_model.AccountStatus.active;
  block_model.BlockRecord? _activeBlockRecord;

  bool _loading = true;
  bool _uploading = false;
  bool _isMigratingAddress = false;

  // Industry dropdown variables
  List<Map<String, String>> industries = [];
  String? selectedIndustryId;
  String? selectedIndustryName;

  // Document storage - fetched when page loads
  Map<String, List<String>> _documentUrls = {
    'regCertificate': [],
    'gst': [],
    'id_proof': [],
    'companyPhotos': [],
  };

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

   Future<void> _loadProfile() async {
     if (mounted) {
       setState(() => _loading = true);
     }
     try {
       // Load from API
       final apiProfile = await _profileService.loadProfileFromApi();

       if (!mounted) return;

       // Convert API model to CompanyRegistration
       final documentsByType = apiProfile.getDocumentsByType();
       final primaryAddress = apiProfile.getPrimaryAddress();

       // Clean contact phone number - remove country code if present
       String cleanContactPhone = apiProfile.contactPhone;
       if (cleanContactPhone.startsWith('+91')) {
         cleanContactPhone = cleanContactPhone.substring(3);
       } else if (cleanContactPhone.startsWith('91') && cleanContactPhone.length > 10) {
         cleanContactPhone = cleanContactPhone.substring(2);
       }
       // Keep only digits and last 10 digits
       cleanContactPhone = cleanContactPhone.replaceAll(RegExp(r'[^0-9]'), '');
       if (cleanContactPhone.length > 10) {
         cleanContactPhone = cleanContactPhone.substring(cleanContactPhone.length - 10);
       }

       final company = CompanyRegistration(
         companyId: apiProfile.id,
         userId: apiProfile.firebaseUid,
         companyName: apiProfile.companyName,
         industry: apiProfile.industryName,
         industryId: apiProfile.industryId,
         gst: apiProfile.gstNumber,
         contactPersonName: apiProfile.contactPersonName,
         email: apiProfile.contactEmail,
         phone: cleanContactPhone,
         countryCode: apiProfile.contactCountryCode,
         registeredPhoneNumber: apiProfile.authPhone != null
             ? apiProfile.authPhone!.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^91'), '').padLeft(10, '0')
             : null,
         // Use primary address or empty values
         address: primaryAddress?.address ?? '',
         city: primaryAddress?.city ?? '',
         state: primaryAddress?.state ?? '',
         pincode: primaryAddress?.pincode ?? '',
         location: primaryAddress != null
             ? LocationData(lat: primaryAddress.lat, lng: primaryAddress.lng)
             : null,
         logoUrl: apiProfile.getLogoUrl(),
         addresses: apiProfile.addresses,
         regCertificateUrls: documentsByType['regCertificate'] ?? [],
         gstCertificateUrls: documentsByType['gst'] ?? [],
         idProofUrls: documentsByType['id_proof'] ?? [],
         companyPhotosUrls: documentsByType['companyphotos'] ?? [],
         createdAt: apiProfile.createdAt,
       );
       // Debug: Log addresses being set in CompanyRegistration
       print('📦 CompanyRegistration created with ${company.addresses.length} addresses');
       for (int i = 0; i < company.addresses.length; i++) {
         print('   [$i] unitName="${company.addresses[i].unitName}", address="${company.addresses[i].address}"');
       }

       setState(() {
         _company = company;
         // Initialize empty stats (can be loaded separately if needed)
         _stats = ProfileStats.empty();
         // Set account status based on API response
         _accountStatus = apiProfile.status == 'BLOCKED'
             ? block_model.AccountStatus.blocked
             : block_model.AccountStatus.active;
         // Extract bank details from API response
         _bankDetails = apiProfile.getPrimaryBankDetails();
         _activeBlockRecord = null; // Block records not in API response
       });

       // Fetch all documents when profile loads
       await _fetchAllDocuments();

     } catch (e) {
       debugPrint('Failed to load profile: $e');
       if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(
               content: Text('Failed to load profile: $e'),
               backgroundColor: Colors.red),
         );
       }
     } finally {
       if (mounted) {
         setState(() => _loading = false);
       }
     }
   }

  Future<void> _forceRefreshProfile() async {
    await _loadProfile();
  }

  /// Fetch documents for all types when page loads
  Future<void> _fetchAllDocuments() async {
    try {
      print('\n📄 Fetching all documents from API on page load');

      // Define document types to fetch
      final documentTypes = [
        ('CRC', 'regCertificate'),
        ('GST', 'gst'),
        ('IDP', 'id_proof'),
        ('CPHOTO', 'companyPhotos'),
      ];

      // Fetch each document type
      for (var (apiType, storageType) in documentTypes) {
        try {
          print('   Fetching $apiType documents...');
          final response = await CompanyApiService.getCompanyDocument(apiType);

          if (response['success'] && response['data'] != null) {
            final data = response['data'];
            final List<String> urls = [];

            if (data is List) {
              for (var doc in data) {
                if (doc['document_url'] != null) {
                  urls.add(doc['document_url'].toString());
                }
              }
            }

            if (mounted) {
              setState(() {
                _documentUrls[storageType] = urls;
              });
            }

            print('   ✅ $apiType: ${urls.length} document(s) fetched');
          } else {
            print('   ⚠️ $apiType: No documents found or API error');
            if (mounted) {
              setState(() {
                _documentUrls[storageType] = [];
              });
            }
          }
        } catch (e) {
          print('   ❌ Error fetching $apiType documents: $e');
          if (mounted) {
            setState(() {
              _documentUrls[storageType] = [];
            });
          }
        }
      }

      print('📄 All documents fetched successfully');
    } catch (e) {
      print('❌ Error in _fetchAllDocuments: $e');
    }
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


  /// View documents without fetching - they're already loaded on page init
  Future<void> _fetchAndViewDocuments(String storageFolder, String title) async {
    try {
      print('\n📄 Opening documents viewer');
      print('   Document Type: $storageFolder');
      print('   Title: $title');

      // Get pre-fetched documents
      final urls = _documentUrls[storageFolder] ?? [];

      if (urls.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('No $title documents found'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      print('✅ Documents available');
      print('   Count: ${urls.length}');
      print('   URLs: $urls');

      // Open viewer with pre-fetched URLs
      if (mounted) {
        _openDocumentsViewer(urls, title);
      }
    } catch (e) {
      print('❌ Error opening documents: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error viewing documents: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _openDocumentsViewer(List<String> urls, String title) {
    if (urls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('No $title documents available'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) {
        return Dialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            constraints: const BoxConstraints(maxHeight: 600, maxWidth: 700),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.folder_open,
                      color: Theme.of(context).colorScheme.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor:
                        Theme.of(context).colorScheme.surface,
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),
                // Document count info
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${urls.length} document(s) uploaded',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: urls.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final url = urls[i];
                      return DocumentPreviewCard(
                        documentUrl: url,
                        documentName: title,
                        index: i,
                      );
                    },
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectLocationOnMapForAddress(
      TextEditingController addressController,
      TextEditingController cityController,
      TextEditingController stateController,
      TextEditingController pincodeController,
      ValueNotifier<bool> isLocatingNotifier,
      ValueNotifier<bool> isLocationFetchedNotifier,
      ValueNotifier<double?> latitudeNotifier,
      ValueNotifier<double?> longitudeNotifier,
      ) async {
    final LatLng? selectedLocation = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(
          initialLocation: const LatLng(28.6139, 77.2090), // Default to Delhi
        ),
      ),
    );

    if (selectedLocation != null) {
      isLocatingNotifier.value = true;

      try {
        final placemarks = await placemarkFromCoordinates(
          selectedLocation.latitude,
          selectedLocation.longitude,
        );

        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          final street = place.street ?? '';
          final subLocality = place.subLocality ?? '';
          final locality = place.locality ?? '';
          final city = place.locality ?? '';
          final state = place.administrativeArea ?? '';
          final pincode = place.postalCode ?? '';

          // Build address from available components
          List<String> addressParts = [];
          if (street.isNotEmpty) addressParts.add(street);
          if (subLocality.isNotEmpty && subLocality != street) addressParts.add(subLocality);
          if (locality.isNotEmpty && locality != subLocality) addressParts.add(locality);

          final addressText = addressParts.isNotEmpty
              ? addressParts.join(', ')
              : 'Selected Location (${selectedLocation.latitude.toStringAsFixed(4)}, ${selectedLocation.longitude.toStringAsFixed(4)})';

          addressController.text = addressText;
          cityController.text = city;
          stateController.text = state;
          pincodeController.text = pincode;

          // ✅ Store latitude and longitude
          latitudeNotifier.value = selectedLocation.latitude;
          longitudeNotifier.value = selectedLocation.longitude;

          isLocationFetchedNotifier.value = true; // ✅ Mark location as fetched

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location selected from map successfully'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          addressController.text = 'Selected Location (${selectedLocation.latitude.toStringAsFixed(4)}, ${selectedLocation.longitude.toStringAsFixed(4)})';

          // ✅ Store latitude and longitude
          latitudeNotifier.value = selectedLocation.latitude;
          longitudeNotifier.value = selectedLocation.longitude;

          isLocationFetchedNotifier.value = true; // ✅ Mark location as fetched
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to get address from location: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        isLocatingNotifier.value = false;
      }
    }
  }

  Future<void> _showAddEditAddressDialog(AddressModel? address, int index) async {
    final isEditing = address != null;

    // ✅ Create controllers OUTSIDE the builder to prevent lifecycle issues
    final unitNameController = TextEditingController(text: address?.unitName ?? '');
    final addressController = TextEditingController(text: address?.address ?? '');
    final cityController = TextEditingController(text: address?.city ?? '');
    final stateController = TextEditingController(text: address?.state ?? '');
    final pincodeController = TextEditingController(text: address?.pincode ?? '');

    // ✅ Use ValueNotifier for dialog-local state to avoid recursion
    final isSavingNotifier = ValueNotifier<bool>(false);
    final isLocatingNotifier = ValueNotifier<bool>(false);
    // ✅ Track if location has been fetched
    final isLocationFetchedNotifier = ValueNotifier<bool>(isEditing && address!.address.isNotEmpty);

    // ✅ ValueNotifiers for latitude and longitude
    final latitudeNotifier = ValueNotifier<double?>(address?.lat);
    final longitudeNotifier = ValueNotifier<double?>(address?.lng);

    // ✅ If editing and coordinates are missing, auto-fetch them
    if (isEditing && (address!.lat == null || address.lng == null) && address.address.isNotEmpty) {
      print('🔍 Edit Address: Coordinates missing, auto-fetching...');
      print('   Address: ${address.address}, City: ${address.city}, State: ${address.state}');
      isLocatingNotifier.value = true;
      try {
        final String fullAddress = '${address.address}, ${address.city}, ${address.state}';
        final locations = await locationFromAddress(fullAddress);
        if (locations.isNotEmpty) {
          final location = locations.first;
          latitudeNotifier.value = location.latitude;
          longitudeNotifier.value = location.longitude;
          print('✅ Coordinates fetched: lat=${location.latitude}, lng=${location.longitude}');
        }
      } catch (e) {
        print('⚠️ Failed to fetch coordinates: $e');
        // Even if geocoding fails, mark as fetched so user can proceed
        // The default coordinates will be used (if address has address field)
      } finally {
        isLocatingNotifier.value = false;
      }
    }


    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) {
          return StatefulBuilder(builder: (context, setDialogState) {
            // ✅ Controllers reused, not recreated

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
              content: ValueListenableBuilder<bool>(
                valueListenable: isSavingNotifier,
                builder: (context, isSaving, _) {
                  return SizedBox(
                    width: 400,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ValueListenableBuilder<bool>(
                            valueListenable: isLocatingNotifier,
                            builder: (context, isLocating, _) {
                              return SizedBox(
                                width: double.infinity,
                                child: FilledButton.tonalIcon(
                                  onPressed: isLocating || isSaving
                                      ? null
                                      : () async {
                                    isLocatingNotifier.value = true;
                                    try {
                                      final addressData = await _profileService.getCurrentLocation();
                                      addressController.text = addressData.address;
                                      cityController.text = addressData.city;
                                      stateController.text = addressData.state;
                                      pincodeController.text = addressData.pincode;

                                      // ✅ Capture latitude and longitude from getCurrentLocation
                                      latitudeNotifier.value = addressData.latitude;
                                      longitudeNotifier.value = addressData.longitude;

                                      isLocationFetchedNotifier.value = true; // ✅ Mark location as fetched
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                              content: Text('Location fetched successfully'),
                                              backgroundColor: Colors.green),
                                        );
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                              content: Text('Failed to get location: $e'),
                                              backgroundColor: Colors.red),
                                        );
                                      }
                                    } finally {
                                      isLocatingNotifier.value = false;
                                    }
                                  },
                                  icon: isLocating
                                      ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Icon(Icons.my_location),
                                  label: Text(isLocating ? 'Locating...' : 'Use Current Location'),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: isLocatingNotifier.value || isSaving
                                  ? null
                                  : () async {
                                await _selectLocationOnMapForAddress(
                                  addressController,
                                  cityController,
                                  stateController,
                                  pincodeController,
                                  isLocatingNotifier,
                                  isLocationFetchedNotifier,
                                  latitudeNotifier,
                                  longitudeNotifier,
                                );
                              },
                              icon: const Icon(Icons.map),
                              label: const Text('Select Location on Map'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // ✅ Only show address fields after location is fetched
                          ValueListenableBuilder<bool>(
                            valueListenable: isLocationFetchedNotifier,
                            builder: (context, isLocationFetched, _) {
                              if (!isLocationFetched) {
                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Please fetch location to populate address fields',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ),
                                );
                              }

                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextField(
                                    controller: unitNameController,
                                    decoration: InputDecoration(
                                      labelText: 'Unit Name',
                                      hintText: 'e.g., Main Office, Branch 1',
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.business),
                                      filled: true,
                                      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                    ),
                                    textCapitalization: TextCapitalization.words,
                                    enabled: !isSaving,
                                  ),
                                  const SizedBox(height: 20),

                                  TextField(
                                    controller: addressController,
                                    decoration: InputDecoration(
                                      labelText: 'Street Address',
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.location_on_outlined),
                                      filled: true,
                                      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                    ),
                                    maxLines: 2,
                                    enabled: !isSaving,
                                  ),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: cityController,
                                    decoration: InputDecoration(
                                      labelText: 'City',
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.location_city),
                                      filled: true,
                                      fillColor: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest
                                          .withValues(alpha: 0.3),
                                    ),
                                    textCapitalization: TextCapitalization.words,
                                    readOnly: true,// Disable editing
                                  ),

                                  const SizedBox(height: 16),

                                  TextField(
                                    controller: stateController,
                                    decoration: InputDecoration(
                                      labelText: 'State',
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.map),
                                      filled: true,
                                      fillColor: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest
                                          .withValues(alpha: 0.3),
                                    ),
                                    textCapitalization: TextCapitalization.words,
                                    readOnly: true,
                                  ),

                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: pincodeController,
                                    decoration: InputDecoration(
                                      labelText: 'Pincode',
                                      border: const OutlineInputBorder(),
                                      prefixIcon: const Icon(Icons.mail),
                                      filled: true,
                                      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                    ),
                                    keyboardType: TextInputType.number,
                                    readOnly: true,
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              actions: [
                TextButton(
                  onPressed: isSavingNotifier.value ? null : () {
                    Navigator.of(context).pop();
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSavingNotifier.value
                      ? null
                      : () async {
                    final unitName = unitNameController.text.trim();
                    final addressText = addressController.text.trim();
                    final city = cityController.text.trim();
                    final state = stateController.text.trim();

                    if (unitName.isEmpty || addressText.isEmpty || city.isEmpty || state.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Please fill all fields'),
                            backgroundColor: Colors.orange),
                      );
                      return;
                    }

                    // Duplicate unit name check (case-insensitive, trimmed)
                    final existingNames = (_company?.addresses ?? [])
                        .asMap()
                        .entries
                        .where((e) => !(isEditing && e.key == index)) // ignore current when editing
                        .map((e) => e.value.unitName.toLowerCase().trim())
                        .toSet();

                    if (existingNames.contains(unitName.toLowerCase())) {
                      // Show a blocking dialog in front of the add/edit dialog to inform user
                      await showDialog<void>(
                        context: context,
                        builder: (ctx) {
                          return AlertDialog(
                            title: const Text('Duplicate Unit Name'),
                            content: const Text('An address with this unit name already exists.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('OK'),
                              ),
                            ],
                          );
                        },
                      );
                      return;
                    }

                    // Start saving: show loading indicator on the button
                    isSavingNotifier.value = true;
                    try {
                      print('🏢 Profile Screen: Calling addOrUpdateAddress');
                      print('   isEditing: $isEditing');
                      print('   address.id: ${isEditing ? address.id : "null (new address)"}');
                      print('   addressId to pass: ${isEditing ? address.id : null}');
                      print('   latitude: ${latitudeNotifier.value}');
                      print('   longitude: ${longitudeNotifier.value}');

                      await _profileService.addOrUpdateAddress(
                        companyId: widget.companyId,
                        unitName: unitName,
                        address: addressText,
                        city: city,
                        state: state,
                        pincode: pincodeController.text.trim(),
                        latitude: latitudeNotifier.value,
                        longitude: longitudeNotifier.value,
                        addressId: isEditing ? address.id : null,
                        index: isEditing ? index : null,
                      );

                      await _loadProfile();

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(isEditing ? 'Address updated' : 'Address added'),
                              backgroundColor: Colors.green),
                        );
                        Navigator.of(context).pop();
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e'), backgroundColor: Colors.red),
                        );
                      }
                      isSavingNotifier.value = false;
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).brightness == Brightness.light
                        ? Colors.yellow[600]
                        : Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).brightness == Brightness.light
                        ? Colors.black87
                        : Colors.white,
                  ),
                  child: ValueListenableBuilder<bool>(
                    valueListenable: isSavingNotifier,
                    builder: (context, isSaving, _) {
                      return isSaving
                          ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Theme.of(context).brightness == Brightness.light
                                ? Colors.black87
                                : Colors.white,
                          ),
                        ),
                      )
                          : Text(isEditing ? 'Update' : 'Add');
                    },
                  ),
                ),
              ],
            );
          });
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add address: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // ✅ Dispose controllers after dialog closes and all widget updates complete
      // Use addPostFrameCallback to ensure no widget is still using the controllers
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unitNameController.dispose();
        addressController.dispose();
        cityController.dispose();
        stateController.dispose();
        pincodeController.dispose();
        isSavingNotifier.dispose();
        isLocatingNotifier.dispose();
        isLocationFetchedNotifier.dispose();
        latitudeNotifier.dispose();
        longitudeNotifier.dispose();
      });
    }
  }

  Future<void> _deleteAddress(AddressModel address, int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Address'),
        content: Text('Are you sure you want to delete "${address.unitName}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        print('🗑️ Profile Screen: Deleting address');
        print('   address.id: ${address.id}');
        print('   addressId to pass: ${address.id}');

        await _profileService.deleteAddress(
          companyId: widget.companyId,
          index: index,
          addressId: address.id,
        );

        await _loadProfile();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Address deleted successfully'),
                backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        print('❌ Delete address error: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed to delete address: $e'),
                backgroundColor: Colors.red
            ),
          );
        }
      }
    }
  }

  Future<void> _migrateRegistrationAddress() async {
    if (_company == null) return;

    // Prevent multiple concurrent calls
    if (_isMigratingAddress) {
      return;
    }

    // Check if "Main Office" already exists
    final hasMainOffice = (_company?.addresses ?? [])
        .any((addr) => addr.unitName.toLowerCase() == _mainOfficeUnitName.toLowerCase());

    if (hasMainOffice) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('An address named "Main Office" already exists'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isMigratingAddress = true);

    try {
      // Add the registration address to the addresses list with "Main Office" as unit name
      await _profileService.addOrUpdateAddress(
        companyId: widget.companyId,
        unitName: _mainOfficeUnitName,
        address: _company!.address,
        city: _company!.city,
        state: _company!.state,
        index: null,
      );

      await _loadProfile();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registration address added to your address list'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add address: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() => _isMigratingAddress = false);
    }
  }


  Future<void> _showEditContactDialog() async {
    final nameController =
    TextEditingController(text: _company?.contactPersonName);

    // Strip country code if present in phone number
    String? initialPhone = _company?.phone ?? '';
    if (initialPhone.startsWith('+91')) {
      initialPhone = initialPhone.substring(3);
    } else if (initialPhone.startsWith('91') && initialPhone.length > 10) {
      initialPhone = initialPhone.substring(2);
    }
    // Keep only digits and last 10 digits
    initialPhone = initialPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (initialPhone.length > 10) {
      initialPhone = initialPhone.substring(initialPhone.length - 10);
    }

    final phoneController = TextEditingController(text: initialPhone);
    final emailController = TextEditingController(text: _company?.email);
    String selectedCountryCode = _company?.countryCode ?? '+91';
    String? phoneError;
    String? emailError;

    try {
      await showDialog(
        context: context,
        builder: (_) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('Edit Contact Person Details'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            // ✅ Don't close dialog, just pick contact and populate fields
                            try {
                              final contactData = await _profileService.pickContact();

                              // Populate fields with picked contact data
                              setDialogState(() {
                                nameController.text = contactData.name;
                                phoneController.text = contactData.phone;
                                selectedCountryCode = contactData.countryCode;
                                // Validate phone immediately after populating
                                if (contactData.phone.length < 10) {
                                  phoneError = 'Must be 10 digits';
                                } else if (!_profileService.isValidPhoneNumber(contactData.phone)) {
                                  phoneError = 'Invalid phone';
                                } else {
                                  phoneError = null;
                                }
                              });

                              // Show success feedback
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Contact selected! Review and save.'),
                                  backgroundColor: Colors.green,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            } on ContactPermissionException catch (e) {
                              if (e.isPermanentlyDenied) {
                                _showPermissionDialog();
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(e.message),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                              }
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Failed to pick contact: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.contacts),
                          label: const Text('Pick from Contacts'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.person),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Country Code Dropdown
                      DropdownButtonFormField<String>(
                        value: selectedCountryCode,
                        decoration: const InputDecoration(
                          labelText: 'Country Code',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.flag),
                        ),
                        items: countryCodes.map((country) {
                          return DropdownMenuItem<String>(
                            value: country['code'],
                            child: Text(
                              '${country['code']} ${country['country']}',
                              style: const TextStyle(fontSize: 14),
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedCountryCode = value!;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      // Phone Number Field
                      TextField(
                        controller: phoneController,
                        decoration: InputDecoration(
                          labelText: 'Phone Number',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.phone),
                          helperText: 'Enter 10-digit mobile number',
                          errorText: phoneError,
                          counterText: '',
                        ),
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        style: const TextStyle(fontSize: 16, letterSpacing: 1.2),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (value) {
                          setDialogState(() {
                            if (value.isEmpty) {
                              phoneError = null;
                            } else if (value.length < 10) {
                              phoneError = 'Must be 10 digits';
                            } else if (!_profileService
                                .isValidPhoneNumber(value)) {
                              phoneError = 'Invalid phone';
                            } else {
                              phoneError = null;
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      // Email Field
                      TextField(
                        controller: emailController,
                        decoration: InputDecoration(
                          labelText: 'Email (Optional)',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.email),
                          helperText: 'Enter a valid email address',
                          errorText: emailError,
                        ),
                        keyboardType: TextInputType.emailAddress,
                        onChanged: (value) {
                          setDialogState(() {
                            if (value.isEmpty) {
                              emailError = null;
                            } else if (!_isValidEmail(value)) {
                              emailError = 'Invalid email address';
                            } else {
                              emailError = null;
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: phoneError != null || emailError != null
                        ? null
                        : () async {
                      try {
                        // Show loading dialog
                        if (mounted) {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => const Center(
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }

                        await _profileService.updateContactDetails(
                          companyId: widget.companyId,
                          name: nameController.text.trim(),
                          phone: phoneController.text.trim(),
                          email: emailController.text.trim(),
                          countryCode: selectedCountryCode,
                        );

                        // Reload profile data
                        await _loadProfile();

                        if (mounted) {
                          // Close loading dialog
                          Navigator.of(context).pop();

                          // Show success message
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Contact details updated successfully'),
                                backgroundColor: Colors.green),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          // Close loading dialog if still open
                          Navigator.of(context).pop();

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text('Failed to update: $e'),
                                backgroundColor: Colors.red),
                          );
                        }
                      } finally {
                        if (mounted && Navigator.canPop(context)) {
                          Navigator.of(context).pop(); // Close edit dialog
                        }
                      }
                    },
                    child: const Text('Save'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      // ✅ Dispose controllers after dialog closes and all widget updates complete
      // Use addPostFrameCallback to ensure no widget is still using the controllers
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameController.dispose();
        phoneController.dispose();
        emailController.dispose();
      });
    }
  }


  Future<void> _pickAndUploadLogo() async {
    // Prevent multiple simultaneous uploads
    if (_uploading) return;

    setState(() => _uploading = true);
    try {
      // Step 1: Pick image file
      final file = await _profileService.pickImageFile();
      if (file == null) {
        setState(() => _uploading = false);
        return;
      }

      // Step 2: Get upload URL immediately after image selection
      if (!mounted) {
        setState(() => _uploading = false);
        return;
      }

      String? uploadUrl;
      String? fileUrl;
      String? initialError;

      try {
        print('📤 Getting upload URL for selected image');
        final urlMap = await _profileService.getLogoUploadUrl(
          companyId: widget.companyId,
        );
        uploadUrl = urlMap['upload_url']!;
        fileUrl = urlMap['file_url']!;
        print('✅ Upload URL obtained successfully');
        print('   Upload URL: $uploadUrl');
        print('   File URL: $fileUrl');
      } catch (e) {
        initialError = 'Failed to get upload URL: $e';
        print('❌ Error getting upload URL: $e');
      }

      // Step 3: Show preview dialog with upload/delete options
      if (!mounted) {
        setState(() => _uploading = false);
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) {
          // Mutable state holder
          final uploadState = _UploadState();

          // Initialize with the upload URL obtained earlier
          if (initialError == null && uploadUrl != null && fileUrl != null) {
            uploadState.uploadedFileUrl = null; // Will be set after actual file upload to S3
            uploadState.errorMessage = null;
          } else if (initialError != null) {
            uploadState.errorMessage = initialError;
          }

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('Preview & Upload Logo'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Image Preview
                      Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                            width: 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            file,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(
                                Icons.error_outline,
                                color: Colors.red,
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // File Info
                      Text(
                        'File: ${file.path.split('/').last}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        textAlign: TextAlign.center,
                      ),

                      // File Size
                      Text(
                        'Size: ${(file.lengthSync() / 1024 / 1024).toStringAsFixed(2)} MB',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Initial Error (if API call failed)
                      if (initialError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  initialError,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],


                      // Error Message (from S3 upload)
                      if (uploadState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  uploadState.errorMessage!,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Upload Status section removed - only error messages shown
                    ],
                  ),
                ),
                actions: [
                  // Delete Button (Red) - Only show before S3 upload
                  if (uploadState.uploadedFileUrl == null && initialError == null)
                    TextButton(
                      onPressed: uploadState.isUploading ? null : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                      child: const Text('Delete'),
                    ),

                  // Cancel Button
                  TextButton(
                    onPressed: uploadState.isUploading ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),

                  // Upload Button (if URL is available and not yet uploaded to S3)
                  if (uploadState.uploadedFileUrl == null && initialError == null)
                    ElevatedButton(
                      onPressed: uploadState.isUploading
                          ? null
                          : () async {
                        setDialogState(() => uploadState.isUploading = true);
                        try {
                          print('📤 Step 1: Uploading file to S3');
                          // Upload file to S3 using presigned URL
                          await _profileService.uploadFileToUrl(
                            file: file,
                            uploadUrl: uploadUrl!,
                          );
                          print('✅ Step 1 Complete: File uploaded to S3');

                          print('📤 Step 2: Updating company logo in backend');
                          print('   Using file_url (permanent S3 URL): $fileUrl');
                          // Call update logo API with file_url (permanent S3 URL)
                          await _profileService.updateCompanyLogoApi(
                            companyId: widget.companyId,
                            logoUrl: fileUrl!,  // ✅ Use fileUrl (permanent URL), not uploadUrl
                          );
                          print('✅ Step 2 Complete: Logo updated in backend');

                          setDialogState(() {
                            uploadState.uploadedFileUrl = fileUrl;  // ✅ Use fileUrl
                            uploadState.errorMessage = null;
                          });

                          print('✅ SUCCESS: Logo upload and backend update completed');
                        } catch (e) {
                          setDialogState(() {
                            uploadState.errorMessage = 'Upload failed: $e';
                            uploadState.uploadedFileUrl = null;
                          });
                          print('❌ Upload error: $e');
                        } finally {
                          setDialogState(() => uploadState.isUploading = false);
                        }
                      },
                      child: uploadState.isUploading
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                          : const Text('Upload'),
                    ),

                  // Save Button (if uploaded and backend updated)
                  if (uploadState.uploadedFileUrl != null)
                    ElevatedButton(
                      onPressed: () async {
                        try {
                          print('📤 Refreshing profile with new logo');
                          await _loadProfile();

                          if (!mounted) return;

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Logo updated successfully'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          Navigator.of(context).pop();
                        } catch (e) {
                          print('❌ Error refreshing profile: $e');
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error refreshing: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Done'),
                    ),
                ],
              );
            },
          );
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  /// 🆕 Show dialog to add documents
  Future<void> _showAddDocumentDialog(String storageFolder, String title) async {
    try {
      print('📄 Opening add document dialog for: $title');

      // Map storage folder to document type
      String documentType;
      switch (storageFolder) {
        case 'regCertificate':
          documentType = 'CRC';
          break;
        case 'gst':
          documentType = 'GST';
          break;
        case 'id_proof':
          documentType = 'IDP';
          break;
        case 'companyPhotos':
          documentType = 'CPHOTO';
          break;
        default:
          documentType = storageFolder;
      }

      // Step 1: Pick file
      final file = await _profileService.pickImageFile();
      if (file == null) {
        print('⚠️ No file selected');
        return;
      }

      print('✅ File selected: ${file.path}');

      if (!mounted) return;

      // Step 2: Get upload URL
      String? uploadUrl;
      String? fileUrl;
      String? initialError;

      try {
        print('📤 Getting upload URL for document type: $documentType');
        final urlMap = await _profileService.getLogoUploadUrl(
          companyId: widget.companyId,
        );
        uploadUrl = urlMap['upload_url']!;
        fileUrl = urlMap['file_url']!;
        print('✅ Upload URL obtained successfully');
      } catch (e) {
        initialError = 'Failed to get upload URL: $e';
        print('❌ Error getting upload URL: $e');
      }

      if (!mounted) return;

      // Step 3: Show preview and upload dialog
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) {
          final uploadState = _UploadState();

          if (initialError == null && uploadUrl != null && fileUrl != null) {
            uploadState.uploadedFileUrl = null;
            uploadState.errorMessage = null;
          } else if (initialError != null) {
            uploadState.errorMessage = initialError;
          }

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text('Add $title Document'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // File Preview
                      Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                            width: 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            file,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Icon(
                                Icons.error_outline,
                                color: Colors.red,
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // File Info
                      Text(
                        'File: ${file.path.split('/').last}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        textAlign: TextAlign.center,
                      ),

                      // File Size
                      Text(
                        'Size: ${(file.lengthSync() / 1024 / 1024).toStringAsFixed(2)} MB',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Initial Error
                      if (initialError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  initialError,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Upload Error
                      if (uploadState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  uploadState.errorMessage!,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Success Message
                      if (uploadState.uploadedFileUrl != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.green, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Document added successfully!',
                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
                actions: [
                  // Cancel/Delete Button
                  TextButton(
                    onPressed: uploadState.isUploading ? null : () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: uploadState.uploadedFileUrl != null ? Colors.red : null,
                    ),
                    child: Text(uploadState.uploadedFileUrl != null ? 'Close' : 'Cancel'),
                  ),

                  // Upload Button
                  if (uploadState.uploadedFileUrl == null && initialError == null)
                    ElevatedButton(
                      onPressed: uploadState.isUploading
                          ? null
                          : () async {
                        setDialogState(() => uploadState.isUploading = true);
                        try {
                          print('📤 Step 1: Uploading file to S3');
                          // Upload file to S3 using presigned URL
                          await _profileService.uploadFileToUrl(
                            file: file,
                            uploadUrl: uploadUrl!,
                          );
                          print('✅ Step 1 Complete: File uploaded to S3');

                          print('📤 Step 2: Adding document to company via API');
                          print('   Document Type: $documentType');
                          print('   Document URL: $fileUrl');

                          final response = await CompanyApiService.addDocumentToCompany(
                            documentType: documentType,
                            documentUrl: fileUrl!,
                          );

                          if (!response['success']) {
                            throw Exception('Failed to add document: ${response['error']}');
                          }

                          print('✅ Step 2 Complete: Document added to company');

                          setDialogState(() {
                            uploadState.uploadedFileUrl = fileUrl;
                            uploadState.errorMessage = null;
                          });

                          print('✅ SUCCESS: Document added successfully');

                          // Refresh profile after a short delay
                          await Future.delayed(const Duration(milliseconds: 500));
                          if (mounted) {
                            await _loadProfile();
                          }
                        } catch (e) {
                          print('❌ Upload error: $e');
                          setDialogState(() {
                            uploadState.errorMessage = 'Upload failed: $e';
                            uploadState.uploadedFileUrl = null;
                          });
                        } finally {
                          setDialogState(() => uploadState.isUploading = false);
                        }
                      },
                      child: uploadState.isUploading
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                          : const Text('Upload'),
                    ),

                  // Done Button (after success)
                  if (uploadState.uploadedFileUrl != null)
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      child: const Text('Done'),
                    ),
                ],
              );
            },
          );
        },
      );
    } catch (e) {
      print('❌ Error in _showAddDocumentDialog: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Validate email address format
  bool _isValidEmail(String email) {
    final emailRegex = RegExp(
      '^[a-zA-Z0-9.!#\$%&\'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*\$',
    );
    return emailRegex.hasMatch(email);
  }


  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Contact Permission Required"),
        content: const Text(
          "This app needs access to your contacts to help you select a contact person. "
              "Please enable contact permission in app settings.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings(); // Opens app settings
            },
            child: const Text("Open Settings"),
          ),
        ],
      ),
    );
  }


  /// Show dialog to edit company name and industry
  Future<void> _showEditCompanyDetailsDialog() async {
    bool isSaving = false;

    // Fetch industries when dialog is about to open
    await _loadIndustries();

    // Initialize with current values
    String? dialogSelectedIndustryId = _company?.industryId;
    String? dialogSelectedIndustryName = _company?.industry;

    // Controllers must be created OUTSIDE the builder so they are not
    // recreated on every setDialogState call (which would reset text to old value)
    final nameController = TextEditingController(text: _company?.companyName);
    final gstController = TextEditingController(text: _company?.gst ?? '');

    try {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final theme = Theme.of(context);
              final isDarkMode = theme.brightness == Brightness.dark;



              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Container(
                  padding: const EdgeInsets.only(left: 0, right: 0, bottom: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: theme.colorScheme.outline.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.edit_note,
                          color: theme.colorScheme.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Edit Company Details',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                content: SingleChildScrollView(

                  child: SizedBox(
                    width: 450,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                        // Company Name Field
                        _buildFormFieldLabel(theme, 'Company Name*'),
                        const SizedBox(height: 5),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: theme.colorScheme.primary.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: nameController,
                            decoration: _buildInputDecoration(
                              theme: theme,
                              label: 'Company Name',
                              icon: Icons.domain,
                              hint: 'Enter your company name',
                            ),
                            textCapitalization: TextCapitalization.words,
                            enabled: !isSaving,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Industry Type Dropdown
                        _buildFormFieldLabel(theme, 'Industry Type*'),
                        const SizedBox(height: 10),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: theme.colorScheme.primary.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: theme.colorScheme.outline.withValues(alpha: 0.25),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              color: isDarkMode
                                  ? theme.colorScheme.surface
                                  : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 0),
                              child: Focus(
                                child: DropdownSearch<String>(
                                  popupProps: PopupProps.menu(
                                    showSearchBox: true,
                                    searchFieldProps: TextFieldProps(
                                      decoration: InputDecoration(
                                        hintText: "Search industry...",
                                        prefixIcon: const Icon(Icons.search),
                                        border: const OutlineInputBorder(),
                                      ),
                                    ),
                                    constraints: const BoxConstraints(maxHeight: 320),
                                  ),
                                  items: industries.map((e) => e['name']!).toList(),
                                  dropdownDecoratorProps: DropDownDecoratorProps(
                                    dropdownSearchDecoration: InputDecoration(
                                      hintText: "Select or search industry",
                                      prefixIcon: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        child: Icon(
                                          Icons.category,
                                          color: theme.colorScheme.primary,
                                          size: 20,
                                        ),
                                      ),
                                      border: InputBorder.none,
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 14,
                                      ),
                                      hintStyle: theme.textTheme.bodyLarge?.copyWith(
                                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                      ),
                                    ),
                                  ),
                                  selectedItem: dialogSelectedIndustryName,
                                  onChanged: (value) {
                                    if (value != null) {
                                      final selected = industries.firstWhere((e) => e['name'] == value);
                                      setDialogState(() {
                                        dialogSelectedIndustryId = selected['id'];
                                        dialogSelectedIndustryName = selected['name'];
                                      });
                                    }
                                  },
                                  validator: (value) =>
                                  value == null ? "Please select industry type" : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // GST Number Field
                        _buildFormFieldLabel(theme, 'GST Number (Optional)'),
                        const SizedBox(height: 10),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: theme.colorScheme.primary.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: gstController,
                            decoration: _buildInputDecoration(
                              theme: theme,
                              label: 'GST Number',
                              icon: Icons.receipt,
                              hint: 'e.g., 27AABCU9603R1Z5',
                            ),
                            textCapitalization: TextCapitalization.characters,
                            enabled: !isSaving,
                            maxLength: 15,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z]')),
                              LengthLimitingTextInputFormatter(15),
                            ],
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        // GST Validation Error Message
                        if (gstController.text.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, left: 4),
                            child: Text(
                              _validateGST(gstController.text) ?? 'Valid GST number',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: _validateGST(gstController.text) == null
                                    ? Colors.green
                                    : Colors.red,
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          )

                      ],
                    ),
                  ),
                ),
                actions: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: isSaving ? null : () {
                          Navigator.of(context).pop();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        onPressed: isSaving
                            ? null
                            : () async {
                          final companyName = nameController.text.trim();
                          final gst = gstController.text.trim();

                          if (companyName.isEmpty || dialogSelectedIndustryName == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Please fill all required fields (marked with *)'),
                                backgroundColor: Colors.orange.shade700,
                              ),
                            );
                            return;
                          }

                          // Validate GST if provided
                          if (gst.isNotEmpty) {
                            final gstError = _validateGST(gst);
                            if (gstError != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(gstError),
                                  backgroundColor: Colors.red.shade700,
                                ),
                              );
                              return;
                            }
                          }

                          setDialogState(() => isSaving = true);
                          try {
                            await _profileService.updateCompanyDetails(
                              companyId: widget.companyId,
                              companyName: companyName,
                              industry: dialogSelectedIndustryName!,
                              gst: gst.isNotEmpty ? gst : null,
                              industryId: dialogSelectedIndustryId,
                            );

                            await _loadProfile();

                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('✅ Company details updated successfully'),
                                  backgroundColor: Colors.green.shade700,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                              // Close dialog after successful update
                              Navigator.of(context).pop();
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error: $e'),
                                  backgroundColor: Colors.red.shade700,
                                ),
                              );
                            }
                            setDialogState(() => isSaving = false);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          disabledBackgroundColor: theme.colorScheme.primary.withValues(alpha: 0.5),
                        ),
                        child: isSaving
                            ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              theme.colorScheme.onPrimary,
                            ),
                          ),
                        )
                            : const Text('Save Changes'),
                      ),

                    ],
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      nameController.dispose();
      gstController.dispose();
    }


  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Profile'),
        centerTitle: true,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _company == null
          ? Center(
          child: Text('Company not found',
              style: theme.textTheme.titleLarge))
          : RefreshIndicator(
        onRefresh: _forceRefreshProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(theme),
              const SizedBox(height: 20),
              _buildRegisteredPhoneCard(theme),
              const SizedBox(height: 16),
              _buildContactCard(theme),
              const SizedBox(height: 16),
              _buildAddressCard(theme),
              const SizedBox(height: 16),
              _buildBankCard(theme),
              const SizedBox(height: 16),
              _buildStatsCard(theme),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 4, vertical: 8),
                child: Text(
                  'Documents',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _buildDocumentsCard(),
              const SizedBox(height: 16),
              _buildStatusCard(theme),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final isDarkMode = theme.brightness == Brightness.dark;

    final onColor = isDarkMode ? theme.colorScheme.onSurface : theme.colorScheme.onPrimary;
    final accentColor = isDarkMode ? theme.colorScheme.primary : theme.colorScheme.onPrimary;

    final headerBgStart = isDarkMode
        ? theme.colorScheme.surfaceContainerHighest
        : theme.colorScheme.primary;
    final headerBgEnd = isDarkMode
        ? theme.colorScheme.surface
        : theme.colorScheme.primary.withValues(alpha: 0.85);

    final bool hasGst = _company!.gst?.isNotEmpty ?? false;
    final bool hasIndustry = _company!.industry.isNotEmpty;

    return Material(
      elevation: isDarkMode ? 4 : 10,
      borderRadius: BorderRadius.circular(20),
      shadowColor: theme.colorScheme.primary.withValues(alpha: isDarkMode ? 0.15 : 0.45),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [headerBgStart, headerBgEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: isDarkMode
              ? Border.all(
            color: theme.colorScheme.primary.withValues(alpha: 0.25),
            width: 1,
          )
              : null,
        ),
        child: Column(
          children: [
            // ── Top banner: logo + company name ──────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Logo with edit badge
                  Stack(
                    children: [
                      // Glow ring
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: isDarkMode ? 0.35 : 0.5),
                              blurRadius: 18,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      // Avatar frame
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.85),
                            width: 3,
                          ),
                          color: Colors.white,
                        ),
                        child: ClipOval(
                          child: _company!.logoUrl != null &&
                              _company!.logoUrl!.isNotEmpty
                              ? Image.network(
                            _company!.logoUrl!,
                            fit: BoxFit.cover,
                            width: 96,
                            height: 96,
                            errorBuilder: (_, __, ___) => _buildLogoPlaceholder(theme),
                          )
                              : _buildLogoPlaceholder(theme),
                        ),
                      ),
                      // Upload overlay
                      if (_uploading)
                        Positioned.fill(
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0x99000000),
                            ),
                            child: Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  isDarkMode ? theme.colorScheme.primary : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Camera badge
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _uploading ? null : _pickAndUploadLogo,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDarkMode
                                  ? theme.colorScheme.primary
                                  : Colors.white,
                              border: Border.all(
                                color: isDarkMode
                                    ? theme.colorScheme.surface
                                    : theme.colorScheme.primary.withValues(alpha: 0.3),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 15,
                              color: isDarkMode
                                  ? theme.colorScheme.onPrimary
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  // Company name + verified tag
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _company!.companyName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: onColor,
                            fontSize: 20,
                            letterSpacing: -0.3,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        // Industry pill
                        if (hasIndustry)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(50),
                              border: Border.all(
                                color: accentColor.withValues(alpha: 0.4),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.factory_rounded,
                                  size: 13,
                                  color: accentColor,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _company!.industry,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: accentColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                      letterSpacing: 0.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Text(
                              'Industry not set',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accentColor.withValues(alpha: 0.6),
                                fontStyle: FontStyle.italic,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Divider ───────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Divider(
                height: 1,
                thickness: 1,
                color: accentColor.withValues(alpha: 0.15),
              ),
            ),

            // ── GST Row ───────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  // GST icon container
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: accentColor.withValues(alpha: 0.15),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      size: 20,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GST Number',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: accentColor.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w600,
                            fontSize: 10.5,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasGst ? _company!.gst! : 'Not provided',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: hasGst
                                ? onColor
                                : accentColor.withValues(alpha: 0.5),
                            fontWeight:
                            hasGst ? FontWeight.w700 : FontWeight.w400,
                            fontSize: 14,
                            fontStyle: hasGst
                                ? FontStyle.normal
                                : FontStyle.italic,
                            letterSpacing: hasGst ? 1.2 : 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // GST status chip
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: hasGst
                          ? Colors.green.withValues(alpha: 0.18)
                          : Colors.orange.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                        color: hasGst
                            ? Colors.green.withValues(alpha: 0.5)
                            : Colors.orange.withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          hasGst
                              ? Icons.verified_rounded
                              : Icons.warning_amber_rounded,
                          size: 12,
                          color: hasGst ? Colors.green : Colors.orange,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasGst ? 'Verified' : 'Pending',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: hasGst ? Colors.green : Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Edit Button ───────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                  _company == null ? null : _showEditCompanyDetailsDialog,
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: const Text(
                    'Edit Company Details',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: accentColor.withValues(alpha: 0.18),
                    foregroundColor: accentColor,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: accentColor.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoPlaceholder(ThemeData theme) {
    return Container(
      color: theme.colorScheme.primary.withValues(alpha: 0.08),
      child: Icon(
        Icons.business_rounded,
        size: 46,
        color: theme.colorScheme.primary.withValues(alpha: 0.7),
      ),
    );
  }

  Widget _buildRegisteredPhoneCard(ThemeData theme) {
    final countryCode = _company?.countryCode ?? '+91';
    final registeredPhone = _company?.registeredPhoneNumber ?? '';
    final displayPhone = registeredPhone.isNotEmpty ? '$countryCode $registeredPhone' : 'Not added';
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withAlpha(25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.phone_android,
                color: theme.colorScheme.primary,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Registered Phone Number',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    displayPhone,
                    style: theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactCard(ThemeData theme) {
    final isDarkMode = theme.brightness == Brightness.dark;
    final countryCode = _company?.countryCode ?? '+91';
    final contactPhone = _company?.phone ?? '';
    final contactEmail = _company?.email ?? '';
    final contactPersonName = _company?.contactPersonName ?? '';
    final displayContactPhone = contactPhone.isNotEmpty ? '$countryCode $contactPhone' : 'Not added';

    final isContactComplete = contactPersonName.isNotEmpty &&
        contactPhone.isNotEmpty &&
        contactEmail.isNotEmpty;
    final hasPartialContact = contactPersonName.isNotEmpty ||
        contactPhone.isNotEmpty ||
        contactEmail.isNotEmpty;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: isDarkMode
          ? theme.colorScheme.surfaceContainer
          : theme.colorScheme.surface,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              isDarkMode
                  ? theme.colorScheme.primary.withValues(alpha: 0.05)
                  : theme.colorScheme.primary.withValues(alpha: 0.02),
              isDarkMode
                  ? theme.colorScheme.primary.withValues(alpha: 0.02)
                  : Colors.transparent,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.person_outline,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Contact Person',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            letterSpacing: 0.3,
                          ),
                        ),
                        if (!isContactComplete)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              hasPartialContact ? 'Incomplete' : 'Not added',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: hasPartialContact ? Colors.orange[700] : Colors.grey,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Edit Button
                  Tooltip(
                    message: 'Edit contact details',
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.edit_outlined,
                          color: theme.colorScheme.primary,
                          size: 22,
                        ),
                        iconSize: 24,
                        padding: const EdgeInsets.all(8),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        onPressed: _company == null ? null : _showEditContactDialog,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Contact Details
              _buildContactDetailItem(
                theme: theme,
                icon: Icons.person_pin_outlined,
                label: 'Name',
                value: contactPersonName.isNotEmpty ? contactPersonName : 'Not added',
                isEmpty: contactPersonName.isEmpty,
              ),
              const SizedBox(height: 14),
              _buildContactDetailItem(
                theme: theme,
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: contactPhone.isNotEmpty ? contactPhone : 'Not added',
                isEmpty: contactPhone.isEmpty,
              ),
              const SizedBox(height: 14),
              _buildContactDetailItem(
                theme: theme,
                icon: Icons.email_outlined,
                label: 'Email',
                value: contactEmail.isNotEmpty ? contactEmail : 'Not added',
                isEmpty: contactEmail.isEmpty,
              ),
              // Complete Status Badge at bottom right
              if (isContactComplete) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.bottomRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.green.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: Colors.green,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Complete',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.green,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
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
      ),
    );
  }

  Widget _buildContactDetailItem({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required String value,
    required bool isEmpty,
  }) {
    final isDarkMode = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDarkMode
            ? theme.colorScheme.surfaceContainerLow.withValues(alpha: 0.5)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: isEmpty
            ? Border.all(
          color: Colors.orange.withValues(alpha: 0.2),
          width: 1,
        )
            : null,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isEmpty
                  ? Colors.orange.withValues(alpha: 0.1)
                  : theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isEmpty ? Colors.orange[600] : theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isEmpty
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
                        : theme.colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: isEmpty ? FontWeight.w400 : FontWeight.w500,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactPhoneItem({
    required ThemeData theme,
    required String countryCode,
    required String phoneNumber,
  }) {
    final isDarkMode = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDarkMode
            ? theme.colorScheme.surfaceContainerLow.withValues(alpha: 0.5)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          // Phone icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.phone_outlined,
              size: 20,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          // Label and phone display container
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phone',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                // Phone number display in step 2 format
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.3),
                      width: 1,
                    ),
                    color: theme.colorScheme.surface.withValues(alpha: 0.5),
                  ),
                  child: Row(
                    children: [
                      // Country Code Section
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              countryCode,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.expand_more,
                              size: 16,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                            ),
                          ],
                        ),
                      ),
                      // Divider
                      Container(
                        height: 24,
                        width: 1,
                        color: theme.colorScheme.outline.withValues(alpha: 0.3),
                      ),
                      const SizedBox(width: 10),
                      // Phone Number
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            phoneNumber,
                            style: TextStyle(
                              color: theme.colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressCard(ThemeData theme) {
    final addresses = _company?.addresses ?? [];

    // Check for legacy address from registration
    final hasLegacyAddress = (_company?.address ?? '').isNotEmpty;
    final showLegacyAddress = addresses.isEmpty && hasLegacyAddress;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.location_on_outlined,
                    color: theme.colorScheme.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'Addresses',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (!showLegacyAddress && addresses.isEmpty)
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Not added',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.orange[800],
                        fontSize: 11,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.add_location),
                  tooltip: 'Add address',
                  style: IconButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                  ),
                  onPressed: _company == null ? null : () => _showAddEditAddressDialog(null, -1),
                ),
              ],
            ),
            if (showLegacyAddress) ...[
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.blue.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(12),
                          topRight: Radius.circular(12),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.domain,
                            size: 18,
                            color: Colors.blue[700],
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Main Office',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Registration',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: Colors.blue[800],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Address content
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 16,
                                color: Colors.blue[600],
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'This is your registered address. Add it to your address list for better management.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.blue[800],
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on,
                                size: 16,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _company!.address,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.location_city,
                                size: 14,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${_company!.city}, ${_company!.state}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: _isMigratingAddress
                                ? FilledButton(
                              onPressed: null,
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                backgroundColor: theme.colorScheme.primary,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        theme.colorScheme.onPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Adding Address...',
                                    style: TextStyle(
                                      color: theme.colorScheme.onPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                                : FilledButton.icon(
                              onPressed: () => _migrateRegistrationAddress(),
                              icon: const Icon(Icons.add_location, size: 18),
                              label: const Text('Add to Address List'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                backgroundColor: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (addresses.isEmpty) ...[
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'No addresses added',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 16),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: addresses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final address = addresses[index];
                  return _buildAddressItem(address, index, theme);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAddressItem(AddressModel address, int index, ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.15),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with unit name and actions
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Builder(
                builder: (context) {
                  print('🎨 UI RENDER: Address card - unitName="${address.unitName}", address="${address.address}", city="${address.city}"');
                  return Row(
                    children: [
                      Icon(
                        Icons.business,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          address.unitName.isNotEmpty ? address.unitName : 'Address',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        tooltip: 'Edit',
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(
                          foregroundColor: theme.colorScheme.secondary,
                          backgroundColor: theme.colorScheme.secondary.withValues(alpha: 0.1),
                          padding: const EdgeInsets.all(8),
                        ),
                        onPressed: () => _showAddEditAddressDialog(address, index),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.delete, size: 18),
                        tooltip: 'Delete',
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(
                          foregroundColor: Colors.red,
                          backgroundColor: Colors.red.withValues(alpha: 0.1),
                          padding: const EdgeInsets.all(8),
                        ),
                        onPressed: () => _deleteAddress(address, index),
                      ),
                    ],
                  );
                }
            ),
          ),
          // Address details
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 16,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        address.address,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_city,
                      size: 14,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${address.city}, ${address.state}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankCard(ThemeData theme) {
    final accountHolder = _bankDetails?.accountHolderName ?? 'Not added';
    final accountNumber = _bankDetails?.accountNumber ?? '';
    final bankName = _bankDetails?.bankName ?? 'Not added';
    final ifsc = _bankDetails?.ifscCode ?? 'Not added';

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.account_balance,
                    color: theme.colorScheme.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Bank Details',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                if (_bankDetails == null || _bankDetails!.isEmpty)
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Not added',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.orange[800],
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_bankDetails != null && !_bankDetails!.isEmpty) ...[
              _buildBankInfoRow(
                  Icons.account_circle_outlined, accountHolder, theme),
              const SizedBox(height: 10),
              _buildBankInfoRow(Icons.confirmation_number_outlined,
                  _profileService.maskAccountNumber(accountNumber), theme),
              const SizedBox(height: 10),
              _buildBankInfoRow(Icons.account_balance, bankName, theme),
              const SizedBox(height: 10),
              _buildBankInfoRow(Icons.code, ifsc, theme),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              BankDetailsPage(companyId: widget.companyId)),
                    );
                    if (mounted) {
                      await _loadProfile();
                    }
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Update Bank Details'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ] else ...[
              Text(
                'No bank details added',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              BankDetailsPage(companyId: widget.companyId)),
                    );
                    if (mounted) {
                      await _loadProfile();
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add Bank Details'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildBankInfoRow(IconData icon, String value, ThemeData theme) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: theme.colorScheme.tertiary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: theme.colorScheme.tertiary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 15),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsCard(ThemeData theme) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rating',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                      theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_stats.totalRatings > 0) ...[
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 2,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 5; i++)
                              Icon(
                                i < _stats.averageRating.round()
                                    ? Icons.star
                                    : Icons.star_border,
                                color: Colors.amber,
                                size: 20,
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_stats.averageRating.toStringAsFixed(1)}/5',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '(${_stats.totalRatings} ${_stats.totalRatings == 1 ? 'rating' : 'ratings'})',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                        theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ] else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'No ratings yet',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 50,
              color: theme.colorScheme.outline.withValues(alpha: 0.2),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cancellation Rate',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color:
                      theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _stats.totalJobs == 0
                          ? Colors.grey.withValues(alpha: 0.1)
                          : _stats.cancellationRate < 5
                          ? Colors.green.withValues(alpha: 0.1)
                          : _stats.cancellationRate < 15
                          ? Colors.orange.withValues(alpha: 0.1)
                          : Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _stats.totalJobs > 0
                          ? '${_stats.cancellationRate.toStringAsFixed(1)}%'
                          : 'N/A',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: _stats.totalJobs == 0
                            ? Colors.grey[700]
                            : _stats.cancellationRate < 5
                            ? Colors.green[700]
                            : _stats.cancellationRate < 15
                            ? Colors.orange[700]
                            : Colors.red[700],
                      ),
                    ),
                  ),
                  if (_stats.totalJobs > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      '(${_stats.cancelledJobs}/${_stats.totalJobs} jobs)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                        theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentsCard() {
    final regUrls = _company?.regCertificateUrls ?? [];
    final gstUrls = _company?.gstCertificateUrls ?? [];
    final idUrls = _company?.idProofUrls ?? [];
    final companyPhotoUrls = _company?.companyPhotosUrls ?? [];
    return Column(
      children: [
        _docRow('Registration Certificates', regUrls, 'regCertificate'),
        const SizedBox(height: 8),
        _docRow('GST Certificate', gstUrls, 'gst'),
        const SizedBox(height: 8),
        _docRow('ID Proof (PAN/Aadhaar)', idUrls, 'id_proof'),
        const SizedBox(height: 8),

        // ✅ COMPANY PHOTOS
        _docRow(
          'Company Photos',
          companyPhotoUrls,
          'companyPhotos',
        ),
      ],
    );
  }

  Widget _docRow(String title, List<String> urls, String storageFolder) {
    final theme = Theme.of(context);
    // Get document count from pre-fetched documents
    final documentCount = _documentUrls[storageFolder]?.length ?? 0;
    final hasDocuments = documentCount > 0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color:
                theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.description_outlined,
                color: theme.colorScheme.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (hasDocuments)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '$documentCount file(s) uploaded',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.green[700],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Show View button only when documents are uploaded
            if (hasDocuments) ...[
              OutlinedButton.icon(
                label: const Text('View'),
                onPressed: () =>
                    _fetchAndViewDocuments(storageFolder, title),
                style: OutlinedButton.styleFrom(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
              const SizedBox(width: 8),
            ],
            ElevatedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
              onPressed: () =>
                  _showAddDocumentDialog(storageFolder, title),
              style: ElevatedButton.styleFrom(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(ThemeData theme) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _accountStatus == block_model.AccountStatus.active
                        ? Colors.green.withValues(alpha: 0.1)
                        : _accountStatus == block_model.AccountStatus.blocked
                        ? Colors.red.withValues(alpha: 0.1)
                        : Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _accountStatus == block_model.AccountStatus.active
                        ? Icons.check_circle
                        : _accountStatus == block_model.AccountStatus.blocked
                        ? Icons.block
                        : Icons.warning,
                    color: _accountStatus == block_model.AccountStatus.active
                        ? Colors.green
                        : _accountStatus == block_model.AccountStatus.blocked
                        ? Colors.red
                        : Colors.orange,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Account Status',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _accountStatus.displayName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: _accountStatus == block_model.AccountStatus.active
                              ? Colors.green[700]
                              : _accountStatus == block_model.AccountStatus.blocked
                              ? Colors.red[700]
                              : Colors.orange[700],
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            BlockHistoryPage(companyId: widget.companyId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history, size: 18),
                  label: const Text('Block History'),
                  style: OutlinedButton.styleFrom(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ],
            ),
            if (_accountStatus == block_model.AccountStatus.blocked &&
                _activeBlockRecord != null) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.red.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: Colors.red[700], size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Block Reason',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.red[700],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _activeBlockRecord!.reason.displayName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_activeBlockRecord!.customReason != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _activeBlockRecord!.customReason!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    if (_activeBlockRecord!.description != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _activeBlockRecord!.description!,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.access_time,
                            size: 16,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6)),
                        const SizedBox(width: 4),
                        Text(
                          'Blocked on: ${_profileService.formatDate(_activeBlockRecord!.blockedAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.admin_panel_settings,
                            size: 16,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6)),
                        const SizedBox(width: 4),
                        Text(
                          'Blocked by: ${_activeBlockRecord!.blockedBy}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Helper method to build consistent form field labels
  Widget _buildFormFieldLabel(ThemeData theme, String label) {
    return Text(
      label,
      style: theme.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        fontSize: 14,
        letterSpacing: 0.3,
      ),
    );
  }

  /// Helper method to build consistent input decoration for text fields
  InputDecoration _buildInputDecoration({
    required ThemeData theme,
    required String label,
    required IconData icon,
    required String hint,
  }) {
    return InputDecoration(
      hintText: hint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: theme.colorScheme.primary,
          width: 2,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: Colors.red,
          width: 2,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: Colors.red,
          width: 2,
        ),
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Icon(
          icon,
          color: theme.colorScheme.primary,
        ),
      ),
      filled: true,
      fillColor: theme.brightness == Brightness.dark
          ? theme.colorScheme.surface
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  /// Validate GST number format (must be 15 chars, alphanumeric, specific pattern)
  String? _validateGST(String value) {
    if (value.isEmpty) return null; // Optional field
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
  }
}









