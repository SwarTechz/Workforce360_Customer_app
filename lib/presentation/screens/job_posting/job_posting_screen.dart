import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'package:dropdown_search/dropdown_search.dart';

import '../../../core/constants/country_codes.dart';
import '../../../service/notification_service.dart';
import '../../../service/company_socket_service.dart';
import '../../../logic/bloc/job_posting/job_posting_cubit.dart';
import '../../../logic/bloc/job_posting/job_posting_state.dart';
import '../../../data/models/job_posting_model.dart';
import '../../../data/models/address_model.dart';
import '../../../data/models/company_profile_api_model.dart';
import '../../../data/services/api_service.dart';
import 'location_picker_screen.dart';

/// Wrapper widget that provides the JobPostingCubit
class JobPostingPage extends StatelessWidget {
  final String companyId;
  final VoidCallback? onJobPosted;
  const JobPostingPage({super.key, required this.companyId, this.onJobPosted});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => JobPostingCubit(companyId: companyId),
      child: _JobPostingPageContent(companyId: companyId, onJobPosted: onJobPosted),
    );
  }
}

/// Content widget that consumes the JobPostingCubit
class _JobPostingPageContent extends StatefulWidget {
  final String companyId;
  final VoidCallback? onJobPosted;
  const _JobPostingPageContent({required this.companyId, this.onJobPosted});

  @override
  State<_JobPostingPageContent> createState() => _JobPostingPageContentState();
}

