import 'address_model.dart';
import 'profile_models.dart';

/// ✅ API → Model mapper for get_company_profile endpoint
/// Strongly typed, backend-aligned, safe from API changes
class CompanyProfileApiModel {
  final String id;
  final String firebaseUid;
  final String companyName;
  final String industryId;
  final String industryName;
  final String? gstNumber;
  final String? authPhone;
  final String contactPersonName;
  final String contactPhone;
  final String contactCountryCode; // Country code for contact phone
  final String contactEmail;
  final String? logoUrl;
  final String status; // e.g., ACTIVE, BLOCKED, PENDING
  final bool isVerified;
  final bool isActive;
  final String? profileImage;
  final List<AddressModel> addresses;
  final List<DocumentInfo> documents;
  final List<BankDetails> bankDetails;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  CompanyProfileApiModel({
    required this.id,
    required this.firebaseUid,
    required this.companyName,
    required this.industryId,
    required this.industryName,
    this.gstNumber,
    this.authPhone,
    required this.contactPersonName,
    required this.contactPhone,
    required this.contactCountryCode,
    required this.contactEmail,
    this.logoUrl,
    required this.status,
    required this.isVerified,
    required this.isActive,
    this.profileImage,
    required this.addresses,
    required this.documents,
    required this.bankDetails,
    this.createdAt,
    this.updatedAt,
  });

