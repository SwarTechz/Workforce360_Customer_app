import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/profile_models.dart';
import '../models/registration_model.dart';
import '../models/company_profile_api_model.dart';
import '../models/block_record_model.dart' as block_model;
import '../repositories/profile_repository.dart';
import '../repositories/block_history_repository.dart';
import './firebase_storage.dart';
import './api_service.dart';

/// Service for profile-related business logic
class ProfileService {
  final ProfileRepository _profileRepository = ProfileRepository();
  final BlockHistoryRepository _blockHistoryRepository =
      BlockHistoryRepository();


  /// Load complete profile data
  Future<ProfileData> loadProfile(String companyId) async {
    try {
      // Load company profile and raw data in parallel
      final results = await Future.wait([
        _profileRepository.getCompanyProfile(companyId),
        _profileRepository.getCompanyRawData(companyId),
      ]);

      final company = results[0] as CompanyRegistration?;
      final rawData = results[1] as Map<String, dynamic>?;

      if (company == null || rawData == null) {
        throw Exception('Company not found');
      }

      // Extract additional data
      final bankDetails = _profileRepository.getBankDetails(rawData);
      final accountStatus = _profileRepository.getAccountStatus(rawData);

      // Load stats and active block record in parallel
      final additionalResults = await Future.wait([
        _profileRepository.getProfileStats(companyId),
        _blockHistoryRepository.getActiveBlockRecord(companyId),
      ]);

      final stats = additionalResults[0] as ProfileStats;
      final activeBlockRecord = additionalResults[1] as block_model.BlockRecord?;

      return ProfileData(
        company: company,
        rawData: rawData,
        bankDetails: bankDetails,
        stats: stats,
        accountStatus: accountStatus,
        activeBlockRecord: activeBlockRecord,
      );
    } catch (e) {
      throw Exception('Failed to load profile: $e');
    }
  }

  /// Load profile directly from API
  /// Single source of truth: GET /api/v1/company/get_company_profile
  /// Returns strongly-typed CompanyProfileApiModel
  Future<CompanyProfileApiModel> loadProfileFromApi({bool forceRefresh = false}) async {
    try {
      print('📋 Loading profile from API...');
      final response = await CompanyApiService.getCompanyProfile();

      if (response['success'] != true) {
        final errorMsg = response['error'] ?? response['message'] ?? 'Unknown error';
        throw Exception('Failed to load profile from API: $errorMsg');
      }

      final rawData = response['data'] as Map<String, dynamic>;
      final profileData = CompanyProfileApiModel.fromApi(rawData);

      print('✅ Profile fetched from API: $profileData');
      return profileData;
    } catch (e) {
      print('❌ loadProfileFromApi() error: $e');
      rethrow;
    }
  }

  // /// Clear cached profile data (call when user updates profile)
  // static void clearProfileCache() {
  //   print('🗑️ Profile cache cleared');
  // }
  //
  // /// Update address
  // Future<void> updateAddress({
  //   required String companyId,
  //   required String address,
  //   required String city,
  //   required String state,
  // }) async {
  //   if (address.isEmpty || city.isEmpty || state.isEmpty) {
  //     throw Exception('All address fields are required');
  //   }
  //
  //   await _profileRepository.updateAddress(
  //     companyId: companyId,
  //     address: address,
  //     city: city,
  //     state: state,
  //   );
  // }

  /// Update contact details
  Future<void> updateContactDetails({
    required String companyId,
    required String name,
    required String phone,
    String? email,
    String countryCode = '+91',
  }) async {
    if (name.isEmpty || phone.isEmpty) {
      throw Exception('Name and phone are required');
    }

    if (!isValidPhoneNumber(phone)) {
      throw Exception('Please enter a valid 10-digit phone number');
    }

    if (email != null && email.isNotEmpty) {
      if (!_isValidEmail(email)) {
        throw Exception('Please enter a valid email address');
      }
    }

    try {
      // Clean the phone number: Extract only digits and keep last 10 digits
      // This handles cases where phone might contain country code or formatting characters
      final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
      final phoneToSend = cleanPhone.length > 10 
          ? cleanPhone.substring(cleanPhone.length - 10) 
          : cleanPhone;

      print('📱 Sending contact update with:');
      print('   Name: $name');
      print('   Country Code: $countryCode');
      print('   Original Phone: $phone');
      print('   Clean Phone: $phoneToSend');
      print('   Email: ${email ?? "Not provided"}');

      // Call API endpoint: /api/v1/company/update_contact_info
      await CompanyApiService.updateContactInfo(
        companyId,
        {
          'contactPersonName': name,
          'contactCountryCode': countryCode,
          'contactPersonPhone': phoneToSend,
          'contactEmail': email ?? '',
        },
      );
      
      print('✅ Contact update completed successfully');
    } catch (e) {
      print('❌ Error in updateContactDetails: $e');
      throw Exception('Failed to update contact details: $e');
    }
  }