class _JobPostingPageContentState extends State<_JobPostingPageContent> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _descController = TextEditingController();
  final _durationController = TextEditingController();
  final _addressController = TextEditingController();
  final _landmarkController = TextEditingController();
  final _wageController = TextEditingController();
  final _workersController = TextEditingController();
  final _specialInstructionsController = TextEditingController();
  final _contactNameController = TextEditingController();
  final _contactPhoneController = TextEditingController();
  final _contactEmailController = TextEditingController();
  final otherSubCategoryController = TextEditingController();
  final _toolDetailsController = TextEditingController();
  final _weeklyWageController = TextEditingController();

  final FocusNode _subCategoryFocus = FocusNode();
  final FocusNode _descriptionFocus = FocusNode();
  final FocusNode _addressFocus = FocusNode();
  final FocusNode _landmarkFocus = FocusNode();
  final FocusNode _workersFocus = FocusNode();
  final FocusNode _wageFocus = FocusNode();
  final FocusNode _contactNameFocus = FocusNode();
  final FocusNode _contactPhoneFocus = FocusNode();

  // Timing
  DateTime? _startDate;
  TimeOfDay? _startTime;
  DateTime? _endDate;
  TimeOfDay? _endTime;
  String _durationType = "hours";
  String? _shiftType;

  // Payment
  String _wageType = "Fixed (₹/day)";

  // Workforce
  List<String> availableSkills = [];
  String? _selectedExperience;

   // Job Rules
   bool _toolProvided = false;
   String _languagePreference = "Tamil";

  // Location
  LatLng? _jobLocation;
  String? _jobAddress;

  // Skill data structure (matching registration screen)
  List<Map<String, dynamic>> skillData = [];
  List<String> allSkillCategories = [];
  bool isLoadingSkills = true;
  bool skillsError = false;

  // Selected skill category and subcategories (updated for single selection)
  String? selectedSkillCategory;
  String? selectedSkillCategoryId; // Store the UUID
  String? selectedSubCategory; // Changed from List to single String
  String? selectedSubCategoryId; // Store the UUID
  String? autoDetectedIndustryType;
  int? _tier;

  // Profile data for autofill
  String? _companyProfileApiId;
  String? _profileName;
  String? _profilePhone;
  String? _profileCountryCode;
  String? _profileEmail;

  // Contact country code for job posting form
  String _selectedContactCountryCode = '+91';

  // Multiple addresses support
  List<AddressModel> _companyAddresses = [];
  AddressModel? _selectedAddress;
  bool _hasMultipleAddresses = false;

  // Location loading state
  bool _isLocatingAddress = false;
  bool _isProgressDialogShown = false;
  bool _waitingForWorker = false;  // 🔄 WebSocket-controlled waiting state
  bool get isOtherAddress => _selectedAddress == null;

  // Getters for mutual exclusion between date range and duration
  bool get _hasDateRange => _startDate != null || _startTime != null || _endDate != null || _endTime != null;
  bool get _hasDuration => _durationController.text.trim().isNotEmpty;

  // Check if date range is more than a week
  bool get _isDateRangeMoreThanWeek {
    if (_startDate != null && _endDate != null) {
      final difference = _endDate!.difference(_startDate!).inDays;
      return difference > 7;
    }
    return false;
  }

  // WebSocket subscription for real-time events
  StreamSubscription? _companySocketSub;


  int get expectedTotal {
    final wage = int.tryParse(_wageController.text) ?? 0;
    final workers = int.tryParse(_workersController.text) ?? 0;
    if (wage == 0 || workers == 0) return 0;

    double totalPerWorker = 0.0;

    // Use date range when available
    if (_startDate != null && _endDate != null) {
      final days = (_endDate!.difference(_startDate!).inDays + 1).toDouble();

      if (_wageType.contains("Fixed")) {
        // Wage is per day
        totalPerWorker = wage * days;
      } else {
        // Wage is per hour - calculate actual hours from start/end time
        if (_startTime != null && _endTime != null) {
          double totalHours = 0.0;

          // Check if it's same day or multiple days
          if (_startDate == _endDate) {
            // Same day: calculate hours between start and end time
            final startMinutes = _startTime!.hour * 60 + _startTime!.minute;
            final endMinutes = _endTime!.hour * 60 + _endTime!.minute;

            if (endMinutes >= startMinutes) {
              // Normal case: end time is after start time on same day
              totalHours = (endMinutes - startMinutes) / 60.0;
            } else {
              // End time is next day (e.g., 8 PM to 6 AM next day)
              // But this shouldn't happen since dates are selected separately
              totalHours = ((24 * 60 - startMinutes) + endMinutes) / 60.0;
            }
          } else {
            // Multiple days: calculate total hours
            final startMinutes = _startTime!.hour * 60 + _startTime!.minute;
            final endMinutes = _endTime!.hour * 60 + _endTime!.minute;

            // Hours on first day (from start time to midnight)
            final firstDayHours = (24 * 60 - startMinutes) / 60.0;

            // Hours on last day (from midnight to end time)
            final lastDayHours = endMinutes / 60.0;

            // Full days in between
            final middleDays = (days - 2).toInt();
            final middleHours = middleDays * 24.0;

            totalHours = firstDayHours + middleHours + lastDayHours;
          }

          if (totalHours > 0) {
            totalPerWorker = wage * totalHours;
          }
        }
      }
    } else if (_durationController.text.isNotEmpty) {
      final dur = double.tryParse(_durationController.text) ?? 0.0;

      if (_wageType.contains("Fixed")) {
        // Wage per day
        double days = _durationType == "days" ? dur : 0.0;
        totalPerWorker = wage * days;
      } else {
        // Wage per hour
        double hours = _durationType == "hours" ? dur : 0.0;
        totalPerWorker = wage * hours;
      }
    } else {
      // Fallback: assume one unit (1 day for Fixed wage)
      if (_wageType.contains("Fixed")) {
        totalPerWorker = wage * 1;
      }
    }

    final total = (totalPerWorker * workers).round();
    return total;
  }


  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // 🔵 Ripple animation for Uber-style searching overlay
  late AnimationController _rippleController;
  late Animation<double> _rippleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    // 🔵 Init ripple controller for searching overlay
    _rippleController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();
    _rippleAnimation = Tween<double>(begin: 0.5, end: 1.5).animate(
      CurvedAnimation(parent: _rippleController, curve: Curves.easeOut),
    );
    //_determinePosition();

    // 👂 LISTEN FOR REAL-TIME EVENTS (connects only if not already connected)
    _listenForCompanySocketEvents();

    _fetchSkillData();
    // Add listeners for all fields that affect expectedTotal
    _wageController.addListener(() {
      setState(() {});
    });
    _workersController.addListener(() {
      setState(() {});
    });
    _durationController.addListener(() {
      setState(() {});
    });
    _fetchProfileData();
    _animationController.forward();
  }

  Future<void> _fetchProfileData() async {
    try {
      final response = await CompanyApiService.getCompanyProfile();

      if (response['success'] == true) {
        final profile = CompanyProfileApiModel.fromApi(
          response['data'] as Map<String, dynamic>,
        );

        final loadedAddresses = profile.addresses
            .where((addr) => !addr.isEmpty)
            .toList();

        if (!mounted) return;

        setState(() {
          _companyProfileApiId = profile.id;
          _profileName = profile.contactPersonName;
          _profilePhone = profile.contactPhone;
          _profileCountryCode = profile.contactCountryCode;
          _profileEmail = profile.contactEmail;

          // Initialize the selected country code with the fetched one
          _selectedContactCountryCode = _profileCountryCode ?? '+91';

          _companyAddresses = loadedAddresses;
          _hasMultipleAddresses = _companyAddresses.length > 1;

          if (_profileName != null) _contactNameController.text = _profileName!;
          if (_profilePhone != null) _contactPhoneController.text = _profilePhone!;
          if (_profileEmail != null) _contactEmailController.text = _profileEmail!;

          if (_companyAddresses.isNotEmpty && !_hasMultipleAddresses) {
            _selectedAddress = _companyAddresses.first;
            _addressController.text = _formatAddress(_selectedAddress!);
            _jobAddress = _addressController.text;
            if (_selectedAddress!.lat != null && _selectedAddress!.lng != null) {
              _jobLocation = LatLng(_selectedAddress!.lat!, _selectedAddress!.lng!);
            }
          }
        });
        print('Profile data loaded: companyProfileId=${_companyProfileApiId}, Name=${_profileName}, CountryCode=${_profileCountryCode}, Phone=${_profilePhone}, Email=${_profileEmail}, Addresses count=${_companyAddresses.length}');
      } else {
        print('Failed to fetch company profile: ${response['error']}');
      }
    } catch (e) {
      print('Error fetching company profile: $e');
    }
  }

  Future<String?> _ensureCompanyProfileApiId() async {
    final cachedId = _companyProfileApiId?.trim();
    if (cachedId != null && cachedId.isNotEmpty) {
      return cachedId;
    }

    await _fetchProfileData();

    final refreshedId = _companyProfileApiId?.trim();
    if (refreshedId != null && refreshedId.isNotEmpty) {
      return refreshedId;
    }

    return null;
  }

  // Format address from AddressModel
  String _formatAddress(AddressModel address) {
    final parts = <String>[];
    if (address.address.isNotEmpty) parts.add(address.address);
    if (address.city.isNotEmpty) parts.add(address.city);
    if (address.state.isNotEmpty) parts.add(address.state);
    return parts.join(', ');
  }


  @override
  void dispose() {
    // 🔌 Do NOT disconnect WebSocket here — keep connection alive until app closes
    // Cancel socket subscription only (not the connection itself)
    _companySocketSub?.cancel();

    _animationController.dispose();
    _rippleController.dispose();
    // Clean up controllers
    _descController.dispose();
    _durationController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    _wageController.dispose();
    _workersController.dispose();
    _specialInstructionsController.dispose();
    _contactNameController.dispose();
    _contactPhoneController.dispose();
    _contactEmailController.dispose();
    _toolDetailsController.dispose();
    _subCategoryFocus.dispose();
    _descriptionFocus.dispose();
    _addressFocus.dispose();
    _landmarkFocus.dispose();
    _workersFocus.dispose();
    _wageFocus.dispose();
    _contactNameFocus.dispose();
    _contactPhoneFocus.dispose();

    super.dispose();
  }

  Future<void> _fetchSkillData() async {
    try {
      print('📋 Fetching category skills from API...');

      // STEP 1: Fetch only categories (NOT sub-categories)
      final categorySkills = await CompanyApiService.getCategorySkills();

      if (categorySkills.isEmpty) {
        print('⚠️ No category skills found');
        setState(() {
          isLoadingSkills = false;
          skillsError = true;
        });
        return;
      }

      print('✅ Found ${categorySkills.length} category skills');

      // Build skill data structure with categories only (no sub-categories yet)
      final skillDataStructure = <Map<String, dynamic>>[];
      final allSkillCategoriesList = <String>[];

      for (var categorySkill in categorySkills) {
        final categoryId = categorySkill['id'] as String?;
        final categoryName = categorySkill['name'] as String? ?? '';
        final industryTypeId = categorySkill['industry_type_id'] as String?;
        final tierValue = categorySkill['tier']; // Fetch tier from API

        if (categoryId == null) continue;

        // Store category with empty sub-categories (will fetch on demand)
        skillDataStructure.add({
          'id': categoryId,
          'name': categoryName,
          'industry_type_id': industryTypeId,
          'tier': tierValue, // Store tier from API
          'subCategories': [], // Empty initially, will fill on demand
        });

        allSkillCategoriesList.add(categoryName);
      }

      setState(() {
        this.skillData = skillDataStructure;
        this.allSkillCategories = allSkillCategoriesList;
        availableSkills = this.allSkillCategories;
        isLoadingSkills = false;
      });

      print('✅ Loaded ${allSkillCategoriesList.length} categories');
      print('   Available categories: $allSkillCategoriesList');
    } catch (e) {
      print("❌ Error fetching skill data: $e");
      setState(() => isLoadingSkills = false);
    }
  }

  /// Fetch sub-categories for a specific category (lazy loading)
  /// Called only when user selects a category
  Future<void> _fetchSubCategoriesForCategory(String categoryName) async {
    try {
      // Find the category from skillData
      final categoryIndex = skillData.indexWhere((cat) => cat['name'] == categoryName);
      if (categoryIndex == -1) {
        print('❌ Category not found: $categoryName');
        return;
      }

      final categoryId = skillData[categoryIndex]['id'] as String?;
      if (categoryId == null) {
        print('❌ Category ID is null for: $categoryName');
        return;
      }

      print('📌 Fetching sub-categories for: $categoryName (ID: $categoryId)');

      // STEP 2: Fetch sub-categories only when needed
      final subCategories = await CompanyApiService.getSubCategorySkills(categoryId);

      if (subCategories.isEmpty) {
        print('⚠️ No sub-categories returned from API for category: $categoryId');
      }

      final subCategoryList = subCategories
          .map((sub) {
            final subId = sub['id'] as String?;
            final subName = sub['name'] as String? ?? 'Unknown';

            // Validate that we have both ID and name
            if (subId == null) {
              print('⚠️ Sub-category missing ID: $subName');
            }

            return {
              'name': subName,
              'id': subId,
              'category_skill_id': sub['category_skill_id'] as String?,
              'is_active': sub['is_active'] as bool? ?? true,
              'wage': sub['wage'] as String?,
            };
          })
          .toList();

      print('✅ Found ${subCategoryList.length} sub-categories for: $categoryName');
      for (final sub in subCategoryList) {
        print('   - ${sub['name']}: ${sub['id']}');
      }

      // Update the category with fetched sub-categories
      setState(() {
        skillData[categoryIndex]['subCategories'] = subCategoryList;
      });
    } catch (e) {
      print("❌ Error fetching sub-categories: $e");
    }
  }


  // Get current location and fill address (for button)
  Future<void> _useCurrentLocation() async {
    setState(() => _isLocatingAddress = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showErrorSnackBar("Location services are disabled. Please enable them.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showErrorSnackBar("Location permission denied");
        return;
      }

      final position = await Geolocator.getCurrentPosition();

      final placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude);

      if (!mounted) return;

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        setState(() {
          _jobLocation = LatLng(position.latitude, position.longitude);
          _jobAddress = "${place.street}, ${place.locality}, ${place.administrativeArea}, ${place.country}";
          _addressController.text = _jobAddress ?? "";
          _landmarkController.text = place.subLocality ?? "";
        });
        _showSuccessSnackBar("Location fetched successfully!");
      }
    } catch (e) {
      print('Error getting location: $e');
      _showErrorSnackBar("Failed to get location: $e");
    } finally {
      if (mounted) {
        setState(() => _isLocatingAddress = false);
      }
    }
  }



  // Date and time pickers
  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart
          ? DateTime.now()
          : (_startDate ?? DateTime.now()),
      firstDate: isStart
          ? DateTime.now()
          : (_startDate ?? DateTime.now()),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      // Validate end date is not before start date
      if (!isStart && _startDate != null && picked.isBefore(_startDate!)) {
        _showErrorSnackBar("End date cannot be before start date");
        return;
      }

      setState(() {
        if (isStart) {
          _startDate = picked;
          // Reset end date and time if they're now invalid
          if (_endDate != null && _endDate!.isBefore(picked)) {
            _endDate = null;
            _endTime = null;
          }
        } else {
          _endDate = picked;
        }
      });

      // Automatically open time picker after selecting date
      await _pickTime(isStart: isStart);
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      final now = DateTime.now();
      final selectedDate = isStart ? _startDate : _endDate;

      // Check if selected date is today
      if (selectedDate != null) {
        final isToday = selectedDate.year == now.year &&
            selectedDate.month == now.month &&
            selectedDate.day == now.day;

        // Validate that time is not in the past for today's date
        if (isToday) {
          final currentMinutes = now.hour * 60 + now.minute;
          final pickedMinutes = picked.hour * 60 + picked.minute;

          if (pickedMinutes <= currentMinutes) {
            _showErrorSnackBar("Cannot select a time that has already passed");
            return;
          }
        }
      }

      // Validate end time is not before or equal to start time on the same day
      if (!isStart && _startDate != null && _endDate != null &&
          _startTime != null) {
        // Check if start and end dates are on the same day
        final isSameDay = _startDate!.year == _endDate!.year &&
            _startDate!.month == _endDate!.month &&
            _startDate!.day == _endDate!.day;

        if (isSameDay) {
          final startMinutes = _startTime!.hour * 60 + _startTime!.minute;
          final endMinutes = picked.hour * 60 + picked.minute;

          if (endMinutes <= startMinutes) {
            _showErrorSnackBar("End time must be after start time");
            return;
          }
        }
      }

      setState(() {
        if (isStart) {
          _startTime = picked;
          // Reset end time if same day and now invalid
          if (_endTime != null && _startDate != null && _endDate != null) {
            final isSameDay = _startDate!.year == _endDate!.year &&
                _startDate!.month == _endDate!.month &&
                _startDate!.day == _endDate!.day;

            if (isSameDay) {
              final startMinutes = picked.hour * 60 + picked.minute;
              final endMinutes = _endTime!.hour * 60 + _endTime!.minute;
              if (endMinutes <= startMinutes) {
                _endTime = null;
              }
            }
          }
        } else {
          _endTime = picked;
        }
      });
    }
  }

  // Location selection methods
  Future<void> _selectLocationOnMap() async {
    final LatLng? selectedLocation = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(
          initialLocation: _jobLocation ?? const LatLng(28.6139, 77.2090), // Default to Delhi
        ),
      ),
    );

    if (selectedLocation != null) {
      await _updateLocationFromLatLng(selectedLocation);
    }
  }

  Future<void> _updateLocationFromLatLng(LatLng location) async {
    try {
      final placemarks = await placemarkFromCoordinates(location.latitude, location.longitude);
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final address = "${place.name}, ${place.locality}, ${place.administrativeArea}, ${place.country}";

        setState(() {
          _jobLocation = location;
          _jobAddress = address;
          _addressController.text = address;
        });
      }
    } catch (e) {
      setState(() {
        _jobLocation = location;
        _jobAddress = "Selected Location";
        _addressController.text = "Selected Location";
      });
    }
  }

  // Post job method with loading state
  Future<void> _postJob() async {
    // First validate the form
    final isValid = _formKey.currentState?.validate() ?? false;

    if (!isValid) {
      _showErrorSnackBar("Please fill all required fields correctly");
      return;
    }

    if (_jobLocation == null) {
      // If a saved address was chosen, try to use its coordinates or geocode it
      if (_selectedAddress != null) {
        if (_selectedAddress!.lat != null && _selectedAddress!.lng != null) {
          // Use coordinates already stored with the saved address
          _jobLocation = LatLng(_selectedAddress!.lat!, _selectedAddress!.lng!);
        } else {
          // Try to geocode the saved address to obtain coordinates; if it fails, allow posting but set a fallback coordinate
          try {
            if (mounted) setState(() => _isLocatingAddress = true);
            final query = _formatAddress(_selectedAddress!);
            // locationFromAddress returns a list of Location objects (latitude, longitude)
            final locations = await locationFromAddress(query);
            if (locations.isNotEmpty) {
              final loc = locations.first;
              _jobLocation = LatLng(loc.latitude, loc.longitude);
              // Update the address controller if it was empty
              if (_addressController.text.isEmpty) {
                _addressController.text = _formatAddress(_selectedAddress!);
              }
            } else {
              // No geocoding result; set safe fallback coordinates but continue
              _jobLocation = const LatLng(0.0, 0.0);
              _showErrorSnackBar("Couldn't resolve saved address coordinates; posting without exact map coordinates.");
            }
          } catch (e) {
            print('Geocoding error for saved address: $e');
            _jobLocation = const LatLng(0.0, 0.0);
            _showErrorSnackBar("Couldn't resolve saved address coordinates; posting without exact map coordinates.");
          } finally {
            if (mounted) setState(() => _isLocatingAddress = false);
          }
        }
      } else {
        // No saved address and no job location selected on map: require selection
        _showErrorSnackBar("Please select a job location on the map");
        return;
      }
    }

    if (selectedSkillCategory == null || selectedSubCategory == null) {
      _showErrorSnackBar("Please select skill category and job title");
      return;
    }

    // Validate that either duration OR both start and end date/time are provided
    final hasStartDateInfo = _startDate != null && _startTime != null;
    final hasEndDateInfo = _endDate != null && _endTime != null;
    final hasDuration = _durationController.text.trim().isNotEmpty;

    // Only require dates if duration is not provided
    if (!hasDuration) {
      if (!hasStartDateInfo) {
        _showErrorSnackBar("Please select Start Date & Time");
        return;
      }

      if (!hasEndDateInfo) {
        _showErrorSnackBar("Please select End Date & Time");
        return;
      }
    }

    try {
      final companyProfileApiId = await _ensureCompanyProfileApiId();
      if (!mounted) return;

      if (companyProfileApiId == null) {
        _showErrorSnackBar("Unable to load company profile ID. Please try again.");
        return;
      }

      final int requiredWorkers = int.tryParse(_workersController.text) ?? 0;
      final int wageAmount = int.tryParse(_wageController.text) ?? 0;
      final int weeklyWageAmount = int.tryParse(_weeklyWageController.text) ?? 0;

      // Prepare IDs for API - use stored IDs instead of names
      final String skillCategoryIdForApi = selectedSkillCategoryId ?? '';
      final String subCategoryIdForApi = selectedSubCategory == "Others"
          ? otherSubCategoryController.text.trim()
          : (selectedSubCategoryId ?? '');

      print('📋 Preparing JobPosting with IDs:');
      print('   - skillCategoryId: $skillCategoryIdForApi');
      print('   - subCategoryId: $subCategoryIdForApi');
      print('   - industryTypeId: $autoDetectedIndustryType');
      print('   - tier: $_tier');

      // Validate that we have all required IDs
      if (skillCategoryIdForApi.isEmpty) {
        print('❌ ERROR: skillCategoryId is empty!');
        _showErrorSnackBar("Error: Skill category ID not found. Please select category again.");
        return;
      }

      if (subCategoryIdForApi.isEmpty) {
        print('❌ ERROR: subCategoryId is empty!');
        _showErrorSnackBar("Error: Sub-category ID not found. Please select job title again.");
        return;
      }

      if (autoDetectedIndustryType == null || autoDetectedIndustryType!.isEmpty) {
        print('❌ ERROR: industryTypeId is null or empty!');
        _showErrorSnackBar("Error: Industry type not found. Please select category again.");
        return;
      }

      if (_tier == null) {
        print('❌ ERROR: tier is null!');
        _showErrorSnackBar("Error: Tier value not found. Please select category again.");
        return;
      }

      print('✅ All required IDs validated successfully');

      // Create JobPosting model
      final jobPosting = JobPosting(
        skillCategory: skillCategoryIdForApi,
        subCategory: subCategoryIdForApi,
        industryType: autoDetectedIndustryType,
        tier: _tier,
        description: _descController.text,
        startDate: _startDate != null ? DateFormat("dd/MM/yyyy").format(_startDate!) : null,
        startTime: _startTime?.format(context),
        endDate: _endDate != null ? DateFormat("dd/MM/yyyy").format(_endDate!) : null,
        endTime: _endTime?.format(context),
        duration: _durationController.text.isNotEmpty ? _durationController.text : null,
        durationType: _durationType,
        shift: _shiftType,
        location: JobLocation(
          lat: _jobLocation!.latitude,
          lng: _jobLocation!.longitude,
          address: _addressController.text,
          landmark: _landmarkController.text.isNotEmpty ? _landmarkController.text : null,
        ),
        wageType: _wageType,
        wage: wageAmount,
        weeklyWage: weeklyWageAmount > 0 ? weeklyWageAmount : null,
        expectedTotal: expectedTotal,
        paymentTerms: "Job Completion",
        workers: requiredWorkers,
        experienceRequired: _selectedExperience,
        toolProvided: _toolProvided,
        toolDetails: _toolDetailsController.text.isNotEmpty ? _toolDetailsController.text : null,
        languagePreference: _languagePreference,
        specialInstructions: _specialInstructionsController.text.isNotEmpty ? _specialInstructionsController.text : null,
        contact: JobContact(
          name: _contactNameController.text,
          countryCode: _selectedContactCountryCode,
          phone: _contactPhoneController.text,
          email: _contactEmailController.text,
        ),
        createdBy: widget.companyId,
        status: "searching",
      );

      // Use the Cubit to create the job posting
      context.read<JobPostingCubit>().createJobPosting(
        jobPosting,
        companyProfileApiId: companyProfileApiId,
      );
    } catch (e) {
      _showErrorSnackBar("Error preparing job posting: $e");
    }
  }





  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }


  void _showProgressDialog(BuildContext context, JobPostingCreating state) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Circular Progress Indicator
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CircularProgressIndicator(
                    value: state.progress,
                    strokeWidth: 6,
                    backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Progress percentage
                Text(
                  "${(state.progress * 100).toStringAsFixed(0)}%",
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 16),

                // Status message
                Text(
                  state.message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                ),
                const SizedBox(height: 8),

                // Processing text
                Text(
                  "Please wait while we process your job posting...",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 👂 LISTEN FOR REAL-TIME WEBSOCKET EVENTS
  void _listenForCompanySocketEvents() {
    // Only connect if not already connected — preserve existing connection
    if (!CompanySocketService.instance.isConnected) {
      CompanySocketService.instance.connect(widget.companyId);
    } else {
      print('🟢 WebSocket already connected, reusing existing connection');
    }

    _companySocketSub =
        CompanySocketService.instance.companySocketEvents.listen((event) {
      final type = event['type'];
      print('🎯 JobPostingScreen received event: type=$type, full_event=$event');

      if (type == 'CONNECTED') {
        // Only log, no snackbar — connection may have been alive already
        print('🟢 WebSocket connected successfully');
        return;
      }

      if (type == 'WORKER_ASSIGNED') {
        final jobId = event['job_id'] as String?;
        final workerId = event['worker_id'] as String?;
        final workerName = event['worker_name'] as String?;
        final status = event['status'] as String?;

        print('🎯 Handling WORKER_ASSIGNED event');
        _onWorkerMatched(
          jobId: jobId,
          workerId: workerId,
          workerName: workerName,
          status: status,
          event: event,
        );
      }

      if (type == 'MATCH_TIMEOUT') {
        print('🎯 Handling MATCH_TIMEOUT event in listener');
        final jobId = event['job_id'] as String?;
        final status = event['status'] as String?;
        print('🎯 MATCH_TIMEOUT details - jobId: $jobId, status: $status');
        _onMatchTimeout(jobId: jobId, status: status, event: event);
      }
    });
  }

  // 🎉 HANDLE WORKER MATCHED EVENT
  void _onWorkerMatched({
    required String? jobId,
    required String? workerId,
    required String? workerName,
    required String? status,
    required Map<String, dynamic> event,
  }) {
    if (!mounted) return;

    // 🔄 Turn OFF waiting overlay
    setState(() {
      _waitingForWorker = false;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).colorScheme.surface,
                Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with success icon
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: Colors.green[700],
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Worker Assigned! 🎉",
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Details section
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // Worker Name
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.person,
                              color: Theme.of(context).colorScheme.primary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Worker Name",
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  workerName ?? 'Unknown',
                                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Worker ID (if available)
                    if (workerId != null && workerId.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.badge,
                                color: Theme.of(context).colorScheme.outline,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Worker ID",
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    workerId,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontFamily: 'monospace',
                                      color: Theme.of(context).colorScheme.outline,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (workerId != null && workerId.isNotEmpty)
                      const SizedBox(height: 12),

                    // Status
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.green.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.done_outline,
                              color: Colors.green[700],
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Status",
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  status ?? 'Assigned',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.green[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Additional info from payload (if any extra fields)
                    if (event.length > 4) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Additional Details",
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...event.entries
                                .where((e) => !['type', 'job_id', 'worker_id', 'worker_name', 'status'].contains(e.key))
                                .map((e) => Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${e.key}: ${e.value}',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                    ),
                                  ),
                                )),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Action Buttons
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          // Navigate away from job posting page
                          _clearForm();
                          widget.onJobPosted?.call();
                          Navigator.pop(context);
                        },
                        child: const Text(
                          "View Job",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ⏱️ HANDLE MATCH TIMEOUT EVENT (Worker not assigned)
  void _onMatchTimeout({
    required String? jobId,
    required String? status,
    required Map<String, dynamic> event,
  }) {
    if (!mounted) return;

    // 🔄 Turn OFF waiting overlay
    setState(() {
      _waitingForWorker = false;
    });

    print('⏱️ MATCH_TIMEOUT received:');
    print('   - jobId: $jobId');
    print('   - status: $status');
    print('   - Full event: $event');

    // Show enhanced dialog with job details
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).colorScheme.surface,
                Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with warning icon
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.schedule,
                        color: Colors.orange[700],
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "No Worker Found ⏱️",
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),

              // Details section
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Main message
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        "No workers were available at the moment. We couldn't find a match for your job request. Please try posting again or adjust your job requirements.",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Job ID (if available)
                    if (jobId != null && jobId.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.badge,
                                color: Theme.of(context).colorScheme.outline,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Job ID",
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    jobId,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontFamily: 'monospace',
                                      color: Theme.of(context).colorScheme.outline,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (jobId != null && jobId.isNotEmpty) const SizedBox(height: 12),

                    // Status
                    if (status != null && status.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.orange.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.info_outline,
                                color: Colors.orange[700],
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Status",
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    status,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Action Buttons
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.primary,
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: const Text(
                          "OK",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          // Option to retry posting
                          _clearForm();
                          // Form is ready for a new job posting
                        },
                        child: const Text(
                          "Try Again",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
          _showErrorSnackBar("Contact permission denied. Please enable in settings.");
        }
        return;
      }

      // Permission granted, proceed with contact picker
      final Contact? contact = await FlutterContacts.openExternalPick();

      if (contact != null) {
        final fullContact = await FlutterContacts.getContact(contact.id);

        if (fullContact != null && mounted) {
          setState(() {
            _contactNameController.text = fullContact.displayName;

            if (fullContact.phones.isNotEmpty) {
              final phoneNumber = fullContact.phones.first.number
                  .replaceAll(RegExp(r'[^0-9]'), '');
              if (phoneNumber.length >= 10) {
                _contactPhoneController.text = phoneNumber.substring(phoneNumber.length - 10);
              }
            }

            if (fullContact.emails.isNotEmpty) {
              _contactEmailController.text = fullContact.emails.first.address;
            }
          });

          _showSuccessSnackBar("Contact selected successfully");
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar("Failed to access contacts: $e");
      }
    }
  }

  // Show permission dialog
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

  void _clearForm() {
    setState(() {
      _descController.clear();
      _durationController.clear();
      _addressController.clear();
      _landmarkController.clear();
      _wageController.clear();
      _workersController.clear();
      _specialInstructionsController.clear();
      _contactNameController.clear();
      _contactPhoneController.clear();
      _contactEmailController.clear();
      otherSubCategoryController.clear();
      _toolDetailsController.clear();
      _weeklyWageController.clear();

      _selectedExperience = null;
      _tier = null;
      _startDate = null;
      _endDate = null;
      _startTime = null;
      _endTime = null;
      _shiftType = null;
      _toolProvided = false;
      _jobLocation = null;
      _jobAddress = null;
      skillsError = false;
    });
  }

  // Enhanced section builder with icons
  Widget _buildSection(String title, List<Widget> children, {IconData? icon}) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: Card(
        margin: const EdgeInsets.only(bottom: 20),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).colorScheme.surface,
                Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }


  Widget _buildTextField(
      String label,
      TextEditingController controller, {
        String? prefix,
        String? hint,
        TextInputType inputType = TextInputType.text,
        int maxLines = 1,
        String? Function(String?)? validator,
        IconData? prefixIcon,
        bool enabled = true,
        List<TextInputFormatter>? inputFormatters,

        // ✅ NEW
        FocusNode? focusNode,
        FocusNode? nextFocus,
        bool autofocus = false,
        bool readOnly = false,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        enabled: enabled,
        readOnly: readOnly,
        inputFormatters: inputFormatters,
        keyboardType: inputType,
        maxLines: maxLines,
        textInputAction:
        nextFocus != null ? TextInputAction.next : TextInputAction.done,

        onFieldSubmitted: (_) {
          if (nextFocus != null) {
            nextFocus.requestFocus();
          } else {
            FocusScope.of(context).unfocus();
          }
        },

        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixText: prefix,
          prefixIcon: prefixIcon != null
              ? Icon(
            prefixIcon,
            color: enabled
                ? null
                : Theme.of(context)
                .colorScheme
                .onSurface
                .withValues(alpha: 0.38),
          )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context)
                  .colorScheme
                  .outline
                  .withValues(alpha: 0.5),
            ),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context)
                  .colorScheme
                  .outline
                  .withValues(alpha: 0.2),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
          filled: true,
          fillColor: enabled
              ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.5)
              : Theme.of(context).colorScheme.surface.withValues(alpha: 0.2),
        ),

        validator: enabled ? validator : null,
      ),
    );
  }


  Widget _buildDatePicker(String label, DateTime? date, VoidCallback onTap, {bool required = false, bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        readOnly: true,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: required ? "$label *" : label,
          hintText: date == null ? "Select date" : null,
          prefixIcon: Icon(Icons.calendar_today,
              color: enabled ? null : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5)),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
          ),
          filled: true,
          fillColor: enabled
              ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.5)
              : Theme.of(context).colorScheme.surface.withValues(alpha: 0.2),
        ),
        controller: TextEditingController(
          text: date != null ? DateFormat("dd-MM-yyyy").format(date) : "",
        ),
        onTap: enabled ? onTap : null,
        validator: (!enabled) ? null : (required ? (v) => date == null ? "Required" : null : null),
      ),
    );
  }

  Widget _buildTimePicker(String label, TimeOfDay? time, VoidCallback onTap, {bool required = false, bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        readOnly: true,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: required ? "$label *" : label,
          hintText: time == null ? "Select time" : null,
          prefixIcon: Icon(Icons.access_time,
              color: enabled ? null : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5)),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
          ),
          filled: true,
          fillColor: enabled
              ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.5)
              : Theme.of(context).colorScheme.surface.withValues(alpha: 0.2),
        ),
        controller: TextEditingController(
          text: time != null ? time.format(context) : "",
        ),
        onTap: enabled ? onTap : null,
        validator: (!enabled) ? null : (required ? (v) => time == null ? "Required" : null : null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<JobPostingCubit, JobPostingState>(
      listener: (context, state) {
        if (state is JobPostingCreating) {
          // Show circular progress dialog
          if (!_isProgressDialogShown) {
            _isProgressDialogShown = true;
            _showProgressDialog(context, state);
          } else {
            // Update existing dialog with new progress
            Navigator.of(context, rootNavigator: true).pop();
            _showProgressDialog(context, state);
          }
        } else if (state is JobPostingCreated) {
          // Close progress dialog if it's shown
          if (_isProgressDialogShown) {
            Navigator.of(context, rootNavigator: true).pop();
            _isProgressDialogShown = false;
          }

          // 🔄 Show waiting overlay - WebSocket will control when to hide it
          setState(() {
            _waitingForWorker = true;
          });

          _showSuccessSnackBar("Job posted! Waiting for worker assignment...");
          NotificationService().sendNotification(
            title: "Job Posted Successfully",
            body: "Your job request for '$selectedSubCategory' has been posted. Searching for workers...",
            payload: {
              "jobId": state.jobId,
              "companyId": widget.companyId,
              "type": "job_posted",
            },
          );

          // DO NOT navigate away - let WebSocket control the next step!
        } else if (state is JobPostingError) {
          // Close progress dialog if it's shown
          if (_isProgressDialogShown) {
            Navigator.of(context, rootNavigator: true).pop();
            _isProgressDialogShown = false;
          }
          _showErrorSnackBar(state.message);
        } else if (state is JobPostingValidationError) {
          // Close progress dialog if it's shown
          if (_isProgressDialogShown) {
            Navigator.of(context, rootNavigator: true).pop();
            _isProgressDialogShown = false;
          }
          // Show validation errors
          final errorMessages = state.errors.values.join('\n');
          _showErrorSnackBar("Validation errors:\n$errorMessages");
        }
      },
      builder: (context, state) {
        final isPosting = state is JobPostingCreating;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: AppBar(
            title: const Text("Create Job Request"),
            elevation: 0,
          ),
          body: Stack(
            children: [
              // 📋 Main Form
              Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                // Show progress when creating job
                if (isPosting)
                  Column(
                    children: [
                      LinearProgressIndicator(
                        value: state.progress,
                        backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                        valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.message,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                // Form progress indicator
                LinearProgressIndicator(
                  value: _calculateProgress(),
                  backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 8),
                Text(
                  "${(_calculateProgress() * 100).round()}% of the form completed ",
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 24),

                // 1. Basic Job Info
                _buildSection("Basic Job Info", [
                  // Industry/Category Selection with Dropdown
                  if (isLoadingSkills)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else
                    DropdownSearch<String>(
                      items: allSkillCategories,
                      selectedItem: selectedSkillCategory,
                      popupProps: PopupProps.menu(
                        showSearchBox: true,
                        searchFieldProps: TextFieldProps(
                          decoration: InputDecoration(
                            labelText: "Search Industry / Category",
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      dropdownDecoratorProps: DropDownDecoratorProps(
                        dropdownSearchDecoration: InputDecoration(
                          labelText: "Category*",
                          prefixIcon: Icon(Icons.business),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surface.withAlpha(128),
                        ),
                      ),
                      onChanged: (v) {
                        setState(() {
                          selectedSkillCategory = v;
                          selectedSkillCategoryId = null;
                          selectedSubCategory = null;
                          selectedSubCategoryId = null;
                          autoDetectedIndustryType = null;
                          _tier = null;
                        });

                        if (v != null) {
                          // Find category and set default values
                          final category = skillData.firstWhere(
                            (cat) => cat['name'] == v,
                            orElse: () => {},
                          );

                          if ((category as Map).isNotEmpty) {
                            setState(() {
                              // Store the category ID (UUID)
                              selectedSkillCategoryId = category['id'] as String?;

                              // Store the industry_type_id (UUID)
                              autoDetectedIndustryType = category['industry_type_id'] as String?;

                              print('✅ Category selected: $v');
                              print('   - skillCategoryId: $selectedSkillCategoryId');
                              print('   - industryTypeId: $autoDetectedIndustryType');

                              // Extract tier from API response
                              final tierValue = category['tier'];
                              if (tierValue is String) {
                                // Extract number from "Tier 2" -> 2
                                final tierMatch = RegExp(r'\d+').firstMatch(tierValue);
                                _tier = tierMatch != null ? int.tryParse(tierMatch.group(0)!) : null;
                              } else if (tierValue is int) {
                                _tier = tierValue;
                              } else {
                                _tier = null;
                              }

                              print('   - tier: $_tier');

                              // Set wage type based on tier
                              if (_tier == 1) {
                                _wageType = "Fixed (₹/day)";
                              } else if (_tier == 2) {
                                _wageType = "Hour (₹/hour)";
                              } else {
                                _wageType = "Fixed (₹/day)";
                              }
                            });
                          }

                          // LAZY LOAD: Fetch sub-categories only when category is selected
                          _fetchSubCategoriesForCategory(v);
                        }

                        // 👇 IMPORTANT: request focus AFTER rebuild
                        Future.delayed(const Duration(milliseconds: 100), () {
                          _subCategoryFocus.requestFocus();
                        });
                      },
                      validator: (v) => v == null ? "Please select industry category" : null,
                    ),

                  const SizedBox(height: 16),

                  if (selectedSkillCategory != null) ...[
                    Builder(
                      builder: (context) {
                        // Get sub-categories for selected category
                        final selectedCategory = skillData.firstWhere(
                          (cat) => cat['name'] == selectedSkillCategory,
                          orElse: () => {},
                        );

                        final subCategoryList = selectedCategory.isNotEmpty
                            ? (selectedCategory['subCategories'] as List?)
                                ?? []
                            : [];

                        // Create a map for quick lookup: name -> id
                        final subCategoryMap = <String, String>{};
                        for (final sub in subCategoryList) {
                          final name = sub['name'].toString();
                          final id = sub['id'].toString();
                          subCategoryMap[name] = id;
                          print('   📍 Mapped sub-category: "$name" -> "$id"');
                        }

                        final subCats = subCategoryList
                            .map((e) => e['name'].toString())
                            .toList();

                        // Add "Others" option if not already present
                        if (!subCats.contains("Others")) subCats.add("Others");

                        // Show loading indicator if sub-categories are being fetched
                        final isLoadingSubCategories = selectedCategory.isNotEmpty &&
                            (selectedCategory['subCategories'] as List?)?.isEmpty == true;

                        return Column(
                          children: [
                            if (isLoadingSubCategories)
                              const Padding(
                                padding: EdgeInsets.all(8.0),
                                child: SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              )
                            else
                              DropdownButtonFormField<String>(
                                focusNode: _subCategoryFocus,
                                value: selectedSubCategory,
                                hint: const Text("Select Job Title"),
                                decoration: InputDecoration(
                                  labelText: "Job Title / Sub Category *",
                                  prefixIcon: const Icon(Icons.work),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  filled: true,
                                  fillColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                                ),
                                items: subCats
                                    .map((subCat) => DropdownMenuItem<String>(
                                      value: subCat,
                                      child: Text(subCat),
                                    ))
                                    .toList(),
                                onChanged: (v) {
                                  setState(() {
                                    selectedSubCategory = v;
                                    selectedSubCategoryId = null;

                                    print('📋 Sub-category selection changed to: $v');

                                    // Extract and store the sub-category ID if not "Others"
                                    if (v != null && v != "Others") {
                                      // Use the pre-built map for reliable lookup
                                      if (subCategoryMap.containsKey(v)) {
                                        selectedSubCategoryId = subCategoryMap[v];
                                        print('✅ Sub-category selected: $v');
                                        print('   - subCategoryId: $selectedSubCategoryId');
                                        if (selectedSubCategoryId == null || selectedSubCategoryId!.isEmpty) {
                                          print('   ⚠️ WARNING: subCategoryId is null or empty!');
                                        }
                                      } else {
                                        print('❌ Sub-category "$v" not found in map');
                                        print('   Available sub-categories: ${subCategoryMap.keys.toList()}');
                                      }

                                      // Auto-fill wage from the selected sub-category
                                      final selectedSub = subCategoryList.firstWhere(
                                        (sub) => sub['name'].toString() == v,
                                        orElse: () => <String, dynamic>{},
                                      );
                                      final wage = selectedSub['wage']?.toString();
                                      if (wage != null && wage.isNotEmpty) {
                                        _wageController.text = wage;
                                        print('💰 Auto-filled wage: $wage');
                                      } else {
                                        _wageController.clear();
                                      }
                                    } else if (v == "Others") {
                                      _wageController.clear();
                                      print('ℹ️ "Others" selected - user will enter custom subcategory');
                                    }

                                    if (v != "Others") {
                                      otherSubCategoryController.clear();
                                    }
                                  });
                                  // Move to Job Description
                                  Future.delayed(const Duration(milliseconds: 100), () {
                                    _descriptionFocus.requestFocus();
                                  });
                                },
                                validator: (v) {
                                  if (v == null) return "Please select job title";
                                  if (v == "Others" && (otherSubCategoryController.text.isEmpty)) {
                                    return "Please enter the subcategory";
                                  }
                                  return null;
                                },
                              ),
                            const SizedBox(height: 16),

                            // Show TextField if "Others" is selected
                            if (selectedSubCategory == "Others")
                              _buildTextField(
                                "Specify Other Job Title",
                                otherSubCategoryController,
                                prefixIcon: Icons.edit,
                                validator: (v) => v!.isEmpty ? "Required" : null,
                              ),
                          ],
                        );
                      },
                    ),
                  ],

                  // if (autoDetectedIndustryType != null)
                  //   _buildInfoContainer(
                  //     title: "Industry Type",
                  //     subtitle: autoDetectedIndustryType!,
                  //     icon: Icons.business,
                  //     color: Colors.blue,
                  //   ),



                  _buildTextField(
                    "Job Description (Optional)",
                    _descController,
                    focusNode: _descriptionFocus,
                    nextFocus: _addressFocus,
                    maxLines: 2,

                    prefixIcon: Icons.description,
                    hint: "Describe the job requirements and responsibilities",
                  ),
                  ], icon: Icons.info
                ),

                // 3. Location
                _buildSection("Location", [
                  // Show saved addresses if available
                  if (_hasMultipleAddresses) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'You have ${_companyAddresses.length} saved addresses',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Select from your saved addresses or enter a new location below.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Show all addresses in a compact list
                    Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child:

                      ListView.separated(
                        shrinkWrap: true,
                        physics: const ClampingScrollPhysics(),
                        itemCount: _companyAddresses.length + 1, // +1 for OTHER option
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                        ),
                        itemBuilder: (context, index) {
                          // CASE 1: Saved Addresses
                          if (index < _companyAddresses.length) {
                            final address = _companyAddresses[index];
                            final isSelected = _selectedAddress == address;

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedAddress = address;
                                  _addressController.text = _formatAddress(address);
                                  _jobAddress = _formatAddress(address);
                                  // If the saved address contains coordinates, set the job location so map selection is not required
                                  if (address.lat != null && address.lng != null) {
                                    _jobLocation = LatLng(address.lat!, address.lng!);
                                  }
                                });
                                _showSuccessSnackBar("Address selected: ${address.unitName}");
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                color: isSelected
                                    ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5)
                                    : null,
                                child: Row(
                                  children: [
                                    Icon(
                                      isSelected
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      color: isSelected
                                          ? Theme.of(context).colorScheme.primary
                                          : Theme.of(context).colorScheme.outline,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            address.unitName,
                                            style: TextStyle(
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _formatAddress(address),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.7),
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(Icons.check_circle,
                                          color: Theme.of(context).colorScheme.primary),
                                  ],
                                ),
                              ),
                            );
                          }

                          // ---------------------------------------------------------
                          // CASE 2: OTHER ADDRESS OPTION
                          // ---------------------------------------------------------
                          final bool isOtherSelected = _selectedAddress == null;

                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedAddress = null;
                                _addressController.clear();
                                _landmarkController.clear();
                                _jobAddress = null;
                                _jobLocation = null;
                              });
                              _showSuccessSnackBar("Enter your custom address");
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              color: isOtherSelected
                                  ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5)
                                  : null,
                              child: Row(
                                children: [
                                  Icon(
                                    isOtherSelected
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_unchecked,
                                    color: isOtherSelected
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context).colorScheme.outline,
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    "Other Address",
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                    ),
        if (isOtherAddress) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    Text(
                      'Enter address here:',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ), ],
                    const SizedBox(height: 8),
                  ] else if (_companyAddresses.length == 1) ...[
                    Builder(
                      builder: (context) {
                        final address = _companyAddresses[0];
                        final isSelected = _selectedAddress == address;
                        return InkWell(
                          onTap: () {
                            setState(() {
                              _selectedAddress = address;
                              _addressController.text = _formatAddress(address);
                              _jobAddress = _formatAddress(address);
                              // If the saved address contains coordinates, set the job location so map selection is not required
                              if (address.lat != null && address.lng != null) {
                                _jobLocation = LatLng(address.lat!, address.lng!);
                              }
                            });
                            _showSuccessSnackBar("Address selected: ${address.unitName}");
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            color: isSelected
                                ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5)
                                : null,
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: isSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).colorScheme.outline,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        address.unitName,
                                        style: TextStyle(
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _formatAddress(address),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: 0.7),
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(Icons.check_circle,
                                      color: Theme.of(context).colorScheme.primary),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    // Other Address Option
                    Builder(
                      builder: (context) {
                        final bool isOtherSelected = _selectedAddress == null;
                        return InkWell(
                          onTap: () {
                            setState(() {
                              _selectedAddress = null; // Clear saved address
                              _addressController.clear();
                              _jobAddress = null;
                            });
                            _showSuccessSnackBar("Enter your custom address");
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            color: isOtherSelected
                                ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5)
                                : null,
                            child: Row(
                              children: [
                                Icon(
                                  isOtherSelected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: isOtherSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).colorScheme.outline,
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  "Other Address",
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),


                  ],

                  const SizedBox(height: 16),

                  if (isOtherAddress) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: !_isLocatingAddress ? _useCurrentLocation : null,
                        icon: _isLocatingAddress
                            ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                            : const Icon(Icons.my_location),
                        label: const Text("Use My Current Location"),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _selectLocationOnMap,
                        icon: const Icon(Icons.map),
                        label: const Text("Select Location on Map"),
                      ),
                    ),
                  ],
SizedBox(height: 16),

                  if (isOtherAddress) ...[
                    _buildTextField(
                      "Work Address",
                      _addressController,
                      focusNode: _addressFocus,
                      nextFocus: _landmarkFocus,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                      prefixIcon: Icons.location_on,
                      enabled: false,
                    ),

                    _buildTextField(
                      "Nearby Landmark (Optional)",
                      _landmarkController,
                      focusNode: _landmarkFocus,
                      nextFocus: _workersFocus,
                      prefixIcon: Icons.place,
                      enabled: false,
                    ),
                  ],




                ], icon: Icons.location_on),
                // 2. Timing & Duration
                _buildSection("Timing & Duration", [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          "Start Date & Time",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (_hasDateRange)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _startDate = null;
                              _startTime = null;
                              _endDate = null;
                              _endTime = null;
                            });
                          },
                          icon: const Icon(Icons.clear, size: 18),
                          label: const Text("Clear"),
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                        child: _buildDatePicker("Start Date", _startDate,
                            _hasDuration ? () {} : () => _pickDate(isStart: true),
                            required: !_hasDuration,
                            enabled: !_hasDuration)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTimePicker("Start Time", _startTime,
                            _hasDuration ? () {} : () => _pickTime(isStart: true),
                            required: !_hasDuration,
                            enabled: !_hasDuration)),
                  ]),

                  Row(children: [
                    Expanded(
                        child: _buildDatePicker("End Date", _endDate,
                            _hasDuration ? () {} : () => _pickDate(isStart: false),
                            enabled: !_hasDuration)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildTimePicker("End Time", _endTime,
                            _hasDuration ? () {} : () => _pickTime(isStart: false),
                            enabled: !_hasDuration)),
                  ]),

                  const Divider(height: 32),

                  Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
                          size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text("OR specify duration",
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                            )),
                      ),
                      if (_hasDuration)
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _durationController.clear();
                            });
                          },
                          icon: const Icon(Icons.clear, size: 18),
                          label: const Text("Clear"),
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(children: [
                    Expanded(
                      flex: 2,
                      child: _buildTextField("Duration", _durationController,
                          inputType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          prefixIcon: Icons.timer,
                          enabled: !_hasDateRange),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: _durationType,
                        decoration: InputDecoration(
                          labelText: "Unit",
                          enabled: !_hasDateRange,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: !_hasDateRange
                              ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.5)
                              : Theme.of(context).colorScheme.surface.withValues(alpha: 0.2),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2)),
                          ),
                        ),
                        items: ["hours", "days"]
                            .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                            .toList(),
                        onChanged: _hasDateRange ? null : (v) => setState(() => _durationType = v!),
                      ),
                    ),
                  ]),

                  DropdownButtonFormField<String>(
                    value: _shiftType,
                    hint: const Text("Shift Type (Optional)"),
                    decoration: InputDecoration(
                      labelText: "Shift Type",
                      prefixIcon: const Icon(Icons.schedule),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                    ),
                    items: ["Day", "Night", "Rotational"]
                        .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setState(() => _shiftType = v),
                  ),
                ], icon: Icons.access_time),





                // 5. Workforce Requirement
                _buildSection("Workforce Requirements", [
                  _buildTextField("Number of Workers Needed", _workersController,
                      focusNode: _workersFocus,
                      nextFocus: _wageFocus,
                      inputType: TextInputType.number,
                      prefixIcon: Icons.group,
                      validator: (v) => v!.isEmpty ? "Required" : null),

                  // Experience dropdown

                  DropdownButtonFormField<String>(
                    value: _selectedExperience,
                    hint: const Text("Select Experience"),
                    decoration: InputDecoration(
                      labelText: "Experience (optional)",
                      prefixIcon: const Icon(Icons.school),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                    ),
                    items: [
                      "1+ years",
                      "2+ years",
                      "3+ years",
                      "5+ years",
                      "8+ years",
                      "10+ years",
                    ]
                        .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedExperience = v),
                  ),

                ], icon: Icons.group),
                  // 4. Payment
                _buildSection("Payment Details", [

                  _buildTextField("Wage Amount", _wageController,
                      focusNode: _wageFocus,
                      nextFocus: _contactNameFocus,
                      inputType: TextInputType.number,
                      prefixIcon: Icons.currency_rupee,
                      readOnly: true,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        if (v == null || v.isEmpty) return "Required";
                        // Only digits allowed (no commas or decimal points)
                        if (!RegExp(r'^\d+$').hasMatch(v)) return "Enter a valid integer amount";
                        return null;
                      }),

                  // Show weekly wage field if date range is more than a week
                  if (_isDateRangeMoreThanWeek) ...[
                    const SizedBox(height: 16),
                    _buildTextField("Weekly Wage (Optional)", _weeklyWageController,
                        inputType: TextInputType.number,

                        prefixIcon: Icons.calendar_view_week,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        hint: "Enter weekly wage amount"),
                  ],

                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                          Theme.of(context).colorScheme.secondary.withValues(alpha: 0.1),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calculate, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Total Amount",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                                ),
                              ),
                              Text(
                                "₹$expectedTotal",
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                ], icon: Icons.payment),


                // 7. Contact Person
                _buildSection("Contact Information", [
                  // Contact picker button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _pickContact,
                      icon: const Icon(Icons.contacts),
                      label: const Text('Pick from Contacts'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 16),


                  _buildTextField("Contact Person Name", _contactNameController,
                      focusNode: _contactNameFocus,
                      nextFocus: _contactPhoneFocus,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                      prefixIcon: Icons.person),

                  // Country Code + Phone Number Field

                  Text(
                    'Phone Number',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                      color: Theme.of(context).colorScheme.surface,
                    ),
                    child: Row(
                      children: [
                        // Country Code Dropdown
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                          ),
                          child: DropdownButton<String>(
                            value: _selectedContactCountryCode,
                            underline: const SizedBox.shrink(),
                            isDense: true,
                            isExpanded: false,
                            items: countryCodes.map((country) {
                              return DropdownMenuItem<String>(
                                value: country['code'],
                                child: Text(
                                  '${country['code']} ${country['flag']}',
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedContactCountryCode = value);
                              }
                            },
                          ),
                        ),
                        // Phone Number Input
                        Expanded(
                          child: TextField(
                            controller: _contactPhoneController,
                            focusNode: _contactPhoneFocus,
                            decoration: InputDecoration(
                              hintText: 'Enter 10-digit number',
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                              hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTextField("Email Address (Optional)", _contactEmailController,
                      inputType: TextInputType.emailAddress,
                      prefixIcon: Icons.email,
                      validator: (v) {
                        if (v == null || v.isEmpty) return null; // Optional
                        // Basic email validation
                        final emailRegex = RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$');
                        if (!emailRegex.hasMatch(v)) return "Enter a valid email";
                        return null;
                      }),
                ], icon: Icons.contact_phone),
                // 6. Job Rules / Preferences
                _buildSection("Job Rules & Preferences", [
                  Card(
                    elevation: 0,
                    color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: CheckboxListTile(
                      title: const Text("Tools Provided"),
                      subtitle: const Text("Tools will be provided by employer"),
                      secondary: const Icon(Icons.build),
                      value: _toolProvided,
                      onChanged: (v) => setState(() => _toolProvided = v!),
                    ),
                  ),
                  if (_toolProvided) const SizedBox(height: 8),
                  if (_toolProvided)
                    _buildTextField("Tool Details", _toolDetailsController,
                        hint: "Specify tools to bring or provided",
                        prefixIcon: Icons.description),



                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _languagePreference,
                    decoration: InputDecoration(
                      labelText: "Language Preference",
                      prefixIcon: const Icon(Icons.language),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.5),
                    ),
                    items: ["Tamil", "Hindi", "English", "Kannada" , "Telugu", "Any"]
                        .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setState(() => _languagePreference = v!),
                  ),
                  const SizedBox(height: 16),



                  _buildTextField("Special Instructions", _specialInstructionsController,
                      maxLines: 2,
                      hint: "Safety guidelines, specific requirements, etc.",
                      prefixIcon: Icons.notes),
                ], icon: Icons.rule),
                // Action Buttons
                const SizedBox(height: 32),

                Row(
                  children: [

                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: isPosting ? null : _postJob,
                        icon: isPosting
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                            : const Icon(Icons.send),
                        label: Text(isPosting ? "Posting..." : "Post Job Request"),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 4,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),
              ],
            ),
          ),

              // 🔄 WAITING FOR WORKER OVERLAY
              if (_waitingForWorker)
                _buildWaitingOverlay(),
            ],
          ),
        );
      },
    );
  }

  // 🔄 BUILD WAITING OVERLAY — Uber / Ola style
  Widget _buildWaitingOverlay() {
    return Stack(
      children: [
        // 🗺️ Google Map background showing job location
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _jobLocation ?? const LatLng(28.6139, 77.2090),
            zoom: 14,
          ),
          markers: _jobLocation != null
              ? {
                  Marker(
                    markerId: const MarkerId('job_location'),
                    position: _jobLocation!,
                    infoWindow: const InfoWindow(title: 'Job Location'),
                  ),
                }
              : {},
          zoomControlsEnabled: false,
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
        ),

        // 🌫️ Semi-transparent dark overlay on map
        Container(
          color: Colors.black.withValues(alpha: 0.35),
        ),

        // 🔵 Center ripple animation + text
        Align(
          alignment: const Alignment(0, -0.35),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 160,
                height: 160,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer ripple (main wave)
                    AnimatedBuilder(
                      animation: _rippleAnimation,
                      builder: (context, child) {
                        final scale = _rippleAnimation.value;
                        final opacity = (1.5 - scale).clamp(0.0, 0.3);
                        return Container(
                          width: 80 * scale,
                          height: 80 * scale,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: opacity),
                          ),
                        );
                      },
                    ),

                    // Inner ripple (offset phase for continuous effect)
                    AnimatedBuilder(
                      animation: _rippleAnimation,
                      builder: (context, child) {
                        final offsetScale =
                            ((_rippleAnimation.value - 0.5 + 1.0) % 1.0) + 0.5;
                        final opacity = (1.5 - offsetScale).clamp(0.0, 0.2);
                        return Container(
                          width: 80 * offsetScale,
                          height: 80 * offsetScale,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: opacity),
                          ),
                        );
                      },
                    ),

                    // Center icon
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      child: const Icon(
                        Icons.person_search_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Searching text pill
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Text(
                  "Searching for Workers...",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              Text(
                "Finding the best match near you",
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),

        // 📋 Bottom sheet — Uber style
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag handle
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.manage_search_rounded,
                        size: 28,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Looking for available workers",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color:
                                  Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Matching workers near job location",
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Animated linear progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.15),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  "This may take up to 60 seconds",
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.5),
                  ),
                ),

                const SizedBox(height: 16),

                // Info chips row — job type & worker count
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildInfoChip(
                      Icons.work_outline,
                      selectedSubCategory ?? selectedSkillCategory ?? "Job",
                    ),
                    const SizedBox(width: 12),
                    _buildInfoChip(
                      Icons.group_outlined,
                      "${_workersController.text.isEmpty ? '?' : _workersController.text} workers",
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Cancel button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _waitingForWorker = false;
                      });
                    },
                    icon: const Icon(Icons.close_rounded),
                    label: const Text(
                      "Cancel Request",
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.error,
                        width: 1.5,
                      ),
                      foregroundColor: Theme.of(context).colorScheme.error,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // 🏷️ Info chip helper used by the waiting overlay
  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 16, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  double _calculateProgress() {
    int completed = 0;
    int total = 7; // Total sections

    // Basic Job Info
    if (selectedSkillCategory != null && selectedSubCategory != null) completed++;

    // Timing & Duration
    if (_startDate != null && _startTime != null) completed++;

    // Location
    if (_addressController.text.isNotEmpty) completed++;

    // Payment
    if (_wageController.text.isNotEmpty) completed++;

    // Workforce
    if (_workersController.text.isNotEmpty) completed++;

    // Job Rules (always optional, so count as completed)
    completed++;

    // Contact
    if (_contactNameController.text.isNotEmpty && _contactPhoneController.text.isNotEmpty) completed++;

    return completed / total;
  }
}

