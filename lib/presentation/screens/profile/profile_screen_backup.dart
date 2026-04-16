import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

import '../../../data/models/registration_model.dart';
import '../../../data/models/block_record_model.dart';
import '../../../data/repositories/block_history_repository.dart';
import '../../../data/services/firebase_storage.dart';
import '../bank_details/bank_details_screen.dart';
import '../block_history/block_history_page.dart';

import 'package:image_picker/image_picker.dart';

class ProfilePage extends StatefulWidget {
  final String companyId; // Firestore doc id in companies_users (e.g. "C001")

  const ProfilePage({super.key, required this.companyId});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _firestore = FirebaseFirestore.instance;
  CompanyRegistration? _company;
  Map<String, dynamic>? _companyRawData; // Store raw data to access fields not in model
  bool _loading = true;
  bool _uploading = false;
  bool _isLocating = false;

  // Rating and cancellation statistics
  double _averageRating = 0.0;
  int _totalRatings = 0;
  double _cancellationRate = 0.0;
  int _totalJobs = 0;
  int _cancelledJobs = 0;

  // Account status and block information
  AccountStatus _accountStatus = AccountStatus.active;
  BlockRecord? _activeBlockRecord; // Current active block if any
  final BlockHistoryRepository _blockHistoryRepo = BlockHistoryRepository();


  @override
  void initState() {
    super.initState();
    _loadCompany();
  }

  Future<void> _loadCompany() async {
    setState(() => _loading = true);
    try {
      final doc = await _firestore.collection('companies_users').doc(widget.companyId).get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _company = CompanyRegistration.fromMap(data);
          _companyRawData = data; // Store raw data for fields not in model

          // Load account status using the enum
          final statusString = data['status'] ?? 'active';
          _accountStatus = AccountStatus.fromString(statusString);
        });

        // Load ratings and cancellations after loading company data
        await _loadRatingsAndCancellations();

