import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class CompanyApiService {
  static const String _baseUrl =
      'https://work-force-360.vercel.app/api/v1/company';

  /// 🔐 Get Firebase ID Token
  static Future<String> _getToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception("User not logged in");
    final token = await user.getIdToken(true);
    if (token == null) throw Exception("Failed to get ID token");

    // Print token to console for debugging
    print('🔐 Firebase ID Token: $token');
    print('📧 User Email: ${user.email}');
    print('🆔 User UID: ${user.uid}');

    return token;
  }

  /// headers
  static Map<String, String> _headers(String token) =>
      {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  /// 🔐 Check and handle authentication errors
  static void _checkAuthError(int statusCode) {
    if (statusCode == 401) {
      print('⚠️ Authentication failed (401 Unauthorized)');
      print('   Token may have expired or user session is invalid');
      throw Exception("Authentication failed. Please login again.");
    }
  }

  /// Check if user is registered (has a company) - for home screen navigation
  static Future<Map<String, dynamic>> checkUserRegistration() async {
    try {
      print('🔍 Checking if user is registered (has company)...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print('📡 Calling API: $_baseUrl/company_exists');

      final res = await http.get(
        Uri.parse('$_baseUrl/company_exists'),
        headers: {
          'Content-Type': 'application/json',
          'accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        // Parse the API response structure
        if (data is Map<String, dynamic> && data['success'] == true) {
          final responseData = data['data'] as Map<String, dynamic>;
          final exists = responseData['exists'] == true;
          final companyId = responseData['id']?.toString();
          final companyName = responseData['company_name']?.toString();
          final status = responseData['status']?.toString();

          print('   User registered: $exists');
          if (exists && companyId != null) {
            print('   Company ID: $companyId');
            print('   Company name: $companyName');
            print('   Status: $status');
          }

          return {
            'isRegistered': exists,
            'companyId': companyId,
            'companyName': companyName,
            'status': status,
            'success': true,
            'message': data['message'],
          };
        } else {
          return {
            'isRegistered': false,
            'success': false,
            'error': 'Invalid API response format',
          };
        }
      } else if (res.statusCode == 404) {
        // User not registered - this is expected for new users
        print('   User not registered (404) - needs to complete registration');
        return {
          'isRegistered': false,
          'success': true,
          'message': 'User not registered',
        };
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ checkUserRegistration() error: $e');

      return {
        'isRegistered': false,
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Check company exists
  static Future<Map<String, dynamic>> companyExists(String companyName) async {
    try {
      print('🔍 Checking if company "$companyName" exists...');

      // company_exists is a GET API that requires Bearer token
      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print('📡 Calling API: $_baseUrl/company_exists?companyName=$companyName');

      final res = await http.get(
        Uri.parse('$_baseUrl/company_exists?companyName=$companyName'),
        headers: {
          'Content-Type': 'application/json',
          'accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        // Handle the correct API response structure
        bool exists = false;
        String? companyId;

        if (data is Map<String, dynamic>) {
          // Parse the actual API response structure
          if (data['success'] == true &&
              data['data'] is Map<String, dynamic>) {
            final responseData = data['data'] as Map<String, dynamic>;
            exists = responseData['exists'] == true;
            companyId = responseData['id']?.toString();

            print('   Company exists: $exists');
            if (companyId != null) {
              print('   Company ID: $companyId');
              print('   Company name: ${responseData['company_name']}');
              print('   Status: ${responseData['status']}');
            }
          }
        }

        return {
          'exists': exists,
          'companyId': companyId,
          'success': true,
          'apiResponse': data, // Include full API response for debugging
        };
      } else if (res.statusCode == 404) {
        // Company not found - this is expected and not an error
        print('   Company not found (404) - available for registration');
        return {
          'exists': false,
          'companyId': null,
          'success': true,
        };
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ companyExists() error: $e');

      // Return error result instead of throwing
      return {
        'exists': false,
        'companyId': null,
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Get industry types (returns List<Map<String, String>> with id and name)
  static Future<List<Map<String, String>>> getIndustryTypeList() async {
    final res = await http.get(
      Uri.parse(
          'https://work-force-360.vercel.app/api/v1/industry_skill/industry_types'),
    );
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final industries = data['data'] as List;
      return industries.map((e) =>
      {
        'id': e['id'].toString(),
        'name': e['name'].toString(),
      }).toList();
    } else {
      throw Exception(res.body);
    }
  }

  /// Create company profile (Step 1) - No authentication required
  static Future<String> createCompanyProfile(Map<String, dynamic> body) async {
    final token = await _getToken();
    final res = await http.post(
      Uri.parse('$_baseUrl/create_company_profile'),
      headers: {
        'Content-Type': 'application/json',
        'accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = jsonDecode(res.body);
      // API returns id nested under 'data' object
      final companyId = data['data']['id'] ?? data['companyId'];
      if (companyId != null && companyId
          .toString()
          .isNotEmpty) {
        return companyId.toString();
      } else {
        throw Exception('API did not return companyId: \n${res.body}');
      }
    } else {
      throw Exception(res.body);
    }
  }

  ///  Update contact info (Step 2) - PATCH method
  static Future<void> updateContactInfo(String companyId,
      Map<String, dynamic> body) async {
    final token = await _getToken();

    // Include companyId in the request body
    body['companyId'] = companyId;

    print('📤 API Call: PATCH /update_contact_info');
    print('   Endpoint: $_baseUrl/update_contact_info');
    print('   Request Body: ${jsonEncode(body)}');

    final res = await http.patch(
      Uri.parse('$_baseUrl/update_contact_info'),
      headers: _headers(token),
      body: jsonEncode(body),
    );

    print('📨 Response Status: ${res.statusCode}');
    print('📨 Response Body: ${res.body}');

    if (res.statusCode != 200 && res.statusCode != 201) {
      try {
        final errorData = jsonDecode(res.body) as Map<String, dynamic>;
        final errorMsg = errorData['error'] ?? errorData['message'] ?? res.body;
        print('❌ API Error: $errorMsg');
        throw Exception('Update contact failed: $errorMsg');
      } catch (e) {
        if (e is Exception) rethrow;
        print('❌ API Error: ${res.body}');
        throw Exception('Update contact failed: ${res.body}');
      }
    }

    print('✅ Contact update API call succeeded');
  }

  /// Update company details (company name and industry type)
  static Future<void> updateCompanyDetails({
    required String companyId,
    required String companyName,
    required String industry,
    required String? industryId,
    String? gst,
  }) async {
    try {
      final token = await _getToken();

      final body = {
        'companyName': companyName,
        'industryName': industry,
        'industryId': industryId,
        if (gst != null) 'gstNo': gst,
      };

      print('📤 Updating company details for: $companyId');
      print('   Company Name: $companyName');
      print('   Industry: $industry');
      print('   Industry ID: $industryId');
      if (gst != null) print('   GST Number: $gst');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_company_profile_details'),
        headers: _headers(token),
        body: jsonEncode(body),
      );

      print('   Response status: ${res.statusCode}');

      if (res.statusCode != 200 && res.statusCode != 201) {
        throw Exception('Failed to update company details: ${res.body}');
      }

      print('✅ Company details updated successfully');
    } catch (e) {
      print('❌ updateCompanyDetails() error: $e');
      rethrow;
    }
  }

  ///  Get presigned S3 upload URL from backend API
  static Future<Map<String, dynamic>> getUploadUrl({
    required String fileType,
  }) async {
    try {
      final token = await _getToken();
      print('📤 Getting upload URL for file type: $fileType');

      final res = await http.put(
        Uri.parse('$_baseUrl/documents/upload-url'),
        headers: _headers(token),
        body: jsonEncode({
          'file_type': fileType,
        }),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body);
        return {
          'success': true,
          'upload_url': jsonResponse['data']['upload_url'],
          'file_url': jsonResponse['data']['file_url'],
          'message': jsonResponse['message'] ??
              'Upload URL generated successfully',
        };
      } else {
        return {
          'success': false,
          'error': 'Failed to get upload URL: ${res.statusCode}',
        };
      }
    } catch (e) {
      print('❌ getUploadUrl() error: $e');
      return {
        'success': false,
        'error': 'Error getting upload URL: $e',
      };
    }
  }

  /// 🆕 Get presigned upload URL via company/documents/upload-url endpoint
  /// Endpoint: PUT /api/v1/company/documents/upload-url
  static Future<Map<String, dynamic>> getCompanyDocumentUploadUrl({
    required String documentType,
    required String fileType,
  }) async {
    try {
      final token = await _getToken();
      print('📤 Getting upload URL for document type: $documentType');
      print('   Endpoint: PUT $_baseUrl/documents/upload-url');
      print('   Request body: ${jsonEncode({'file_type': fileType})}');

      final res = await http.put(
        Uri.parse('$_baseUrl/documents/upload-url'),
        headers: _headers(token),
        body: jsonEncode({
          'file_type': fileType,
        }),
      );

      print('\n🔽 FULL API RESPONSE:');
      print('   Status Code: ${res.statusCode}');
      print('   Status Message: ${res.reasonPhrase}');
      print('   Headers: ${res.headers}');
      print('   Body: ${res.body}');
      print('🔼 END RESPONSE\n');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;
        final data = jsonResponse['data'];

        // Handle both camelCase and snake_case formats
        final uploadUrl = data?['upload_url'] ?? data?['uploadUrl'] ?? '';
        final fileUrl = data?['file_url'] ?? data?['fileUrl'] ?? '';
        final documentId = data?['document_id'] ?? data?['documentId'] ?? '';

        print('✅ Upload URL retrieved successfully');
        print('   Success: ${jsonResponse['success']}');
        print('   Message: ${jsonResponse['message']}');
        print('   Upload URL: $uploadUrl');
        print('   File URL: $fileUrl');
        print('   Document ID: $documentId');

        return {
          'success': true,
          'uploadUrl': uploadUrl,
          'upload_url': uploadUrl,
          'fileUrl': fileUrl,
          'file_url': fileUrl,
          'documentId': documentId,
          'document_id': documentId,
          'message': jsonResponse['message'] ??
              'Upload URL generated successfully',
        };
      } else {
        print('❌ API Error Response:');
        print('   Status: ${res.statusCode}');
        print('   Body: ${res.body}');
        return {
          'success': false,
          'error': 'Failed to get upload URL: ${res.statusCode}',
          'message': res.body,
        };
      }
    } catch (e) {
      print('❌ getCompanyDocumentUploadUrl() error: $e');
      print('   Stack trace: $e');
      return {
        'success': false,
        'error': 'Error getting upload URL: $e',
      };
    }
  }

  /// 🔟 Complete document upload process
  static Future<Map<String, dynamic>> uploadDocument({
    required File file,
    required String documentType,
  }) async {
    try {
      final fileName = file.path
          .split('/')
          .last;
      final extension = fileName
          .split('.')
          .last
          .toLowerCase(); // ✅ Get file extension
      final contentType = _getContentType(fileName);

      // Step 1: Get presigned URL
      print('📁 Starting upload for: $fileName (type: $documentType)');
      final urlResponse = await getUploadUrl(
        fileType: extension, // ✅ CORRECT - Pass extension (pdf, jpg, png) not documentType
      );

      if (!urlResponse['success']) {
        return {
          'success': false,
          'error': urlResponse['error'],
        };
      }

      // Step 2: Upload file to S3
      final fileBytes = await file.readAsBytes();
      final uploadSuccess = await uploadFileToS3(
        presignedUrl: urlResponse['upload_url'],
        fileBytes: fileBytes,
        contentType: contentType,
      );

      if (!uploadSuccess) {
        return {
          'success': false,
          'error': 'Failed to upload file to S3',
        };
      }

      print('✅ Document uploaded successfully: ${urlResponse['file_url']}');
      return {
        'success': true,
        'file_url': urlResponse['file_url'],
        'message': 'Document uploaded successfully',
      };
    } catch (e) {
      print('❌ uploadDocument() error: $e');
      return {
        'success': false,
        'error': 'Error uploading document: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> updateDocuments({
    required String companyId,
    String? logoUrl, // ✅ FIX 3: Now nullable
    required List<Map<String, String>> documents,
  }) async {
    try {
      final token = await _getToken();

      // ✅ FIX 4: Client-side validation before API call
      if (documents.any((d) {
        final url = d['documentUrl'] ?? '';
        return url.isEmpty || url
            .trim()
            .isEmpty;
      })) {
        throw Exception("One or more documents have empty URL");
      }

      // Build request body, only include logoUrl if present and non-empty
      final body = <String, dynamic>{
        "companyId": companyId,
        // ✅ FIX 3: Only include logoUrl if non-null and non-empty
        if (logoUrl != null && logoUrl.isNotEmpty && logoUrl
            .trim()
            .isNotEmpty)
          "logoUrl": logoUrl,
        "documents": documents,
      };

      // ✅ FIX 5: Debug print FINAL payload (crucial)
      print('📤 FINAL REQUEST BODY');
      print(jsonEncode(body));

      print('📄 Submitting document info to API');
      print('   HTTP Method: PATCH');
      print('   Endpoint: $_baseUrl/update_document_info');
      print('   Full URL: $_baseUrl/update_document_info');
      print('   Company ID: $companyId');
      print('   Logo URL: ${logoUrl?.isEmpty ?? true
          ? "(not provided)"
          : logoUrl}');
      print('   Documents count: ${documents.length}');
      print('   Document types: ${documents.map((d) => d['documentType']).join(
          ", ")}');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_document_info'),
        headers: _headers(token),
        body: jsonEncode(body),
      );

      print('✅ API Response Status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        return {
          'status_code': jsonResponse['status_code'] ?? res.statusCode,
          'success': jsonResponse['success'] ?? true,
          'message': jsonResponse['message'] ??
              'Documents updated successfully',
          'data': jsonResponse['data'] ?? {},
          'timestamp': jsonResponse['timestamp'] ??
              DateTime.now().toIso8601String(),
        };
      } else {
        final errorBody = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {
          'status_code': errorBody?['status_code'] ?? res.statusCode,
          'success': false,
          'error': 'Failed to update documents: ${res.statusCode}',
          'message': errorBody?['message'] ?? res.body,
          'statusCode': res.statusCode,
        };
      }
    } catch (e) {
      print('❌ updateDocuments() error: $e');
      return {
        'success': false,
        'error': 'Error updating documents: $e',
        'message': e.toString(),
      };
    }
  }

  /// Helper to format documents for API
  /// ✅ Filters out empty URLs - never sends "" or null
  static List<Map<String, String>> _formatDocumentsForApi(
      Map<String, List<String>> documentMap,) {
    final formatted = <Map<String, String>>[];

    documentMap.forEach((docType, urls) {
      for (var url in urls) {
        // ✅ FIX 1: Only add if URL is non-empty
        if (url
            .trim()
            .isNotEmpty) {
          formatted.add({
            'documentType': docType,
            'documentUrl': url,
          });
        } else {
          print('⚠️ Skipping empty URL for document type: $docType');
        }
      }
    });

    return formatted;
  }

  /// Submit documents (Step 3)
  static Future<Map<String, dynamic>> submitDocuments({
    required String companyId,
    String? logoUrl, // ✅ Now nullable
    required Map<String, List<String>> documents,
  }) async {
    try {
      print('📤 Preparing document submission');
      print('   Company ID: $companyId');
      print(
          '   Logo: ${logoUrl?.isEmpty ?? true ? "(not provided)" : logoUrl}');
      print('   Document types: ${documents.keys.join(", ")}');

      final formattedDocs = _formatDocumentsForApi(documents);

      print('   Formatted documents: ${formattedDocs.length} items');

      return await updateDocuments(
        companyId: companyId,
        logoUrl: logoUrl, // ✅ Pass nullable logoUrl
        documents: formattedDocs,
      );
    } catch (e) {
      print('❌ submitDocuments() error: $e');
      return {
        'success': false,
        'error': 'Error submitting documents: $e',
      };
    }
  }

  /// 🆕 Get presigned upload URL for logo
  /// Endpoint: PUT /api/v1/company/documents/upload-url
  static Future<Map<String, dynamic>> getLogoUploadUrl() async {
    try {
      final token = await _getToken();

      print('📤 Getting logo upload URL');
      print('   Endpoint: /company/documents/upload-url');
      print('   Request body: {"file_type": "jpg"}');

      final res = await http.put(
        Uri.parse('$_baseUrl/documents/upload-url'),
        headers: _headers(token),
        body: jsonEncode({
          'file_type': 'jpg',
        }),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Logo upload URL retrieved successfully');
        return {
          'success': true,
          'upload_url': jsonResponse['data']?['upload_url'] ??
              jsonResponse['uploadUrl'] ?? jsonResponse['upload_url'] ?? '',
          'file_url': jsonResponse['data']?['file_url'] ??
              jsonResponse['fileUrl'] ?? jsonResponse['file_url'] ?? '',
          'message': jsonResponse['message'] ??
              'Upload URL generated successfully',
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        return {
          'success': false,
          'error': 'Failed to get upload URL: ${res.statusCode}',
          'message': res.body,
        };
      }
    } catch (e) {
      print('❌ getLogoUploadUrl() error: $e');
      return {
        'success': false,
        'error': 'Error getting upload URL: $e',
      };
    }
  }

  /// 🆕 Update company logo with URL
  /// Endpoint: PATCH /api/v1/company/update_company_logo
  static Future<Map<String, dynamic>> updateCompanyLogoWithUrl({
    required String companyId,
    required String logoUrl,
  }) async {
    try {
      final token = await _getToken();

      print('📤 Updating company logo');
      print('   Endpoint: PATCH /update_company_logo');
      print('   Logo URL: $logoUrl');
      print('   Request body: {"logo_url": "$logoUrl"}');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_company_logo'),
        headers: _headers(token),
        body: jsonEncode({
          'logo_url': logoUrl,
        }),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Company logo updated successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ?? 'Logo updated successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        return {
          'success': false,
          'error': 'Failed to update logo: ${res.statusCode}',
          'message': res.body,
        };
      }
    } catch (e) {
      print('❌ updateCompanyLogoWithUrl() error: $e');
      return {
        'success': false,
        'error': 'Error updating logo: $e',
      };
    }
  }


  /// Upload file to S3 using presigned URL
  static Future<bool> uploadFileToS3({
    required String presignedUrl,
    required List<int> fileBytes,
    required String contentType,
  }) async {
    try {
      print('📤 Uploading file to S3');
      print('   Content-Type: $contentType');
      print('   File size: ${fileBytes.length} bytes');

      final response = await http.put(
        Uri.parse(presignedUrl),
        headers: {
          'Content-Type': contentType,
        },
        body: fileBytes,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw Exception('S3 upload timeout'),
      );

      print('   Upload response status: ${response.statusCode}');

      if (response.statusCode != 200) {
        print('   ❌ S3 error response:');
        print('   Headers: ${response.headers}');
        print('   Body: ${response.body.isNotEmpty
            ? response.body
            : '(empty body)'}');
      }

      return response.statusCode == 200;
    } catch (e) {
      print('❌ uploadFileToS3() error: $e');
      return false;
    }
  }


  /// Upload multiple documents in parallel
  /// 🚫 No silent failures - throws exception if ANY upload fails
  static Future<Map<String, dynamic>> uploadMultipleDocuments({
    required Map<String, List<File>> documents,
  }) async {
    try {
      final uploadTasks = <Future<Map<String, dynamic>>>[];
      final documentMap = <String, List<String>>{};

      // Create upload tasks for all files
      documents.forEach((docType, files) {
        for (var file in files) {
          uploadTasks.add(
            uploadDocument(
              file: file,
              documentType: docType,
            ).then((result) {
              if (!documentMap.containsKey(docType)) {
                documentMap[docType] = [];
              }
              if (result['success']) {
                documentMap[docType]!.add(result['file_url']);
              }
              return result;
            }),
          );
        }
      });

      // Wait for all uploads
      final results = await Future.wait(uploadTasks);

      // Check if all uploads were successful
      final failedUploads = results.where((r) => r['success'] != true).toList();

      if (failedUploads.isNotEmpty) {
        final failedCount = failedUploads.length;
        final failureDetails = failedUploads
            .map((r) => r['error'] ?? 'Unknown error')
            .join('; ');
        print('❌ $failedCount document(s) failed to upload: $failureDetails');
        throw Exception(
            'Upload failed for $failedCount document(s): $failureDetails');
      }

      print('✅ All documents uploaded successfully');
      return {
        'success': true,
        'documents': documentMap,
        'message': 'All documents uploaded successfully',
      };
    } catch (e) {
      print('❌ uploadMultipleDocuments() error: $e');
      rethrow; // ✅ Re-throw to prevent silent failures
    }
  }

  /// Get content type based on file extension
  static String _getContentType(String fileName) {
    final extension = fileName
        .toLowerCase()
        .split('.')
        .last;

    switch (extension) {
      case 'pdf':
        return 'application/pdf';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  /// 🆕 Public method to get content type based on file extension
  static String getContentTypeDynamic(String fileName) {
    return _getContentType(fileName);
  }

  /// 📋 Get company profile information for profile page
  static Future<Map<String, dynamic>> getCompanyProfile() async {
    try {
      print('📋 Fetching company profile...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print('📡 Calling API: $_baseUrl/get_company_profile');

      final res = await http.get(
        Uri.parse('$_baseUrl/get_company_profile'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as Map<String, dynamic>;

          print('✅ Company profile fetched successfully');
          print('   Company: ${data['company_name']}');
          print('   Industry: ${data['industry_name']}');
          print('   Status: ${data['status']}');
          print('   Verified: ${data['is_verified']}');

          // Log addresses with unit_name and ID
          final addresses = data['addresses'] as List?;
          if (addresses != null && addresses.isNotEmpty) {
            print('   📍 Addresses (${addresses.length}):');
            for (int i = 0; i < addresses.length; i++) {
              final addr = addresses[i] as Map<String, dynamic>;
              print('      [$i] Keys: ${addr.keys.toList()}');
              print(
                  '      [$i] ID: "${addr['id']}", unit_name: "${addr['unit_name']}", address: "${addr['address']}", city: "${addr['city']}"');
              print('      [$i] Full data: $addr');
            }
          }

          return {
            'success': true,
            'message': jsonResponse['message'],
            'data': {
              'id': data['id'],
              'firebaseUid': data['firebase_uid'],
              'companyName': data['company_name'],
              'industryId': data['industry_id'],
              'industryName': data['industry_name'],
              'gstNumber': data['gst_number'],
              'authPhone': data['auth_phone'],
              'contactPersonName': data['contact_person_name'],
              'contactPhone': data['contact_phone'],
              'contactEmail': data['contact_email'],
              'logoUrl': data['logo_url'],
              'status': data['status'],
              'isVerified': data['is_verified'],
              'isActive': data['is_active'],
              'profileImage': data['profile_image'],
              'addresses': data['addresses'] ?? [],
              'bankDetails': data['bank_details'] ?? [],
              'documents': data['documents'] ?? [],
              'createdAt': data['created_at'],
              'updatedAt': data['updated_at'],
            },
            'timestamp': jsonResponse['timestamp'],
          };
        } else {
          return {
            'success': false,
            'error': 'Invalid API response format',
          };
        }
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ getCompanyProfile() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 📸 Update company logo
  static Future<Map<String, dynamic>> updateCompanyLogo(String logoUrl) async {
    try {
      final token = await _getToken();

      print('📤 Updating company logo');
      print('   Logo URL: $logoUrl');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_company_logo'),
        headers: _headers(token),
        body: jsonEncode({
          'logo_url': logoUrl,
        }),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Company logo updated successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ?? 'Logo updated successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        return {
          'success': false,
          'error': 'Failed to update logo: ${res.statusCode}',
          'message': res.body,
        };
      }
    } catch (e) {
      print('❌ updateCompanyLogo() error: $e');
      return {
        'success': false,
        'error': 'Error updating logo: $e',
      };
    }
  }

  /// 🆕 Create a new company address
  /// Endpoint: POST /api/v1/company/add_new_company_address
  static Future<Map<String, dynamic>> createCompanyAddress({
    required String address,
    required String unitName,
    required String city,
    required String state,
    required String pincode,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final token = await _getToken();

      print('📍 Creating new company address');
      print('   Endpoint: POST /add_new_company_address');
      print('   Unit Name: $unitName');
      print('   Address: $address');
      print('   City: $city');
      print('   State: $state');
      print('   Pincode: $pincode');
      print('   Latitude: $latitude');
      print('   Longitude: $longitude');

      final requestBody = {
        'address': address,
        'unitName': unitName,
        'city': city,
        'state': state,
        'pincode': pincode,
        if (latitude != null) 'latitude': latitude.toString(),
        if (longitude != null) 'longitude': longitude.toString(),
      };
      print('   Request body: $requestBody');

      final res = await http.post(
        Uri.parse('$_baseUrl/add_new_company_address'),
        headers: _headers(token),
        body: jsonEncode(requestBody),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Company address created successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ?? 'Address created successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        return {
          'success': false,
          'error': 'Failed to create address: ${res.statusCode}',
          'message': res.body,
        };
      }
    } catch (e) {
      print('❌ createCompanyAddress() error: $e');
      return {
        'success': false,
        'error': 'Error creating address: $e',
      };
    }
  }

  /// 🆕 Update company address
  /// Endpoint: PATCH /api/v1/company/update_company_address/{address_id}
  static Future<Map<String, dynamic>> updateCompanyAddress({
    required String addressId,
    required String address,
    required String unitName,
    required String city,
    required String state,
    required String pincode,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final token = await _getToken();

      print('📍 Updating company address');
      print('   Endpoint: PATCH /update_company_address/$addressId');
      print('   Address ID: $addressId');
      print('   Unit Name: $unitName');
      print('   Address: $address');
      print('   City: $city');
      print('   State: $state');
      print('   Pincode: $pincode');
      print('   Latitude: $latitude');
      print('   Longitude: $longitude');

      final requestBody = {
        'address': address,
        'unitName': unitName,
        'city': city,
        'state': state,
        'pincode': pincode,
        if (latitude != null) 'latitude': latitude.toString(),
        if (longitude != null) 'longitude': longitude.toString(),
      };
      print('   Request body: $requestBody');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_company_address/$addressId'),
        headers: _headers(token),
        body: jsonEncode(requestBody),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Company address updated successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ?? 'Address updated successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        return {
          'success': false,
          'error': 'Failed to update address: ${res.statusCode}',
          'message': res.body,
        };
      }
    } catch (e) {
      print('❌ updateCompanyAddress() error: $e');
      return {
        'success': false,
        'error': 'Error updating address: $e',
      };
    }
  }

  /// 🗑️ Delete company address
  /// Endpoint: DELETE /api/v1/company/delete_company_address/{address_id}
  static Future<Map<String, dynamic>> deleteCompanyAddress({
    required String addressId,
  }) async {
    try {
      final token = await _getToken();

      print('🗑️ Deleting company address');
      print('   Endpoint: DELETE /delete_company_address/$addressId');
      print('   Address ID: $addressId');

      final res = await http.delete(
        Uri.parse('$_baseUrl/delete_company_address/$addressId'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 204) {
        final jsonResponse = res.body.isNotEmpty
            ? jsonDecode(res.body) as Map<String, dynamic>
            : <String, dynamic>{};

        print('✅ Company address deleted successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ?? 'Address deleted successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        final errorBody = res.body.isNotEmpty ? jsonDecode(res.body) : null;
        return {
          'success': false,
          'error': 'Failed to delete address: ${res.statusCode}',
          'message': errorBody?['message'] ?? res.body,
        };
      }
    } catch (e) {
      print('❌ deleteCompanyAddress() error: $e');
      return {
        'success': false,
        'error': 'Error deleting address: $e',
      };
    }
  }

  /// 🏦 Create company bank details
  /// Endpoint: POST /api/v1/company/create_company_bank_details
  static Future<Map<String, dynamic>> createCompanyBankDetails({
    required String bankName,
    required String accountHolderName,
    required String accountNumber,
    required String ifscCode,
    String? upiId,
  }) async {
    try {
      final token = await _getToken();

      print('🏦 Creating company bank details');
      print('   Endpoint: POST /create_company_bank_details');
      print('   Bank Name: $bankName');
      print('   Account Holder: $accountHolderName');
      print('   Account Number: $accountNumber');
      print('   IFSC Code: $ifscCode');
      print('   UPI ID: ${upiId ?? "(empty)"}');

      final requestBody = {
        'bankName': bankName,
        'accountHolderName': accountHolderName,
        'accountNumber': accountNumber,
        'ifscCode': ifscCode,
        'upiId': upiId ?? '',
      };
      print('   Request body: $requestBody');

      final res = await http.post(
        Uri.parse('$_baseUrl/create_company_bank_details'),
        headers: _headers(token),
        body: jsonEncode(requestBody),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Company bank details created successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ??
              'Bank details created successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        final errorBody = jsonDecode(res.body);
        return {
          'success': false,
          'error': 'Failed to create bank details: ${res.statusCode}',
          'message': errorBody['message'] ?? res.body,
        };
      }
    } catch (e) {
      print('❌ createCompanyBankDetails() error: $e');
      return {
        'success': false,
        'error': 'Error creating bank details: $e',
      };
    }
  }

  /// 🏦 Update company bank details (PATCH)
  static Future<Map<String, dynamic>> updateCompanyBankDetails({
    required String bankName,
    required String accountHolderName,
    required String accountNumber,
    required String ifscCode,
    String? upiId,
  }) async {
    try {
      final token = await _getToken();

      print('🏦 Updating company bank details');
      print('   Endpoint: PATCH /update_company_bank_details');
      print('   Bank Name: $bankName');
      print('   Account Holder: $accountHolderName');
      print('   Account Number: $accountNumber');
      print('   IFSC Code: $ifscCode');
      print('   UPI ID: ${upiId ?? "(empty)"}');

      final requestBody = {
        'bankName': bankName,
        'accountHolderName': accountHolderName,
        'accountNumber': accountNumber,
        'ifscCode': ifscCode,
        'upiId': upiId ?? '',
      };
      print('   Request body: $requestBody');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_company_bank_details'),
        headers: _headers(token),
        body: jsonEncode(requestBody),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        print('✅ Company bank details updated successfully');
        return {
          'success': true,
          'message': jsonResponse['message'] ??
              'Bank details updated successfully',
          'data': jsonResponse['data'] ?? {},
        };
      } else {
        print('❌ API returned status ${res.statusCode}');
        final errorBody = jsonDecode(res.body);
        return {
          'success': false,
          'error': 'Failed to update bank details: ${res.statusCode}',
          'message': errorBody['message'] ?? res.body,
        };
      }
    } catch (e) {
      print('❌ updateCompanyBankDetails() error: $e');
      return {
        'success': false,
        'error': 'Error updating bank details: $e',
      };
    }
  }

  /// 📄 Get company document by type
  /// Document types: 'CRC' (Company Registration), 'GST' (GST Certificate), 'IDP' (ID Proof)
  static Future<Map<String, dynamic>> getCompanyDocument(
      String documentType) async {
    try {
      print('📄 Fetching company document: $documentType');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print('📡 Calling API: $_baseUrl/get_company_documents/$documentType');

      final res = await http.get(
        Uri.parse('$_baseUrl/get_company_documents/$documentType'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        // Parse response
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          // Extract documents array from data.documents
          final data = jsonResponse['data'];
          final documents = data != null ? data['documents'] : null;

          print('✅ Documents fetched successfully');
          print('   Document type: $documentType');
          print('   Documents data: $documents');

          if (documents != null && documents is List) {
            print('   Count: ${documents.length}');

            return {
              'success': true,
              'data': documents,
              'message': jsonResponse['message'] ??
                  'Documents fetched successfully',
            };
          } else {
            return {
              'success': true,
              'data': [],
              'message': 'No documents found',
            };
          }
        } else {
          return {
            'success': false,
            'error': jsonResponse['message'] ?? 'Failed to fetch documents',
          };
        }
      } else if (res.statusCode == 404) {
        // Document not found - this is expected if document hasn't been uploaded yet
        print('ℹ️ Document not found (404) - not uploaded yet');
        return {
          'success': true,
          'data': [],
          'message': 'Document not found',
        };
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ getCompanyDocument() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 📄 Get all company documents
  /// Fetches registration certificate, GST certificate, and ID proof
  static Future<Map<String, dynamic>> getAllCompanyDocuments() async {
    try {
      print('📄 Fetching all company documents...');

      final results = await Future.wait([
        getCompanyDocument('registration_certificate'),
        getCompanyDocument('gst_certificate'),
        getCompanyDocument('id_proof'),
      ]);

      return {
        'success': true,
        'data': {
          'registration_certificate': results[0]['data'],
          'gst_certificate': results[1]['data'],
          'id_proof': results[2]['data'],
        },
      };
    } catch (e) {
      print('❌ getAllCompanyDocuments() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 🆕 Update company document
  /// Endpoint: PATCH /api/v1/company/update_company_document/{document_id}
  /// Document types: 'CRC', 'GST', 'IDP', 'CPHOTO', 'LOGO'
  static Future<Map<String, dynamic>> updateCompanyDocument({
    required String documentId,
    required String documentType,
    required String documentUrl,
  }) async {
    try {
      final token = await _getToken();
      print('📝 Updating company document');
      print('   Document ID: $documentId');
      print('   Document Type: $documentType');
      print('   Document URL: $documentUrl');
      print('   Endpoint: PATCH $_baseUrl/update_company_document/$documentId');

      final res = await http.patch(
        Uri.parse('$_baseUrl/update_company_document/$documentId'),
        headers: _headers(token),
        body: jsonEncode({
          'documentType': documentType,
          'documentUrl': documentUrl,
        }),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          print('✅ Document updated successfully');
          print('   Message: ${jsonResponse['message']}');

          return {
            'success': true,
            'message': jsonResponse['message'] ??
                'Document updated successfully',
            'data': jsonResponse['data'],
          };
        } else {
          return {
            'success': false,
            'error': jsonResponse['message'] ?? 'Failed to update document',
          };
        }
      } else if (res.statusCode == 404) {
        print('❌ Document not found (404)');
        return {
          'success': false,
          'error': 'Document not found',
        };
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ updateCompanyDocument() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 🆕 Update company photo using update_company_document endpoint
  /// Endpoint: PATCH /api/v1/company/update_company_document/{document_id}
  /// Used to upload or update company photos (CPHOTO) with existing document ID
  /// 
  /// @param documentId - The ID of the company photo document to update
  /// @param photoUrl - The URL of the photo (from cloud storage)
  /// @return Response with success status and document details
  static Future<Map<String, dynamic>> updateCompanyPhoto({
    required String documentId,
    required String photoUrl,
  }) async {
    return updateCompanyDocument(
      documentId: documentId,
      documentType: 'CPHOTO',
      documentUrl: photoUrl,
    );
  }

  /// 🆕 Add company photo and get document ID
  /// Endpoint: POST /api/v1/company/add_documents_against_company_id_and_type
  /// Used to add new company photos (CPHOTO) and get back the document ID
  /// This is useful when you want to upload a new photo and then update it later
  /// 
  /// @param photoUrl - The URL of the photo (from cloud storage)
  /// @return Response with success status, document ID, and message
  static Future<Map<String, dynamic>> addCompanyPhoto({
    required String photoUrl,
  }) async {
    return addDocumentToCompany(
      documentType: 'CPHOTO',
      documentUrl: photoUrl,
    );
  }

  /// 🆕 Batch upload company photos using update endpoint
  /// Uploads multiple company photos and returns the result
  /// 
  /// @param photoUrls - List of photo URLs to upload
  /// @return Response with success status and message
  static Future<Map<String, dynamic>> uploadCompanyPhotos({
    required List<String> photoUrls,
  }) async {
    try {
      if (photoUrls.isEmpty) {
        return {
          'success': false,
          'error': 'No photos provided',
        };
      }

      print('📸 Uploading ${photoUrls.length} company photos');
      
      final List<Map<String, dynamic>> successfulUploads = [];
      final List<String> failedUrls = [];

      for (int i = 0; i < photoUrls.length; i++) {
        final url = photoUrls[i];
        print('📸 Uploading photo ${i + 1}/${photoUrls.length}: $url');
        
        final response = await addCompanyPhoto(photoUrl: url);
        
        if (response['success'] == true) {
          successfulUploads.add({
            'url': url,
            'documentId': response['data']?['_id'] ?? response['data']?['id'],
            'data': response['data'],
          });
          print('✅ Photo ${i + 1} uploaded successfully');
        } else {
          failedUrls.add(url);
          print('❌ Photo ${i + 1} upload failed: ${response['error']}');
        }
      }

      final allSuccess = failedUrls.isEmpty;
      print('${allSuccess ? '✅' : '⚠️'} Photo upload completed: ${successfulUploads.length} successful, ${failedUrls.length} failed');

      return {
        'success': allSuccess,
        'message': allSuccess 
          ? 'All photos uploaded successfully' 
          : '${successfulUploads.length} photos uploaded, ${failedUrls.length} failed',
        'successfulUploads': successfulUploads,
        'failedUrls': failedUrls,
        'totalProcessed': photoUrls.length,
        'successCount': successfulUploads.length,
        'failureCount': failedUrls.length,
      };
    } catch (e) {
      print('❌ uploadCompanyPhotos() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 🆕 Add document against company ID and type
  /// Endpoint: POST /api/v1/company/add_documents_against_company_id_and_type
  /// Document types: 'CRC', 'GST', 'IDP', 'CPHOTO'
  static Future<Map<String, dynamic>> addDocumentToCompany({
    required String documentType,
    required String documentUrl,
  }) async {
    try {
      final token = await _getToken();
      print('📝 Adding document to company');
      print('   Document Type: $documentType');
      print('   Document URL: $documentUrl');
      print(
          '   Endpoint: POST $_baseUrl/add_documents_against_company_id_and_type');

      final res = await http.post(
        Uri.parse('$_baseUrl/add_documents_against_company_id_and_type'),
        headers: _headers(token),
        body: jsonEncode({
          'documentType': documentType,
          'documentUrl': documentUrl,
        }),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          print('✅ Document added successfully');
          return {
            'success': true,
            'data': jsonResponse['data'],
            'message': jsonResponse['message'] ?? 'Document added successfully',
          };
        } else {
          return {
            'success': false,
            'error': jsonResponse['message'] ?? 'Failed to add document',
          };
        }
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ addDocumentToCompany() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 📋 Get company name, logo, and registration status
  /// Used on home page for company name, logo, and status display
  /// Endpoint: GET /api/v1/company/get_company_name_and_status
  static Future<Map<String, dynamic>> getCompanyNameAndStatus() async {
    try {
      print('📋 Fetching company name, logo, and status...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print('📡 Calling API: $_baseUrl/get_company_name_and_status');

      final res = await http.get(
        Uri.parse('$_baseUrl/get_company_name_and_status'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as Map<String, dynamic>;

          print('✅ Company info fetched successfully');
          print('   Company Name: ${data['company_name']}');
          print('   Logo URL: ${data['logo_url']}');
          print('   Status: ${data['status']}');

          return {
            'success': true,
            'message': jsonResponse['message'],
            'data': {
              'companyName': data['company_name'],
              'logoUrl': data['logo_url'],
              'status': data['status'],
            },
          };
        } else {
          return {
            'success': false,
            'error': 'Invalid API response format',
          };
        }
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ getCompanyNameAndStatus() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Get Terms and Conditions (HTML content)
  static Future<String> getTermsAndConditions() async {
    try {
      print('📄 Fetching Terms & Conditions...');
      print('📡 Calling API: $_baseUrl/terms');

      final res = await http.get(
        Uri.parse('$_baseUrl/terms'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'text/html',
        },
      );

      print('   Response status: ${res.statusCode}');

      if (res.statusCode == 200) {
        print('✅ Terms & Conditions fetched successfully');
        return res.body; // Returns HTML content
      } else {
        print('❌ Failed to load Terms & Conditions (${res.statusCode})');
        throw Exception('Failed to load Terms & Conditions');
      }
    } catch (e) {
      print('❌ getTermsAndConditions() error: $e');
      throw Exception('Network error: $e');
    }
  }


  /// Get category skills (industry skill categories)
  /// Returns a list of category skills with their details
  static Future<List<Map<String, dynamic>>> getCategorySkills() async {
    try {
      print('📋 Fetching category skills...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print(
          '📡 Calling API: https://work-force-360.vercel.app/api/v1/industry_skill/category_skills');

      final res = await http.get(
        Uri.parse(
            'https://work-force-360.vercel.app/api/v1/industry_skill/category_skills'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as List<dynamic>;
          final categorySkills = data
              .map((e) => e as Map<String, dynamic>)
              .toList();

          print('✅ Category skills fetched successfully (${categorySkills
              .length} items)');
          return categorySkills;
        } else {
          print('⚠️ Invalid API response format');
          return [];
        }
      } else {
        print('⚠️ API error (${res.statusCode}): ${res.body}');
        return [];
      }
    } catch (e) {
      print('❌ getCategorySkills() error: $e');
      return [];
    }
  }

  /// Get sub-category skills for a specific category skill
  /// [categorySkillId] - The ID of the category skill to fetch sub-categories for
  /// Returns a list of sub-category skills
  static Future<List<Map<String, dynamic>>> getSubCategorySkills(
      String categorySkillId) async {
    try {
      print('📋 Fetching sub-category skills for category: $categorySkillId...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print(
          '📡 Calling API: https://work-force-360.vercel.app/api/v1/industry_skill/sub_category_skills/$categorySkillId');

      final res = await http.get(
        Uri.parse(
            'https://work-force-360.vercel.app/api/v1/industry_skill/sub_category_skills/$categorySkillId'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as List<dynamic>;
          final subCategorySkills = data
              .map((e) => e as Map<String, dynamic>)
              .toList();

          print('✅ Sub-category skills fetched successfully (${subCategorySkills
              .length} items)');
          return subCategorySkills;
        } else {
          print('⚠️ Invalid API response format');
          return [];
        }
      } else {
        print('⚠️ API error (${res.statusCode}): ${res.body}');
        return [];
      }
    } catch (e) {
      print('❌ getSubCategorySkills() error: $e');
      return [];
    }
  }

  /// Post a job to the external job creation API
  /// Endpoint: POST /api/v1/job/create_job_post
  /// This is called after the job is successfully created in Firebase
  static Map<String, dynamic> buildCreateJobPostRequestBody({
    required String companyId,
    required String skillCategoryId,
    required String subCategoryId,
    required String industryTypeId,
    required int tier,
    required String description,
    required double latitude,
    required double longitude,
    required String workAddress,
    required String? nearbyLandmark,
    required String? scheduledStartDateTime,
    required String? scheduledEndDateTime,
    required String scheduledDuration,
    required String durationType,
    required String? shift,
    required int workers,
    required int? experienceRequired,
    required int wage,
    required int expectedTotal,
    required String name,
    required String countryCode,
    required String phoneNumber,
    required String email,
    required String? languagePreference,
    required bool toolProvided,
    required String? toolDetails,
    required String? specialInstructions,
  }) {
    return {
      'companyId': companyId,
      'skillCategoryId': skillCategoryId,
      'subCategoryId': subCategoryId,
      'industryTypeId': industryTypeId,
      'tier': tier,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'workAddress': workAddress,
      if (nearbyLandmark != null && nearbyLandmark.isNotEmpty)
        'nearbyLandmark': nearbyLandmark,
      if (scheduledStartDateTime != null)
        'scheduledStartDateTime': scheduledStartDateTime,
      if (scheduledEndDateTime != null)
        'scheduledEndDateTime': scheduledEndDateTime,
      'scheduledDuration': scheduledDuration,
      'durationType': durationType,
      if (shift != null && shift.isNotEmpty) 'shift': shift,
      'workers': workers,
      if (experienceRequired != null)
        'experienceRequired': experienceRequired,
      'wage': wage,
      'expectedTotal': expectedTotal,
      'name': name,
      'countryCode': countryCode,
      'phoneNumber': phoneNumber,
      'email': email,
      if (languagePreference != null && languagePreference.isNotEmpty)
        'languagePreference': languagePreference,
      'toolProvided': toolProvided,
      if (toolDetails != null && toolDetails.isNotEmpty)
        'toolDetails': toolDetails,
      if (specialInstructions != null && specialInstructions.isNotEmpty)
        'specialInstructions': specialInstructions,
    };
  }

  static Future<Map<String, dynamic>> createJobPost({
    required String companyId,
    required String skillCategoryId,
    required String subCategoryId,
    required String industryTypeId,
    required int tier,
    required String description,
    required double latitude,
    required double longitude,
    required String workAddress,
    required String? nearbyLandmark,
    required String? scheduledStartDateTime,
    required String? scheduledEndDateTime,
    required String scheduledDuration,
    required String durationType,
    required String? shift,
    required int workers,
    required int? experienceRequired,
    required int wage,
    required int expectedTotal,
    required String name,
    required String countryCode,
    required String phoneNumber,
    required String email,
    required String? languagePreference,
    required bool toolProvided,
    required String? toolDetails,
    required String? specialInstructions,
  }) async {
    try {
      print('📤 Posting job to external API...');
      print(
          '   Endpoint: POST https://work-force-360.onrender.com/api/v1/job/create_job_post');

      final token = await _getToken();
      print('✅ Token retrieved successfully');

      final body = buildCreateJobPostRequestBody(
        companyId: companyId,
        skillCategoryId: skillCategoryId,
        subCategoryId: subCategoryId,
        industryTypeId: industryTypeId,
        tier: tier,
        description: description,
        latitude: latitude,
        longitude: longitude,
        workAddress: workAddress,
        nearbyLandmark: nearbyLandmark,
        scheduledStartDateTime: scheduledStartDateTime,
        scheduledEndDateTime: scheduledEndDateTime,
        scheduledDuration: scheduledDuration,
        durationType: durationType,
        shift: shift,
        workers: workers,
        experienceRequired: experienceRequired,
        wage: wage,
        expectedTotal: expectedTotal,
        name: name,
        countryCode: countryCode,
        phoneNumber: phoneNumber,
        email: email,
        languagePreference: languagePreference,
        toolProvided: toolProvided,
        toolDetails: toolDetails,
        specialInstructions: specialInstructions,
      );

      print('📋 Request body:');
      body.forEach((key, value) {
        print('   $key: $value');
      });

      final res = await http.post(
        Uri.parse(
            'https://work-force-360.onrender.com/api/v1/job/create_job_post'),
        headers: _headers(token),
        body: jsonEncode(body),
      );

      print('   Response status: ${res.statusCode}');
      print('   Response body: ${res.body}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200 || res.statusCode == 201) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          print('✅ Job posted to external API successfully');
          return {
            'success': true,
            'message': jsonResponse['message'] ?? 'Job posted successfully',
            'data': jsonResponse['data'],
          };
        } else {
          print('⚠️ API returned success=false');
          return {
            'success': false,
            'error': jsonResponse['message'] ?? 'Failed to post job',
          };
        }
      } else {
        throw Exception('API error (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      print('❌ createJobPost() error: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// 🆕 Get category skills with industry type mapping
  /// Fetches skills and returns them with proper ID mapping for job creation
  static Future<
      List<Map<String, dynamic>>> getCategorySkillsForJobPosting() async {
    try {
      print('📋 Fetching category skills for job posting...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print(
          '📡 Calling API: https://work-force-360.vercel.app/api/v1/industry_skill/category_skills');

      final res = await http.get(
        Uri.parse(
            'https://work-force-360.vercel.app/api/v1/industry_skill/category_skills'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as List<dynamic>;

          // Map API response to job posting requirements
          final skillsForJobPosting = data.map((e) {
            final skill = e as Map<String, dynamic>;
            return {
              'skillCategoryId': skill['id'],
              // Map 'id' to 'skillCategoryId'
              'industryTypeId': skill['industry_type_id'],
              // Map 'industry_type_id' to 'industryTypeId'
              'name': skill['name'],
              'tier': skill['tier'],
              'isActive': skill['is_active'],
              'createdAt': skill['created_at'],
              'updatedAt': skill['updated_at'],
            };
          }).toList();

          print('✅ Category skills fetched successfully (${skillsForJobPosting
              .length} items)');
          skillsForJobPosting.forEach((skill) {
            print(
                '   - ${skill['name']}: skillCategoryId=${skill['skillCategoryId']}, industryTypeId=${skill['industryTypeId']}');
          });

          return skillsForJobPosting;
        } else {
          print('⚠️ Invalid API response format');
          return [];
        }
      } else {
        print('⚠️ API error (${res.statusCode}): ${res.body}');
        return [];
      }
    } catch (e) {
      print('❌ getCategorySkillsForJobPosting() error: $e');
      return [];
    }
  }

  /// 🆕 Get sub-category skills for job posting
  /// Fetches sub-categories for a specific skill category
  static Future<List<Map<String, dynamic>>> getSubCategorySkillsForJobPosting(
      String categorySkillId) async {
    try {
      print('📋 Fetching sub-category skills for category: $categorySkillId...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print(
          '📡 Calling API: https://work-force-360.vercel.app/api/v1/industry_skill/sub_category_skills/$categorySkillId');

      final res = await http.get(
        Uri.parse(
            'https://work-force-360.vercel.app/api/v1/industry_skill/sub_category_skills/$categorySkillId'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true) {
          final data = jsonResponse['data'] as List<dynamic>;

          // Map sub-category response
          final subCategorySkills = data.map((e) {
            final skill = e as Map<String, dynamic>;
            return {
              'subCategoryId': skill['id'],
              'name': skill['name'],
              'categorySkillId': skill['category_skill_id'],
              'tier': skill['tier'],
              'isActive': skill['is_active'],
              'createdAt': skill['created_at'],
              'updatedAt': skill['updated_at'],
            };
          }).toList();

          print('✅ Sub-category skills fetched successfully (${subCategorySkills
              .length} items)');
          return subCategorySkills;
        } else {
          print('⚠️ Invalid API response format');
          return [];
        }
      } else {
        print('⚠️ API error (${res.statusCode}): ${res.body}');
        return [];
      }
    } catch (e) {
      print('❌ getSubCategorySkillsForJobPosting() error: $e');
      return [];
    }
  }

  /// 🆕 Get available jobs from API
  /// Endpoint: GET /api/v1/job/get_all_job_posts
  /// Returns a list of active jobs sorted by creation date
  static Future<List<Map<String, dynamic>>> getAvailableJobs() async {
    try {
      print('📋 Fetching available jobs from API...');

      final token = await _getToken();
      print('✅ Token retrieved successfully');
      print('📡 Calling API: https://work-force-360.vercel.app/api/v1/job/get_all_job_posts');

      final res = await http.get(
        Uri.parse('https://work-force-360.vercel.app/api/v1/job/get_all_job_posts'),
        headers: _headers(token),
      );

      print('   Response status: ${res.statusCode}');

      _checkAuthError(res.statusCode);

      if (res.statusCode == 200) {
        final jsonResponse = jsonDecode(res.body) as Map<String, dynamic>;

        if (jsonResponse['success'] == true && jsonResponse['data'] != null) {
          final data = jsonResponse['data'] as List<dynamic>;

          // Map API response to job list format
          final jobsList = data.cast<Map<String, dynamic>>().toList();
          print('✅ Available jobs fetched successfully (${jobsList.length} jobs)');

          // Log first job structure for debugging
          if (jobsList.isNotEmpty) {
            print('   Sample job structure:');
            final firstJob = jobsList.first;
            print('   - ID: ${firstJob['id']}');
            print('   - Description: ${firstJob['description']}');
            print('   - Status: ${firstJob['status']}');
            print('   - Created at: ${firstJob['created_at']}');
          }

          return jobsList;
        } else {
          print('⚠️ Invalid API response or no data returned');
          return [];
        }
      } else {
        print('⚠️ API error (${res.statusCode}): ${res.body}');
        return [];
      }
    } catch (e) {
      print('❌ getAvailableJobs() error: $e');
      return [];
    }
  }
  /// ❌ Cancel a job post
  /// Cancels a specific job posting by ID
  static Future<bool> cancelJobPost(String jobId) async {
    try {
      print('❌ Cancelling job post: $jobId...');
      print('📡 Calling API: https://work-force-360.vercel.app/api/v1/job/cancel_job_post/$jobId');

      final response = await http.patch(
        Uri.parse('https://work-force-360.vercel.app/api/v1/job/cancel_job_post/$jobId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'status': 'cancelled'}),
      );

      print('   Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        print('✅ Job post cancelled successfully');
        return true;
      } else {
        print('⚠️ API error (${response.statusCode}): ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ cancelJobPost() error: $e');
      throw Exception('Failed to cancel job: $e');
    }
  }



}

