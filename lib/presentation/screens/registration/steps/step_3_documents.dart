import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/models/address_model.dart';
import '../../../../data/services/api_service.dart';
import '../../../../logic/bloc/auth/auth_cubit.dart';
import '../../../widgets/file_upload_section.dart';
import '../../../widgets/section_header.dart';
import '../widgets/navigation_buttons.dart';

class Step3Documents extends StatefulWidget {
  final String userId;
  final Map<String, dynamic> formData;
  final List<AddressModel> addresses;
  final VoidCallback onBack;
  final bool isOptional;

  const Step3Documents({
    super.key,
    required this.userId,
    required this.formData,
    required this.addresses,
    required this.onBack,
    this.isOptional = false,
  });

  @override
  State<Step3Documents> createState() => _Step3DocumentsState();
}

class _Step3DocumentsState extends State<Step3Documents> {

  // File Uploads
  List<File> regCertificateFiles = [];
  List<File> gstFiles = [];
  List<File> idProofFiles = [];
  File? companyLogo;
  List<File> companyPhotos = [];

  // Error Flags
  bool regCertificateError = false;
  bool idProofError = false;

  @override
  void initState() {
    super.initState();

    // Unfocus keyboard when page loads (only once)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).unfocus();
    });
  }

  void _skip() {
    // Skip documents and proceed to home
    if (!mounted) return;
    final companyName = widget.formData['companyName'] as String?;
    context.read<AuthCubit>().resetToAuthenticated(
      widget.userId,
      companyName: companyName,
    );
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _saveAndSubmit() async {
    try {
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

      await _uploadAndSubmitDocumentsOnly();
      if (!mounted) return;

      // Close loading dialog
      Navigator.of(context).pop();

      final companyName = widget.formData['companyName'] as String?;
      await context.read<AuthCubit>().resetToAuthenticated(
        widget.userId,
        companyName: companyName,
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        // Close loading dialog
        Navigator.of(context).pop();

        print('❌ Step 3 submit failed: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _uploadAndSubmitDocumentsOnly() async {
    final companyId = widget.formData['companyId'];
    if (companyId == null || companyId.toString().isEmpty) {
      throw Exception('Company ID missing');
    }

    print('📋 Step 3: Uploading documents for Company ID: $companyId');

    // Upload documents
    final regUrls = await _uploadListViaAPI(regCertificateFiles, "regCertificate");
    final gstUrls = await _uploadListViaAPI(gstFiles, "gst");
    final idUrls = await _uploadListViaAPI(idProofFiles, "idProof");
    final logoUrl = await _uploadLogoViaAPI();
    final photoUrls = await _uploadListViaAPI(companyPhotos, "companyPhoto");

    final List<Map<String, String>> documents = [];

    for (final url in regUrls) {
      documents.add({
        "documentType": "CRC",
        "documentUrl": url,
      });
    }

    for (final url in gstUrls) {
      documents.add({
        "documentType": "GST",
        "documentUrl": url,
      });
    }

    for (final url in idUrls) {
      documents.add({
        "documentType": "IDP",
        "documentUrl": url,
      });
    }

    if (logoUrl != null && logoUrl.isNotEmpty) {
      documents.add({
        "documentType": "LOGO",
        "documentUrl": logoUrl,
      });
    }

    for (final url in photoUrls) {
      documents.add({
        "documentType": "CPHOTO",
        "documentUrl": url,
      });
    }

    print('📤 Calling update_document_info API');
    print('   CompanyId: $companyId');
    print('   Logo URL: $logoUrl');
    print('   Documents count: ${documents.length}');
    print('   Documents: $documents');

    try {
      final response = await CompanyApiService.updateDocuments(
        companyId: companyId,
        logoUrl: logoUrl,
        documents: documents,
      );

      print('📡 API Response:');
      print('   Success: ${response['success']}');
      print('   Message: ${response['message']}');
      print('   Full Response: $response');

      if (response['success'] != true) {
        throw Exception('API Error: ${response['message'] ?? response['error'] ?? 'Unknown error'}');
      }

      print('✅ Documents submitted successfully');
    } catch (e) {
      print('❌ API Call Failed: $e');
      rethrow;
    }
  }

  Future<List<String>> _uploadListViaAPI(List<File> files,
      String docType) async {
    List<String> urls = [];
    for (var file in files) {
      try {
        final result = await CompanyApiService.uploadDocument(
          file: file,
          documentType: docType,
        );

        if (result['success']) {
          urls.add(result['file_url']);
          print('✅ Uploaded $docType: ${result['file_url']}');
        } else {
          print('❌ Failed to upload $docType: ${result['error']}');
        }
      } catch (e) {
        print('❌ Error uploading $docType: $e');
      }
    }
    return urls;
  }

  Future<String?> _uploadLogoViaAPI() async {
    if (companyLogo == null) return null;

    try {
      final result = await CompanyApiService.uploadDocument(
        file: companyLogo!,
        documentType: "companyLogo",
      );

      if (result['success']) {
        print('✅ Uploaded company logo: ${result['file_url']}');
        return result['file_url'];
      } else {
        print('❌ Failed to upload logo: ${result['error']}');
        return null;
      }
    } catch (e) {
      print('❌ Error uploading logo: $e');
      return null;
    }
  }

  /// 🆕 Get upload URL from API when file is selected
  Future<void> _getUploadUrlAndShowResult(String documentType, List<File> files) async {
    if (files.isEmpty) return;

    try {
      print('\n🆕 FILE SELECTED IN STEP 3');
      print('   Document Type: $documentType');
      print('   File Count: ${files.length}');
      print('   Files: ${files.map((f) => f.path.split('/').last).toList()}');

      // Extract file extension from the first file
      final filePath = files.first.path;
      final fileExtension = filePath.split('.').last.toLowerCase();
      print('   File Extension: $fileExtension');

      // Call API to get upload URL with file_type
      final response = await CompanyApiService.getCompanyDocumentUploadUrl(
        documentType: documentType,
        fileType: fileExtension,
      );

      if (mounted) {
        if (response['success']) {
          print('\n✅ SUCCESS - Upload URL Received');

        } else {
          print('\n❌ ERROR - Failed to get upload URL');
          // Show error snackbar
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${response['error']}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Exception while getting upload URL: $e');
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


  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Skip button at top right
                Row(
                  children: [
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: _skip,
                      icon: Icon(Icons.skip_next, color: Theme
                          .of(context)
                          .colorScheme
                          .primary),
                      label: const Text('Skip',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme
                            .of(context)
                            .colorScheme
                            .primary,
                        side: BorderSide(color: Theme
                            .of(context)
                            .colorScheme
                            .primary, width: 1.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SectionHeader(title: "Documents"),
                const SizedBox(height: 8),

                // Company Registration Certificate
                FileUploadSection(
                  title: "Company Registration Certificate",
                  buttonText: "Upload Certificate",
                  buttonIcon: Icons.upload,
                  files: regCertificateFiles,
                  hasError: false,
                  errorText: null,
                  onFilesAdded: (files) {
                    setState(() {
                      regCertificateFiles.addAll(files);
                    });
                    // 🆕 Call API to get upload URL
                    _getUploadUrlAndShowResult("regCertificate", files);
                  },
                  onFileRemoved: (i) =>
                      setState(() {
                        regCertificateFiles.removeAt(i);
                      }),
                ),

                const SizedBox(height: 16),

                // GST Certificate
                FileUploadSection(
                  title: "GST Certificate",
                  buttonText: "Upload GST",
                  buttonIcon: Icons.upload,
                  files: gstFiles,
                  onFilesAdded: (files) {
                    setState(() => gstFiles.addAll(files));
                    // 🆕 Call API to get upload URL
                    _getUploadUrlAndShowResult("gst", files);
                  },
                  onFileRemoved: (i) => setState(() => gstFiles.removeAt(i)),
                ),

                const SizedBox(height: 16),

                // ID Proof
                FileUploadSection(
                  title: "ID Proof (PAN / Aadhaar)",
                  buttonText: "Upload ID Proof",
                  buttonIcon: Icons.image,
                  files: idProofFiles,
                  hasError: false,
                  errorText: null,
                  allowImages: true,
                  allowFiles: true,
                  allowMultiple: true,
                  onFilesAdded: (files) {
                    setState(() {
                      idProofFiles.addAll(files);
                    });
                    // 🆕 Call API to get upload URL
                    _getUploadUrlAndShowResult("idProof", files);
                  },
                  onFileRemoved: (i) =>
                      setState(() => idProofFiles.removeAt(i)),
                ),

                const SizedBox(height: 20),

                // Company Logo Upload (Image Only)
                FileUploadSection(
                  title: "Company Logo",
                  buttonText: "Upload Logo",
                  buttonIcon: Icons.image,
                  files: companyLogo == null ? [] : [companyLogo!],
                  allowImages: true,
                  allowFiles: false,
                  allowMultiple: false,
                  onFilesAdded: (files) {
                    setState(() {
                      companyLogo = files.isNotEmpty ? files.first : null;
                    });
                    // 🆕 Call API to get upload URL
                    _getUploadUrlAndShowResult("companyLogo", files);
                  },
                  onFileRemoved: (i) {
                    setState(() {
                      companyLogo = null;
                    });
                  },
                ),

                const SizedBox(height: 16),

                // Company Photos (Multiple, Optional)
                FileUploadSection(
                  title: "Company Photos",
                  buttonText: "Upload Photos",
                  buttonIcon: Icons.photo_library,
                  files: companyPhotos,
                  allowImages: true,
                  allowFiles: false,
                  allowMultiple: true,
                  onFilesAdded: (files) {
                    setState(() {
                      companyPhotos.addAll(files);
                    });
                    // Call API to get upload URL
                    _getUploadUrlAndShowResult("companyPhoto", files);
                  },
                  onFileRemoved: (i) =>
                      setState(() => companyPhotos.removeAt(i)),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
        NavigationButtons(
          onBack: widget.onBack,
          onNext: _saveAndSubmit,
          nextLabel: 'Submit',
        ),
      ],
    );
  }
}