  /// Validate email address format
  bool _isValidEmail(String email) {
    final emailRegex = RegExp(
      '^[a-zA-Z0-9.!#\$%&\'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*\$',
    );
    return emailRegex.hasMatch(email);
  }

  /// Update company details (name and industry)
  Future<void> updateCompanyDetails({
    required String companyId,
    required String companyName,
    required String industry,
    String? gst,
    String? industryId,
  }) async {
    if (companyName.isEmpty || industry.isEmpty) {
      throw Exception('Company name and industry are required');
    }

    try {
      await CompanyApiService.updateCompanyDetails(
        companyId: companyId,
        companyName: companyName,
        industry: industry,
        industryId: industryId ?? '',
        gst: gst,
      );
    } catch (e) {
      throw Exception('Failed to update company details: $e');
    }
  }

  /// Get current location and reverse geocode
  Future<AddressData> getCurrentLocation() async {
    // Check if location service is enabled
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Please enable location services');
    }

    // Check location permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission denied');
    }

    // Get current position
    Position currentPosition = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );

    // Reverse geocode to get address
    List<Placemark> placemarks = await placemarkFromCoordinates(
      currentPosition.latitude,
      currentPosition.longitude,
    );

    if (placemarks.isEmpty) {
      throw Exception('Failed to get address from location');
    }

    Placemark p = placemarks[0];

    return AddressData(
      address: "${p.street}, ${p.locality}, ${p.administrativeArea}, ${p.country}",
      city: p.locality ?? '',
      state: p.administrativeArea ?? '',
      pincode: p.postalCode ?? '',
      latitude: currentPosition.latitude,
      longitude: currentPosition.longitude,
    );
  }

  /// Pick and upload logo using the API endpoint
  Future<String> pickAndUploadLogo({
    required String companyId,
    required String userId,
  }) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked == null) {
      throw Exception('No image selected');
    }

    final file = File(picked.path);

    // Upload file to Firebase Storage
    final url = await FirebaseStorageService.uploadFile(
      file: file,
      userId: userId,
      storagePath: 'logos',
    );

    if (url == null) {
      throw Exception('Upload failed');
    }

    // Update logo via API endpoint
    final response = await CompanyApiService.updateCompanyLogo(url);

    if (response['success'] != true) {
      final errorMsg = response['error'] ?? 'Failed to update logo';
      throw Exception(errorMsg);
    }

    return url;
  }

  /// 🆕 Pick image file for logo upload
  Future<File?> pickImageFile() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);

      if (picked == null) {
        return null;
      }

      return File(picked.path);
    } catch (e) {
      print('❌ Error picking image: $e');
      rethrow;
    }
  }

  /// 🆕 Get presigned upload URL for logo from API
  /// Endpoint: PUT /api/v1/company/documents/upload-url
  /// Returns: {upload_url, file_url}
  Future<Map<String, String>> getLogoUploadUrl({
    required String companyId,
  }) async {
    try {
      final response = await CompanyApiService.getLogoUploadUrl();

      if (response['success'] != true) {
        final errorMsg = response['error'] ?? 'Failed to get upload URL';
        throw Exception(errorMsg);
      }

      return {
        'upload_url': response['upload_url'] as String,
        'file_url': response['file_url'] as String,
      };
    } catch (e) {
      print('❌ Error getting upload URL: $e');
      rethrow;
    }
  }

  /// 🆕 Upload file to presigned S3 URL using PUT request
  /// This is the correct way to upload to S3 presigned URLs
  Future<void> uploadFileToUrl({
    required File file,
    required String uploadUrl,
  }) async {
    try {
      print('📤 Uploading file to S3');
      print('   Upload URL: $uploadUrl');
      print('   File size: ${file.lengthSync()} bytes');

      // Read file as bytes
      final fileBytes = await file.readAsBytes();

      // Use PUT request (not MultipartRequest) for S3 presigned URLs
      final response = await http.put(
        Uri.parse(uploadUrl),
        headers: {
          'Content-Type': 'image/jpeg',
        },
        body: fileBytes,
      ).timeout(
        const Duration(seconds: 60),
        onTimeout: () => throw Exception('S3 upload timeout'),
      );

      print('   Response status: ${response.statusCode}');

      if (response.statusCode != 200 && response.statusCode != 204) {
        print('❌ S3 upload failed with status ${response.statusCode}');
        print('   Response: ${response.body}');
        throw Exception('Failed to upload file to S3: ${response.statusCode}');
      }

      print('✅ File uploaded to S3 successfully');
    } catch (e) {
      print('❌ Error uploading file: $e');
      rethrow;
    }
  }

  /// 🆕 Update company logo via API
  /// Endpoint: POST /api/v1/company/update_company_logo
  Future<void> updateCompanyLogoApi({
    required String companyId,
    required String logoUrl,
  }) async {
    try {
      final response = await CompanyApiService.updateCompanyLogoWithUrl(
        companyId: companyId,
        logoUrl: logoUrl,
      );

      if (response['success'] != true) {
        final errorMsg = response['error'] ?? 'Failed to update logo';
        throw Exception(errorMsg);
      }

      print('✅ Logo update API call succeeded');
    } catch (e) {
      print('❌ Error updating logo: $e');
      rethrow;
    }
  }

  /// 🔄 Refresh company name and status from API
  /// Call this after updating profile/logo to get fresh data
  /// Fetches latest from: GET /api/v1/company/get_company_name_and_status
  Future<Map<String, dynamic>?> refreshCompanyNameAndStatus() async {
    try {
      print('🔄 Refreshing company name and status...');

      // Fetch fresh data
      final response = await CompanyApiService.getCompanyNameAndStatus();

      if (response['success'] == true) {
        final data = response['data'] as Map<String, dynamic>?;
        if (data != null) {
          print('✅ Company data refreshed successfully');
          print('   Company: ${data['companyName']}');
          print('   Status: ${data['status']}');
          return data;
        }
      } else {
        print('⚠️ Failed to refresh company data: ${response['error']}');
      }

      return null;
    } catch (e) {
      print('❌ Error refreshing company data: $e');
      return null;
    }
  }

  // /// 📌 Convenience method to invalidate cache and refresh after profile updates
  // /// Usage: After updating logo, name, or other company details
  // static Future<void> invalidateCacheAndRefresh({
  //   bool logoUpdated = false,
  //   bool nameUpdated = false,
  //   bool addressUpdated = false,
  // }) async {
  //   try {
  //     // Clear all caches
  //     clearProfileCache();
  //
  //     print('🗑️ All caches cleared');
  //
  //     // 🔄 Fetch fresh data from API (WAIT for response)
  //     final response = await CompanyApiService.getCompanyNameAndStatus();
  //
  //     if (response['success'] == true) {
  //       print('✅ Company data refreshed from API');
  //     } else {
  //       print('⚠️ API refresh failed: ${response['error']}');
  //     }
  //   } catch (e) {
  //     print('❌ Cache refresh error: $e');
  //   }
  // }

  /// Pick and upload document
  Future<String> pickAndUploadDocument({
    required String companyId,
    required String userId,
    required String storageFolder,
    required String firestoreField,
  }) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked == null) {
      throw Exception('No image selected');
    }

    final file = File(picked.path);

    final url = await FirebaseStorageService.uploadFile(
      file: file,
      userId: userId,
      storagePath: storageFolder,
    );

    if (url == null) {
      throw Exception('Upload failed');
    }

    await _profileRepository.addDocumentUrl(
      companyId: companyId,
      field: firestoreField,
      url: url,
    );

    return url;
  }

  /// Pick contact from device contacts
  Future<ContactData> pickContact() async {
    // Check current permission status
    PermissionStatus status = await Permission.contacts.status;

    // If permanently denied, throw exception to prompt user
    if (status.isPermanentlyDenied) {
      throw ContactPermissionException(
        'Contact permission is permanently denied. Please enable in settings.',
        isPermanentlyDenied: true,
      );
    }

    // Request permission
    if (status.isDenied) {
      status = await Permission.contacts.request();
    }

    // If still denied, throw exception
    if (status.isDenied || status.isPermanentlyDenied) {
      throw ContactPermissionException(
        'Contact permission denied. Please enable in settings.',
        isPermanentlyDenied: status.isPermanentlyDenied,
      );
    }

    // Permission granted, proceed with contact picker
    final Contact? contact = await FlutterContacts.openExternalPick();

    if (contact == null) {
      throw Exception('No contact selected');
    }

    final fullContact = await FlutterContacts.getContact(contact.id);

    if (fullContact == null) {
      throw Exception('Failed to get contact details');
    }

    // Extract contact details
    String contactName = fullContact.displayName;
    String contactPhone = '';
    String countryCode = '+91'; // Default to India

    if (fullContact.phones.isNotEmpty) {
      final rawPhone = fullContact.phones.first.number;
      print('📞 Raw phone from contact: $rawPhone');

      // Step 1: Remove all formatting characters (spaces, dashes, parentheses, dots)
      String cleanPhone = rawPhone.replaceAll(RegExp(r'[\s\-().]'), '');
      print('🧹 After removing formatting: $cleanPhone');

      // Step 2: Extract digits only for easier processing
      String digitsOnly = cleanPhone.replaceAll(RegExp(r'[^0-9]'), '');

      // Step 3: Detect and extract country code
      if (cleanPhone.startsWith('+')) {
        // Has + prefix, try to extract country code
        if (cleanPhone.startsWith('+91')) {
          countryCode = '+91';
          // Remove +91 prefix from digits
          if (digitsOnly.startsWith('91')) {
            digitsOnly = digitsOnly.substring(2);
          }
        } else if (cleanPhone.startsWith('+1')) {
          countryCode = '+1';
          if (digitsOnly.startsWith('1')) {
            digitsOnly = digitsOnly.substring(1);
          }
        } else {
          // Try to extract any country code (1-4 digits after +)
          final codeMatch = RegExp(r'^\+(\d{1,4})').firstMatch(cleanPhone);
          if (codeMatch != null) {
            final code = codeMatch.group(1)!;
            countryCode = '+$code';
            // Remove the country code from digitsOnly if it starts with it
            if (digitsOnly.startsWith(code)) {
              digitsOnly = digitsOnly.substring(code.length);
            }
          }
        }
      } else if (digitsOnly.startsWith('91') && digitsOnly.length > 10) {
        // Handle case like 91xxxxxxxxxx (Indian numbers without +)
        countryCode = '+91';
        digitsOnly = digitsOnly.substring(2);
      } else if (digitsOnly.startsWith('0') && digitsOnly.length == 11) {
        // Handle case like 09876543210 (Indian numbers with leading 0)
        digitsOnly = digitsOnly.substring(1);
      }

      // Step 4: Keep only last 10 digits (for Indian format)
      if (digitsOnly.length > 10) {
        contactPhone = digitsOnly.substring(digitsOnly.length - 10);
      } else {
        contactPhone = digitsOnly;
      }

      print('🔢 Digits after country code removal: $digitsOnly');
      print('📱 Final extracted phone: $contactPhone');
      print('🌍 Country code: $countryCode');
    }

    // Validate
    if (contactName.isEmpty || contactPhone.isEmpty) {
      throw Exception('Contact must have a name and phone number');
    }

    // Check if we have at least 10 digits after extraction
    if (contactPhone.length < 10) {
      print('❌ Phone too short: "$contactPhone" (${contactPhone.length} digits)');
      throw Exception(
          'Contact phone number is too short (${contactPhone.length} digits). Please select a contact with a valid 10-digit number.');
    }

    if (!isValidPhoneNumber(contactPhone)) {
      print('❌ Phone validation failed: "$contactPhone"');
      throw Exception(
          'Contact has invalid phone number. Please select a contact with a valid 10-digit number starting with 6-9.');
    }

    print('✅ Contact extracted successfully: $contactName - $countryCode $contactPhone');

    return ContactData(
      name: contactName,
      phone: contactPhone,
      countryCode: countryCode,
    );
  }

  /// Validate phone number (10 digits, Indian format)
  bool isValidPhoneNumber(String phone) {
    // Remove all non-digit characters
    final digitsOnly = phone.replaceAll(RegExp(r'[^0-9]'), '');

    print('🔍 Validating phone: "$phone" -> digits: "$digitsOnly" (${digitsOnly.length} digits)');

    // Check if it's exactly 10 digits
    if (digitsOnly.length != 10) {
      print('❌ Validation failed: Not 10 digits');
      return false;
    }

    // Check if it starts with a valid digit (6-9 for Indian mobile numbers)
    final firstDigit = int.tryParse(digitsOnly[0]);
    if (firstDigit == null || firstDigit < 6) {
      print('❌ Validation failed: First digit "$firstDigit" is not 6-9');
      return false;
    }

    print('✅ Validation passed');
    return true;
  }

  /// Mask account number for display
  String maskAccountNumber(String acc) {
    if (acc.isEmpty) return 'Not added';
    final cleaned = acc.toString();
    if (cleaned.length <= 4) return cleaned;
    final visible = cleaned.substring(cleaned.length - 4);
    return '*' * (cleaned.length - 4) + visible;
  }

  /// Get Firestore field name for storage folder
  String getFirestoreFieldForFolder(String folder) {
    switch (folder) {
      case 'regCertificate':
      case 'regCertificateUrls':
      case 'reg_certificate': // Legacy support
        return 'regCertificateUrls';
      case 'gst':
      case 'gstCertificate':
      case 'gstCertificateUrls':
        return 'gstCertificateUrls';
      case 'id_proof':
      case 'idProof':
      case 'idProofUrls':
      default:
        return 'idProofUrls';
    }
  }

  /// Format date for display
  String formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today at ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday at ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  /// Add or update address in addresses list
  /// Supports both add (new address) and update (existing address with id)
  /// API-first approach: Firestore sync is optional and non-blocking
  Future<void> addOrUpdateAddress({
    required String companyId,
    required String unitName,
    required String address,
    required String city,
    required String state,
    String pincode = '',
    double? latitude,
    double? longitude,
    String? addressId,
    int? index,
  }) async {
    print('🏢 addOrUpdateAddress called with:');
    print('   companyId: $companyId');
    print('   addressId: $addressId');
    print('   unitName: $unitName');
    print('   latitude: $latitude');
    print('   longitude: $longitude');
    print('   index: $index');

    if (unitName.isEmpty || address.isEmpty || city.isEmpty || state.isEmpty) {
      throw Exception('All address fields are required');
    }

    // Primary operation: API call
    if (addressId != null && addressId.isNotEmpty) {
      print('🔄 Updating address via API (addressId: $addressId)');
      final apiResponse = await CompanyApiService.updateCompanyAddress(
        addressId: addressId,
        address: address,
        unitName: unitName,
        city: city,
        state: state,
        pincode: pincode,
        latitude: latitude,
        longitude: longitude,
      );

      if (apiResponse['success'] != true) {
        throw Exception('API Error: ${apiResponse['error'] ?? apiResponse['message'] ?? 'Unknown error'}');
      }
      print('✅ Address updated via API');
    } else {
      print('➕ Creating new address via API');
      final apiResponse = await CompanyApiService.createCompanyAddress(
        address: address,
        unitName: unitName,
        city: city,
        state: state,
        pincode: pincode,
        latitude: latitude,
        longitude: longitude,
      );

      if (apiResponse['success'] != true) {
        throw Exception('API Error: ${apiResponse['error'] ?? apiResponse['message'] ?? 'Unknown error'}');
      }
      print('✅ Address created via API');
    }

    // Optional: Sync to Firestore (legacy support, non-blocking)
    // If this fails, we don't propagate the error since API succeeded
    try {
      final addressData = {
        'unitName': unitName,
        'address': address,
        'city': city,
        'state': state,
        'pincode': pincode,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      };

      await _profileRepository.addOrUpdateAddress(
        companyId: companyId,
        addressData: addressData,
        index: index,
      );
      print('✅ Address synced to Firestore (legacy support)');
    } catch (e) {
      print('⚠️ Firestore sync failed (non-critical): $e');
      print('   API operation was successful, continuing...');
    }
  }

  /// Delete address from addresses list
  /// API-first approach: Uses API as primary operation, Firestore sync is optional
  Future<void> deleteAddress({
    required String companyId,
    required int index,
    String? addressId,
  }) async {
    print('🗑️ deleteAddress called with:');
    print('   companyId: $companyId');
    print('   index: $index');
    print('   addressId: $addressId');

    // Primary operation: Delete via API
    if (addressId != null && addressId.isNotEmpty) {
      print('🔄 Deleting address via API (addressId: $addressId)');
      final apiResponse = await CompanyApiService.deleteCompanyAddress(
        addressId: addressId,
      );

      if (apiResponse['success'] != true) {
        throw Exception('API Error: ${apiResponse['error'] ?? apiResponse['message'] ?? 'Unknown error'}');
      }
      print('✅ Address deleted via API');

      // Optional: Sync to Firestore (legacy support, non-blocking)
      // If this fails, we don't propagate the error since API succeeded
      try {
        await _profileRepository.deleteAddress(
          companyId: companyId,
          index: index,
        );
        print('✅ Address deleted from Firestore (legacy support)');
      } catch (e) {
        print('⚠️ Firestore deletion failed (non-critical): $e');
        print('   API deletion was successful, continuing...');
      }
    } else {
      // No addressId - legacy Firestore-only path
      print('⚠️ No addressId provided, using Firestore-only deletion (legacy)');
      try {
        await _profileRepository.deleteAddress(
          companyId: companyId,
          index: index,
        );
        print('✅ Address deleted from Firestore');
      } catch (e) {
        print('❌ Firestore deletion failed: $e');
        throw Exception('Failed to delete address: $e');
      }
    }
  }

  /// Backfill registered phone number for existing registrations
  /// This fills null registeredPhoneNumber with the phone field value
  Future<void> backfillRegisteredPhoneNumber(String companyId) async {
    try {
      final company = await _profileRepository.getCompanyProfile(companyId);

      // If registeredPhoneNumber is null and phone exists, set registeredPhoneNumber to phone
      if (company != null &&
          (company.registeredPhoneNumber == null || company.registeredPhoneNumber!.isEmpty) &&
          company.phone.isNotEmpty) {
        await _profileRepository.updateRegisteredPhoneNumber(
          companyId: companyId,
          registeredPhoneNumber: company.phone,
        );
      }
    } catch (e) {
      throw Exception('Failed to backfill registered phone number: $e');
    }
  }
}

/// Data class for complete profile information
class ProfileData {
  final CompanyRegistration company;
  final Map<String, dynamic> rawData;
  final BankDetails? bankDetails;
  final ProfileStats stats;
  final block_model.AccountStatus accountStatus;
  final block_model.BlockRecord? activeBlockRecord;

  ProfileData({
    required this.company,
    required this.rawData,
    required this.bankDetails,
    required this.stats,
    required this.accountStatus,
    required this.activeBlockRecord,
  });
}

/// Data class for address information
class AddressData {
  final String address;
  final String city;
  final String state;
  final String pincode;
  final double? latitude;
  final double? longitude;

  AddressData({
    required this.address,
    required this.city,
    required this.state,
    this.pincode = '',
    this.latitude,
    this.longitude,
  });
}

/// Data class for contact information
class ContactData {
  final String name;
  final String phone;
  final String countryCode;

  ContactData({
    required this.name,
    required this.phone,
    required this.countryCode,
  });
}

/// Custom exception for contact permission issues
class ContactPermissionException implements Exception {
  final String message;
  final bool isPermanentlyDenied;

  ContactPermissionException(
    this.message, {
    this.isPermanentlyDenied = false,
  });

  @override
  String toString() => message;
}