        // Load active block record if account is blocked
        await _loadActiveBlockRecord();
      } else {
        // doc not found - show empty
        setState(() {
          _company = null;
          _companyRawData = null;
        });
      }
    } catch (e) {
      debugPrint('Failed to load company: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load profile: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadActiveBlockRecord() async {
    try {
      final blockRecord = await _blockHistoryRepo.getActiveBlockRecord(widget.companyId);
      setState(() {
        _activeBlockRecord = blockRecord;
      });
    } catch (e) {
      debugPrint('Failed to load active block record: $e');
    }
  }

  Future<void> _loadRatingsAndCancellations() async {
    try {
      // Query completed jobs where this company was assigned
      final completedJobsSnapshot = await _firestore
          .collection('jobs')
          .where('assignedCompanyId', isEqualTo: widget.companyId)
          .where('status', isEqualTo: 'completed')
          .get();

      // Query rejected/cancelled jobs
      final cancelledJobsSnapshot = await _firestore
          .collection('jobs')
          .where('assignedCompanyId', isEqualTo: widget.companyId)
          .where('status', whereIn: ['cancelled_by_company', 'rejected_by_worker'])
          .get();

      // Calculate total jobs
      final totalJobs = completedJobsSnapshot.docs.length + cancelledJobsSnapshot.docs.length;

      if (totalJobs == 0) {
        setState(() {
          _totalJobs = 0;
          _averageRating = 0.0;
          _totalRatings = 0;
          _cancellationRate = 0.0;
          _cancelledJobs = 0;
        });
        return;
      }

      // Calculate average rating from completed jobs
      double totalRating = 0.0;
      int ratedJobsCount = 0;

      for (var doc in completedJobsSnapshot.docs) {
        final data = doc.data();
        if (data.containsKey('companyRating') && data['companyRating'] != null) {
          totalRating += (data['companyRating'] as num).toDouble();
          ratedJobsCount++;
        }
      }

      final avgRating = ratedJobsCount > 0 ? totalRating / ratedJobsCount : 0.0;
      final cancellationRate = (cancelledJobsSnapshot.docs.length / totalJobs) * 100;

      setState(() {
        _averageRating = avgRating;
        _totalRatings = ratedJobsCount;
        _cancellationRate = cancellationRate;
        _totalJobs = totalJobs;
        _cancelledJobs = cancelledJobsSnapshot.docs.length;
      });
    } catch (e) {
      debugPrint('Failed to load ratings and cancellations: $e');
      // Set default values on error
      setState(() {
        _totalJobs = 0;
        _averageRating = 0.0;
        _totalRatings = 0;
        _cancellationRate = 0.0;
        _cancelledJobs = 0;
      });
    }
  }

  Future<void> _pickAndUploadFile(String storageFolder, String fileGroupField) async {
    // fileGroupField is one of: 'regCertificateUrls', 'gstCertificateUrls', 'idProofUrls'
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final file = File(picked.path);

    setState(() => _uploading = true);
    try {
      final url = await FirebaseStorageService.uploadFile(
        file: file,
        userId: _company?.userId ?? widget.companyId,
        storagePath: storageFolder,
      );

      if (url != null) {
        // Update Firestore array field
        await _firestore.collection('companies_users').doc(widget.companyId).update({
          fileGroupField: FieldValue.arrayUnion([url])
        });

        await _loadCompany(); // refresh local data
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Uploaded successfully'), backgroundColor: Colors.green),
        );
      } else {
        throw Exception('Upload returned null url');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _uploading = false);
    }
  }

  void _openDocumentsViewer(List<String> urls, String title) {
    if (urls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No $title documents available'), backgroundColor: Colors.orange),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) {
        return Dialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            constraints: const BoxConstraints(maxHeight: 480, maxWidth: 600),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.surface,
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    itemCount: urls.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final url = urls[i];
                      return GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) {
                            return Scaffold(
                              appBar: AppBar(
                                title: Text('$title (${i + 1})'),
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                foregroundColor: Colors.white,
                              ),
                              body: Center(
                                child: InteractiveViewer(
                                  child: Image.network(
                                    url,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 64),
                                  ),
                                ),
                              ),
                            );
                          }));
                        },
                        child: Container(
                          height: 120,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image)),
                            ),
                          ),
                        ),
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

  String _maskAccountNumber(String acc) {
    if (acc.isEmpty) return 'Not added';
    final cleaned = acc.toString();
    if (cleaned.length <= 4) return cleaned;
    final visible = cleaned.substring(cleaned.length - 4);
    return '*' * (cleaned.length - 4) + visible;
  }

  // New method: show dialog to edit address
  Future<void> _showEditAddressDialog() async {
    // Controllers for text fields
    final addressController = TextEditingController(text: _company?.address);
    final cityController = TextEditingController(text: _company?.city);
    final stateController = TextEditingController(text: _company?.state);

    // Show dialog
    showDialog(
      context: context,
      builder: (_) {
        return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('Edit Address'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Use My Location button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isLocating ? null : () async {
                            setDialogState(() => _isLocating = true);
                            setState(() => _isLocating = true);
                            await _getCurrentLocation(addressController, cityController, stateController);
                            setDialogState(() => _isLocating = false);
                            setState(() => _isLocating = false);
                          },
                          icon: _isLocating
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location),
                          label: Text(_isLocating ? 'Getting location...' : 'Use My Location'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text('Or enter manually:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: addressController,
                        decoration: InputDecoration(
                          labelText: 'Address',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: cityController,
                        decoration: InputDecoration(
                          labelText: 'City',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: stateController,
                        decoration: InputDecoration(
                          labelText: 'State',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      // Cancel
                      Navigator.of(context).pop();
                    },
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      // Save changes
                      final newAddress = addressController.text.trim();
                      final newCity = cityController.text.trim();
                      final newState = stateController.text.trim();

                      if (newAddress.isEmpty || newCity.isEmpty || newState.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please fill in all fields'), backgroundColor: Colors.red),
                        );
                        return;
                      }

                      try {
                        await _firestore.collection('companies_users').doc(widget.companyId).update({
                          'address': newAddress,
                          'city': newCity,
                          'state': newState,
                        });

                        // Refresh local company data
                        _loadCompany();

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Address updated'), backgroundColor: Colors.green),
                        );
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to update address: $e'), backgroundColor: Colors.red),
                        );
                      } finally {
                        Navigator.of(context).pop(); // Close dialog
                      }
                    },
                    child: const Text('Save'),
                  ),
                ],
              );
            }
        );
      },
    );
  }

  // New method: show dialog to edit contact person details
  Future<void> _showEditContactDialog() async {
    // Controllers for text fields
    final nameController = TextEditingController(text: _company?.contactPersonName);
    final phoneController = TextEditingController(text: _company?.phone);
    String? phoneError;

    // Show dialog
    showDialog(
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
                    // Pick from Contacts button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.of(context).pop(); // Close dialog first
                          await _pickContact(); // Pick contact
                        },
                        icon: const Icon(Icons.contacts),
                        label: const Text('Pick from Contacts'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    const Text('Or enter manually:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneController,
                      decoration: InputDecoration(
                        labelText: 'Phone',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.phone),
                        helperText: 'Enter 10-digit mobile number',
                        errorText: phoneError,
                        counterText: '',
                      ),
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          if (value.isEmpty) {
                            phoneError = null;
                          } else if (value.length < 10) {
                            phoneError = 'Phone number must be 10 digits';
                          } else if (!_isValidPhoneNumber(value)) {
                            phoneError = 'Invalid phone number';
                          } else {
                            phoneError = null;
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // Cancel
                    Navigator.of(context).pop();
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    // Save changes
                    final newName = nameController.text.trim();
                    final newPhone = phoneController.text.trim();

                    if (newName.isEmpty || newPhone.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please fill in all fields'), backgroundColor: Colors.red),
                      );
                      return;
                    }

                    // Validate phone number
                    if (!_isValidPhoneNumber(newPhone)) {
                      setDialogState(() {
                        phoneError = 'Please enter a valid 10-digit phone number';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter a valid 10-digit phone number'), backgroundColor: Colors.red),
                      );
                      return;
                    }

                    try {
                      await _firestore.collection('companies_users').doc(widget.companyId).update({
                        'contactPersonName': newName,
                        'phone': newPhone,
                      });

                      // Refresh local company data
                      _loadCompany();

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Contact details updated'), backgroundColor: Colors.green),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to update contact details: $e'), backgroundColor: Colors.red),
                      );
                    } finally {
                      Navigator.of(context).pop(); // Close dialog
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
          ? Center(child: Text('Company not found', style: theme.textTheme.titleLarge))
          : RefreshIndicator(
        onRefresh: _loadCompany,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with gradient + elevated Material for a premium look
              Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(16),
                shadowColor: theme.colorScheme.primary.withValues(alpha: 0.4),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary,
                        theme.colorScheme.primary.withValues(alpha: 0.8),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      // Logo with subtle white border
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: SizedBox(
                                width: 100,
                                height: 100,
                                child: _company!.logoUrl != null && _company!.logoUrl!.isNotEmpty
                                    ? Image.network(
                                  _company!.logoUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) {
                                    return Container(
                                      color: Colors.white,
                                      child: Icon(Icons.business, size: 50, color: theme.colorScheme.primary),
                                    );
                                  },
                                )
                                    : Container(
                                  color: Colors.white,
                                  child: Icon(Icons.business, size: 50, color: theme.colorScheme.primary),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 100,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white, width: 1.5),
                                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: _uploading ? null : _pickAndUploadLogo,
                              child: const Text('Edit Logo'),
                            ),
                          )
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _company!.companyName,
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Icon(Icons.verified, color: Colors.white, size: 20),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                _company!.industry,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.email_outlined, size: 18, color: Colors.white),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _company!.email,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),


              const SizedBox(height: 20),

              // Contact details card (Card for visual elevation)
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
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
                            Row(
                              children: [
                                Text(
                                  'Contact Person',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if ((_company?.contactPersonName ?? '').isEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                            const SizedBox(height: 12),
                            Text(
                              _company?.contactPersonName ?? 'Not added',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.phone, size: 18, color: theme.colorScheme.primary),
                                const SizedBox(width: 8),
                                Text(
                                  _company?.phone ?? 'Not added',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.contacts),
                            tooltip: 'Pick from contacts',
                            style: IconButton.styleFrom(
                              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                            ),
                            onPressed: _company == null ? null : _pickContact,
                          ),
                          const SizedBox(height: 4),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: 'Edit contact details',
                            style: IconButton.styleFrom(
                              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                            ),
                            onPressed: _company == null ? null : _showEditContactDialog,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Address card (Card for visual elevation)
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.location_on_outlined,
                          color: theme.colorScheme.secondary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Address',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if ((_company?.address ?? '').isEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                            const SizedBox(height: 12),
                            Text(
                              _company?.address ?? 'Not added',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_company?.city ?? ''}${(_company?.city ?? '').isNotEmpty && (_company?.state ?? '').isNotEmpty ? ', ' : ''}${_company?.state ?? ''}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          if (_isLocating)
                            const Padding(
                              padding: EdgeInsets.all(12.0),
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          else
                            IconButton(
                              icon: const Icon(Icons.my_location),
                              tooltip: 'Use my location',
                              style: IconButton.styleFrom(
                                backgroundColor: theme.colorScheme.secondary.withValues(alpha: 0.1),
                              ),
                              onPressed: _company == null ? null : () async {
                                setState(() => _isLocating = true);
                                final addressCtrl = TextEditingController();
                                final cityCtrl = TextEditingController();
                                final stateCtrl = TextEditingController();

                                await _getCurrentLocation(addressCtrl, cityCtrl, stateCtrl);

                                if (addressCtrl.text.isNotEmpty && cityCtrl.text.isNotEmpty && stateCtrl.text.isNotEmpty) {
                                  try {
                                    await _firestore.collection('companies_users').doc(widget.companyId).update({
                                      'address': addressCtrl.text,
                                      'city': cityCtrl.text,
                                      'state': stateCtrl.text,
                                    });
                                    await _loadCompany();
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed to save address: $e'), backgroundColor: Colors.red),
                                      );
                                    }
                                  }
                                }

                                setState(() => _isLocating = false);
                              },
                            ),
                          const SizedBox(height: 4),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: 'Edit address',
                            style: IconButton.styleFrom(
                              backgroundColor: theme.colorScheme.secondary.withValues(alpha: 0.1),
                            ),
                            onPressed: _company == null ? null : _showEditAddressDialog,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),



              const SizedBox(height: 16),

              // Bank details (reads nested bankDetails if exists)
              _buildBankCard(),
              const SizedBox(height: 16),

              // Ratings & Cancellation rate (card with stars)
              Card(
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
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_totalRatings > 0) ...[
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
                                          i < _averageRating.round() ? Icons.star : Icons.star_border,
                                          color: Colors.amber,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_averageRating.toStringAsFixed(1)}/5',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '($_totalRatings ${_totalRatings == 1 ? 'rating' : 'ratings'})',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                ),
                              ),
                            ] else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _totalJobs == 0
                                    ? Colors.grey.withValues(alpha: 0.1)
                                    : _cancellationRate < 5
                                        ? Colors.green.withValues(alpha: 0.1)
                                        : _cancellationRate < 15
                                            ? Colors.orange.withValues(alpha: 0.1)
                                            : Colors.red.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _totalJobs > 0 ? '${_cancellationRate.toStringAsFixed(1)}%' : 'N/A',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: _totalJobs == 0
                                      ? Colors.grey[700]
                                      : _cancellationRate < 5
                                          ? Colors.green[700]
                                          : _cancellationRate < 15
                                              ? Colors.orange[700]
                                              : Colors.red[700],
                                ),
                              ),
                            ),
                            if (_totalJobs > 0) ...[
                              const SizedBox(height: 4),
                              Text(
                                '($_cancelledJobs/$_totalJobs jobs)',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Documents section header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Text(
                  'Documents',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Documents - separate groups: Reg / GST / ID Proof
              _buildDocumentsCard(),

              const SizedBox(height: 16),

              // Status & Block History
              Card(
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
                              color: _accountStatus == AccountStatus.active
                                  ? Colors.green.withValues(alpha: 0.1)
                                  : _accountStatus == AccountStatus.blocked
                                      ? Colors.red.withValues(alpha: 0.1)
                                      : Colors.orange.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              _accountStatus == AccountStatus.active
                                  ? Icons.check_circle
                                  : _accountStatus == AccountStatus.blocked
                                      ? Icons.block
                                      : Icons.warning,
                              color: _accountStatus == AccountStatus.active
                                  ? Colors.green
                                  : _accountStatus == AccountStatus.blocked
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
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _accountStatus.displayName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: _accountStatus == AccountStatus.active
                                        ? Colors.green[700]
                                        : _accountStatus == AccountStatus.blocked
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
                                  builder: (_) => BlockHistoryPage(companyId: widget.companyId),
                                ),
                              );
                            },
                            icon: const Icon(Icons.history, size: 18),
                            label: const Text('Block History'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                          ),
                        ],
                      ),
                      if (_accountStatus == AccountStatus.blocked && _activeBlockRecord != null) ...[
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
                                    color: Colors.red[700],
                                    size: 20,
                                  ),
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
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Blocked on: ${_formatDate(_activeBlockRecord!.blockedAt)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.admin_panel_settings,
                                    size: 16,
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Blocked by: ${_activeBlockRecord!.blockedBy}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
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
              ),


              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBankCard() {
    // Use raw data from Firestore since bankDetails is not in the model
    final bank = (_companyRawData != null && _companyRawData!.containsKey('bankDetails'))
        ? (_companyRawData!['bankDetails'] as Map<String, dynamic>?)
        : null;

    final accountHolder = bank?['accountHolderName'] ?? 'Not added';
    final accountNumber = bank?['accountNumber'] ?? '';
    final bankName = bank?['bankName'] ?? 'Not added';
    final ifsc = bank?['ifscCode'] ?? 'Not added';
    final theme = Theme.of(context);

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
                    color: theme.colorScheme.tertiary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.account_balance,
                    color: theme.colorScheme.tertiary,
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
                if (bank == null || bank.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
            if (bank != null && bank.isNotEmpty) ...[
              _buildBankInfoRow(Icons.account_circle_outlined, accountHolder, theme),
              const SizedBox(height: 10),
              _buildBankInfoRow(Icons.confirmation_number_outlined, _maskAccountNumber(accountNumber), theme),
              const SizedBox(height: 10),
              _buildBankInfoRow(Icons.account_balance, bankName, theme),
              const SizedBox(height: 10),
              _buildBankInfoRow(Icons.code, ifsc, theme),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => BankDetailsPage(companyId: widget.companyId)),
                    );
                    if (result == true) {
                      await _loadCompany();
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
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => BankDetailsPage(companyId: widget.companyId)),
                    );
                    if (result == true) {
                      await _loadCompany();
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

  Widget _buildDocumentsCard() {
    final regUrls = _company?.regCertificateUrls ?? [];
    final gstUrls = _company?.gstCertificateUrls ?? [];
    final idUrls = _company?.idProofUrls ?? [];

    return Column(
      children: [
        _docRow('Registration Certificates', regUrls, 'regCertificate'),
        const SizedBox(height: 8),
        _docRow('GST Certificate', gstUrls, 'gst'),
        const SizedBox(height: 8),
        _docRow('ID Proof (PAN/Aadhaar)', idUrls, 'id_proof'),
      ],
    );
  }

  Widget _docRow(String title, List<String> urls, String storageFolder) {
    final theme = Theme.of(context);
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
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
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
                  const SizedBox(height: 4),
                  Text(
                    '${urls.length} file(s)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              //icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('View'),
              onPressed: () => _openDocumentsViewer(urls.cast<String>(), title),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('Upload'),
              onPressed: _uploading ? null : () => _pickAndUploadFile(storageFolder, _firestoreFieldForFolder(storageFolder)),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            )
          ],
        ),
      ),
    );
  }

  // Map folder -> firestore field name
  String _firestoreFieldForFolder(String folder) {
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

  // Get current location and reverse geocode to address
  Future<void> _getCurrentLocation(
      TextEditingController addressController,
      TextEditingController cityController,
      TextEditingController stateController,
      ) async {
    try {
      // Check if location service is enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enable location services'), backgroundColor: Colors.red),
          );
        }
        return;
      }

      // Check location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied'), backgroundColor: Colors.red),
          );
        }
        return;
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

      if (placemarks.isNotEmpty) {
        Placemark p = placemarks[0];

        // Update controllers
        addressController.text = "${p.street}, ${p.locality}, ${p.administrativeArea}, ${p.country}";
        cityController.text = p.locality ?? '';
        stateController.text = p.administrativeArea ?? '';

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location fetched successfully'), backgroundColor: Colors.green),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get location: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // Pick and upload a logo image and update the company's 'logoUrl' field in Firestore
  Future<void> _pickAndUploadLogo() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final file = File(picked.path);

    setState(() => _uploading = true);
    try {
      final url = await FirebaseStorageService.uploadFile(
        file: file,
        userId: _company?.userId ?? widget.companyId,
        storagePath: 'logos',
      );

      if (url != null) {
        await _firestore.collection('companies_users').doc(widget.companyId).update({'logoUrl': url});
        await _loadCompany();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logo updated'), backgroundColor: Colors.green));
        }
      } else {
        throw Exception('Upload returned null url');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Logo upload failed: $e'), backgroundColor: Colors.red));
      }
    } finally {
      setState(() => _uploading = false);
    }
  }

  // Pick contact from device contacts
  Future<void> _pickContact() async {
    try {
      // Check current permission status
      PermissionStatus status = await Permission.contacts.status;

      // If permanently denied, show dialog to open settings
      if (status.isPermanentlyDenied) {
        _showPermissionDialog();
        return;
      }

      // Request permission
      if (status.isDenied) {
        status = await Permission.contacts.request();
      }

      // If still denied, show message
      if (status.isDenied || status.isPermanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Contact permission denied. Please enable in settings."),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Permission granted, proceed with contact picker
      final Contact? contact = await FlutterContacts.openExternalPick();

      if (contact != null) {
        final fullContact = await FlutterContacts.getContact(contact.id);

        if (fullContact != null && mounted) {
          // Extract contact details
          String contactName = fullContact.displayName;
          String contactPhone = '';

          if (fullContact.phones.isNotEmpty) {
            final phoneNumber = fullContact.phones.first.number
                .replaceAll(RegExp(r'[^0-9]'), '');
            if (phoneNumber.length >= 10) {
              contactPhone = phoneNumber.substring(phoneNumber.length - 10);
            }
          }

          // Validate phone number before saving
          if (contactName.isNotEmpty && contactPhone.isNotEmpty) {
            if (!_isValidPhoneNumber(contactPhone)) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Contact has invalid phone number. Please enter a valid 10-digit number.'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
              return;
            }

            try {
              await _firestore.collection('companies_users').doc(widget.companyId).update({
                'contactPersonName': contactName,
                'phone': contactPhone,
              });

              // Refresh local company data
              await _loadCompany();

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Contact selected and saved successfully'), backgroundColor: Colors.green),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to save contact: $e'), backgroundColor: Colors.red),
                );
              }
            }
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Contact must have a name and phone number'), backgroundColor: Colors.orange),
              );
            }
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to access contacts: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // Helper method to build bank info rows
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

  // Validate phone number (10 digits, Indian format)
  bool _isValidPhoneNumber(String phone) {
    // Remove all non-digit characters
    final digitsOnly = phone.replaceAll(RegExp(r'[^0-9]'), '');

    // Check if it's exactly 10 digits
    if (digitsOnly.length != 10) {
      return false;
    }

    // Check if it starts with a valid digit (6-9 for Indian mobile numbers)
    final firstDigit = int.tryParse(digitsOnly[0]);
    if (firstDigit == null || firstDigit < 6) {
      return false;
    }

    return true;
  }

  // Format date for display
  String _formatDate(DateTime date) {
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

  // Show permission dialog for contacts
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
}