  /// Factory constructor to safely parse API JSON response
  factory CompanyProfileApiModel.fromApi(Map<String, dynamic> json) {
    return CompanyProfileApiModel(
      id: json['id'] as String? ?? '',
      firebaseUid: json['firebase_uid'] as String? ?? json['firebaseUid'] as String? ?? '',
      companyName: json['company_name'] as String? ?? json['companyName'] as String? ?? '',
      industryId: json['industry_id'] as String? ?? json['industryId'] as String? ?? '',
      industryName: json['industry_name'] as String? ?? json['industryName'] as String? ?? '',
      gstNumber: json['gst_number'] as String? ?? json['gstNumber'] as String?,
      authPhone: json['auth_phone'] as String? ?? json['authPhone'] as String?,
      contactPersonName: json['contact_person_name'] as String? ?? json['contactPersonName'] as String? ?? '',
      contactPhone: json['contact_phone'] as String? ?? json['contactPhone'] as String? ?? '',
      contactCountryCode: json['contact_country_code'] as String? ?? json['contactCountryCode'] as String? ?? '+91',
      contactEmail: json['contact_email'] as String? ?? json['contactEmail'] as String? ?? '',
      logoUrl: json['logo_url'] as String? ?? json['logoUrl'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      isVerified: json['is_verified'] as bool? ?? json['isVerified'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? json['isActive'] as bool? ?? true,
      profileImage: json['profile_image'] as String? ?? json['profileImage'] as String?,
      addresses: _parseAddresses(json['addresses']),
      documents: _parseDocuments(json['documents']),
      bankDetails: _parseBankDetails(json['bank_details'] ?? json['bankDetails']),
      createdAt: _parseDateTime(json['created_at'] ?? json['createdAt']),
      updatedAt: _parseDateTime(json['updated_at'] ?? json['updatedAt']),
    );
  }

  /// Parse addresses array from API response
  static List<AddressModel> _parseAddresses(dynamic addressesJson) {
    print('🚀 _parseAddresses() called with: ${addressesJson.runtimeType}');

    if (addressesJson == null) {
      print('⚠️ No addresses in API response');
      return [];
    }
    if (addressesJson is! List) {
      print('⚠️ Addresses is not a list: ${addressesJson.runtimeType}');
      return [];
    }

    print('📍 DEBUG: Found ${addressesJson.length} addresses in API response');

    final result = addressesJson
        .map((addr) {
          try {
            if (addr is Map<String, dynamic>) {
              // Log raw JSON keys to debug missing unitName
              print('🔍 DEBUG: Raw address data keys: ${addr.keys.toList()}');
              print('🔍 DEBUG: Full raw address JSON: $addr');

              final parsed = AddressModel.fromMap(addr);
              print('✅ Parsed address: unitName="${parsed.unitName}", address="${parsed.address}", city="${parsed.city}"');

              if (parsed.unitName.isEmpty) {
                print('⚠️ WARNING: unitName is empty after parsing!');
              }

              return parsed;
            }
          } catch (e) {
            print('⚠️ Failed to parse address: $e');
          }
          return null;
        })
        .whereType<AddressModel>()
        .toList();

    print('📊 Total addresses parsed: ${result.length}');
    for (int i = 0; i < result.length; i++) {
      print('   [$i] Final parsed: unitName="${result[i].unitName}"');
    }
    return result;
  }

  /// Parse documents array from API response
  static List<DocumentInfo> _parseDocuments(dynamic docsJson) {
    if (docsJson == null) return [];
    if (docsJson is! List) return [];

    return docsJson
        .map((doc) {
          try {
            if (doc is Map<String, dynamic>) {
              return DocumentInfo.fromMap(doc);
            }
          } catch (e) {
            print('⚠️ Failed to parse document: $e');
          }
          return null;
        })
        .whereType<DocumentInfo>()
        .toList();
  }

  /// Parse bank details array from API response
  static List<BankDetails> _parseBankDetails(dynamic bankJson) {
    print('🏦 _parseBankDetails() called with: ${bankJson.runtimeType}');

    if (bankJson == null) {
      print('⚠️ No bank_details in API response');
      return [];
    }
    if (bankJson is! List) {
      print('⚠️ bank_details is not a list: ${bankJson.runtimeType}');
      return [];
    }

    print('🏦 DEBUG: Found ${bankJson.length} bank details in API response');

    final result = bankJson
        .map((bank) {
          try {
            if (bank is Map<String, dynamic>) {
              print('🔍 DEBUG: Raw bank data keys: ${bank.keys.toList()}');
              print('🔍 DEBUG: Full raw bank JSON: $bank');

              // Convert snake_case API fields to camelCase for BankDetails model
              final bankDetails = BankDetails(
                accountHolderName: bank['account_holder_name'] as String? ?? '',
                accountNumber: bank['account_number'] as String? ?? '',
                bankName: bank['bank_name'] as String? ?? '',
                ifscCode: bank['ifsc_code'] as String? ?? '',
              );

              print('✅ Parsed bank details: ${bankDetails.bankName} - ${bankDetails.accountHolderName}');
              return bankDetails;
            }
          } catch (e) {
            print('⚠️ Failed to parse bank details: $e');
          }
          return null;
        })
        .whereType<BankDetails>()
        .toList();

    print('📊 Total bank details parsed: ${result.length}');
    return result;
  }

  /// Helper to parse ISO 8601 datetime strings
  static DateTime? _parseDateTime(dynamic dateValue) {
    if (dateValue == null) return null;
    if (dateValue is DateTime) return dateValue;
    if (dateValue is String) {
      try {
        return DateTime.parse(dateValue);
      } catch (e) {
        print('⚠️ Failed to parse datetime: $dateValue');
        return null;
      }
    }
    return null;
  }

  /// Get logo URL with fallback
  String? getLogoUrl() {
    if (logoUrl != null && logoUrl!.isNotEmpty) {
      return logoUrl;
    }
    return profileImage;
  }

  /// Get primary address (usually "Main Office")
  AddressModel? getPrimaryAddress() {
    print('🎯 getPrimaryAddress() called with ${addresses.length} addresses');
    if (addresses.isEmpty) {
      print('⚠️ No addresses available');
      return null;
    }
    try {
      final primary = addresses.firstWhere(
        (addr) => addr.unitName.toLowerCase().contains('main'),
        orElse: () => addresses.first,
      );
      print('✅ getPrimaryAddress() returning: unitName="${primary.unitName}"');
      return primary;
    } catch (e) {
      final result = addresses.isNotEmpty ? addresses.first : null;
      if (result != null) {
        print('✅ getPrimaryAddress() returning (catch): unitName="${result.unitName}"');
      }
      return result;
    }
  }

  /// Get documents grouped by type for easy access
  /// Returns: {'gst': ['url1', 'url2'], 'regCertificate': ['url3'], ...}
  Map<String, List<String>> getDocumentsByType() {
    final grouped = <String, List<String>>{};

    for (final doc in documents) {
      final type = doc.documentType;
      final url = doc.documentUrl;

      if (url.isNotEmpty) {
        grouped.putIfAbsent(type, () => []).add(url);
      }
    }

    return grouped;
  }

  /// Get primary bank details (first entry if available)
  BankDetails? getPrimaryBankDetails() {
    print('🏦 getPrimaryBankDetails() called with ${bankDetails.length} bank details');
    if (bankDetails.isEmpty) {
      print('⚠️ No bank details available');
      return null;
    }
    final primary = bankDetails.first;
    print('✅ getPrimaryBankDetails() returning: ${primary.bankName} - ${primary.accountHolderName}');
    return primary;
  }

  /// Check if company is in a valid state for business
  bool get isBusinessActive => isActive && status == 'ACTIVE';

  /// Convert to CompanyRegistration for backward compatibility with existing code
  /// ✅ Use this if you need to maintain both API and Firestore models
  Map<String, dynamic> toCompanyRegistrationMap() {
    return {
      'companyId': id,
      'companyName': companyName,
      'industryId': industryId,
      'industry': industryName,
      'gst': gstNumber ?? '',
      'contactPersonName': contactPersonName,
      'contactPhone': contactPhone,
      'countryCode': contactCountryCode,
      'email': contactEmail,
      'phone': contactPhone,
      'logoUrl': logoUrl,
      'addresses': addresses.map((a) => a.toMap()).toList(),
    };
  }

  @override
  String toString() {
    return 'CompanyProfileApiModel(id: $id, companyName: $companyName, industryName: $industryName, status: $status, verified: $isVerified)';
  }
}

/// Document information from API
class DocumentInfo {
  final String documentType; // 'gst', 'regCertificate', 'id_proof', etc.
  final String documentUrl;

  DocumentInfo({
    required this.documentType,
    required this.documentUrl,
  });

  factory DocumentInfo.fromMap(Map<String, dynamic> map) {
    return DocumentInfo(
      documentType: map['document_type'] as String? ?? map['documentType'] as String? ?? '',
      documentUrl: map['document_url'] as String? ?? map['documentUrl'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'documentType': documentType,
      'documentUrl': documentUrl,
    };
  }
}
