import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

import '../../../config/app_theme.dart';
import '../../../logic/bloc/auth/auth_cubit.dart';
import '../../../data/services/api_service.dart';
import '../admin/admin_dashboard_screen.dart';
import '../help_support/help_support_screen.dart';
import '../job_posting/job_posting_screen.dart';
import '../notification/notification_screen.dart';
import '../profile/profile_screen.dart';

import '../work/work_screen.dart';


class HomeDashboard extends StatefulWidget {
  final String userId;
  final String companyId;
  const HomeDashboard({super.key, required this.userId, required this.companyId});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {

  String _chartDateRangeLabel = 'This Month';

  bool _approvedBannerDismissed = false;

  // 🔧 Single future instance - initialized once in initState()
  late Future<Map<String, dynamic>?> _companyDataFuture;

  @override
  void initState() {
    super.initState();
    //_saveFCMToken();
    // 🔧 Initialize the future once - will be reused across all widgets
    _companyDataFuture = _getCompanyData();
    _loadApprovedBannerState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadApprovedBannerState() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _approvedBannerDismissed =
            prefs.getBool('approved_banner_dismissed_${widget.companyId}') ?? false;
      });
    }
  }

  Future<void> _dismissApprovedBanner() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('approved_banner_dismissed_${widget.companyId}', true);
    if (mounted) {
      setState(() => _approvedBannerDismissed = true);
    }
  }

  // Check internet connectivity
  Future<bool> _checkConnectivity() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // // Show offline message
  // void _showOfflineMessage() {
  //   if (!mounted) return;
  //   ScaffoldMessenger.of(context).showSnackBar(
  //     SnackBar(
  //       content: const Row(
  //         children: [
  //           Icon(Icons.wifi_off, color: Colors.white),
  //           SizedBox(width: 12),
  //           Expanded(child: Text('You are offline. Please turn on internet.')),
  //         ],
  //       ),
  //       backgroundColor: Colors.red[700],
  //       duration: const Duration(seconds: 4),
  //     ),
  //   );
  // }

  // Future<void> _saveFCMToken() async {
  //   try {
  //     final FirebaseMessaging messaging = FirebaseMessaging.instance;
  //
  //     // Ask permission (important for iOS, optional for Android)
  //     await messaging.requestPermission(
  //       alert: true,
  //       badge: true,
  //       sound: true,
  //     );
  //
  //     // Fetch the device FCM token
  //     final String? token = await messaging.getToken();
  //
  //     if (token != null) {
  //       // Save/update token in Firestore under 'users' collection
  //       await FirebaseFirestore.instance
  //           .collection('users')
  //           .doc(widget.userId)
  //           .update({'fcmToken': token});
  //
  //       debugPrint('✅ FCM token saved: $token');
  //     }
  //
  //     // Listen for token refresh (in case Firebase rotates it)
  //     FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
  //       await FirebaseFirestore.instance
  //           .collection('users')
  //           .doc(widget.userId)
  //           .update({'fcmToken': newToken});
  //       debugPrint('🔁 FCM token refreshed and updated.');
  //     });
  //   } catch (e) {
  //     debugPrint('⚠️ Error saving FCM token: $e');
  //   }
  // }


  // Get company data from API
  /// Returns company data from API call
  Future<Map<String, dynamic>?> _getCompanyData() async {
    try {
      final isOnline = await _checkConnectivity();
      if (!isOnline) {
        debugPrint('⚠️ Offline - cannot fetch company data');
        return null;
      }

      debugPrint('🔍 Fetching company data from API...');

      final response = await CompanyApiService.getCompanyNameAndStatus();

      if (response['success'] != true) {
        debugPrint('⚠️ Failed to fetch company data: ${response['error']}');
        return null;
      }

      final raw = response['data'] as Map<String, dynamic>?;
      if (raw == null) {
        debugPrint('⚠️ No data returned from API');
        return null;
      }

      // Normalize snake_case keys from API → camelCase
      final data = <String, dynamic>{
        'companyName': raw['company_name'] ?? raw['companyName'],
        'logoUrl': raw['logo_url'] ?? raw['logoUrl'],
        'status': raw['status'],
        'companyId': raw['companyId'] ?? raw['company_id'],
      };

      debugPrint('✅ Company data fetched: ${data['companyName']}');
      debugPrint('🎨 Logo URL: ${data['logoUrl']}');
      debugPrint('📊 Status: ${data['status']}');

      return data;
    } catch (e) {
      debugPrint('❌ Error fetching company data: $e');
      return null;
    }
  }

  /// 🔄 Refresh company data from API (called when returning from profile screen)
  void _refreshCompanyData() {
    if (mounted) {
      setState(() {
        _companyDataFuture = _getCompanyData();
      });
      debugPrint('🔄 Refreshing company data after profile update...');
    }
  }

  // void _showCompletionPrompt({
  //   required String companyName,
  // }) {
  //   showDialog(
  //     context: context,
  //     barrierDismissible: false,
  //     builder: (context) => AlertDialog(
  //       title: Row(
  //         children: [
  //           Icon(
  //             Icons.warning_amber_rounded,
  //             color: Colors.amber[700],
  //             size: 28,
  //           ),
  //           const SizedBox(width: 12),
  //           const Expanded(
  //             child: Text('Complete Your Profile'),
  //           ),
  //         ],
  //       ),
  //       content: Column(
  //         mainAxisSize: MainAxisSize.min,
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           Text(
  //             'Your company profile is incomplete. Please complete the registration to unlock all features and access full functionality.',
  //             style: TextStyle(
  //               fontSize: 14,
  //               color: Theme.of(context).textTheme.bodyMedium?.color,
  //             ),
  //           ),
  //           const SizedBox(height: 16),
  //           Container(
  //             padding: const EdgeInsets.all(12),
  //             decoration: BoxDecoration(
  //               color: Colors.blue.withValues(alpha: 0.1),
  //               borderRadius: BorderRadius.circular(8),
  //               border: Border.all(
  //                 color: Colors.blue.withValues(alpha: 0.3),
  //               ),
  //             ),
  //             child: Row(
  //               children: [
  //                 Icon(
  //                   Icons.info_outline,
  //                   color: Theme.of(context).colorScheme.primary,
  //                   size: 20,
  //                 ),
  //                 const SizedBox(width: 12),
  //                 Expanded(
  //                   child: Column(
  //                     crossAxisAlignment: CrossAxisAlignment.start,
  //                     mainAxisSize: MainAxisSize.min,
  //                     children: [
  //                       Text(
  //                         'Company',
  //                         style: TextStyle(
  //                           fontSize: 11,
  //                           fontWeight: FontWeight.w600,
  //                           color: Theme.of(context).textTheme.bodySmall?.color,
  //                         ),
  //                       ),
  //                       const SizedBox(height: 2),
  //                       Text(
  //                         companyName,
  //                         style: const TextStyle(
  //                           fontWeight: FontWeight.w700,
  //                           fontSize: 14,
  //                         ),
  //                         maxLines: 2,
  //                         overflow: TextOverflow.ellipsis,
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           ),
  //         ],
  //       ),
  //       actions: [
  //         Row(
  //             children: [
  //               TextButton(
  //                 onPressed: () => Navigator.pop(context),
  //                 child: const Text('Skip now'),
  //               ),
  //               ElevatedButton(
  //                 onPressed: () {
  //                   Navigator.pop(context);
  //                   // Navigate to profile page to complete details
  //                   Navigator.push(
  //                     context,
  //                     MaterialPageRoute(
  //                       builder: (_) => ProfilePage(companyId: widget.companyId),
  //                     ),
  //                   );
  //                 },
  //                 style: ElevatedButton.styleFrom(
  //                   backgroundColor: Theme.of(context).brightness == Brightness.light
  //                       ? Colors.amber[600]
  //                       : Colors.amber[400],
  //                   foregroundColor: Colors.black,
  //                 ),
  //                 child: const Text('Complete Profile'),
  //               ),
  //             ],
  //           ),
  //
  //       ],
  //     ),
  //   );
  // }
  //
  // // ...existing code...

  // Fetch job statistics for the overview section
  Future<Map<String, int>> _getJobStatistics() async {
    try {
      final now = DateTime.now();
      final firstDayOfMonth = DateTime(now.year, now.month, 1);

      // Query jobs created by this user (from job_posts collection)
      final jobPostsQuery = await FirebaseFirestore.instance
          .collection('job_posts')
          .where('createdBy', isEqualTo: widget.userId)
          .get();

      // Query jobs assigned to this user (from jobs collection - as a worker)
      final assignedJobsQuery = await FirebaseFirestore.instance
          .collection('jobs')
          .where('assignedWorkers', arrayContains: widget.userId)
          .get();

      int activeCount = 0;
      int ongoingCount = 0;
      int upcomingCount = 0;
      int completedThisMonth = 0;

      // Process job_posts (jobs created by this user)
      for (var doc in jobPostsQuery.docs) {
        final data = doc.data();
        final status = (data['status'] ?? '').toString().toLowerCase();

        if (status == 'active' || status == 'searching' || status == 'confirmed') {
          activeCount++;
        } else if (status == 'ongoing') {
          ongoingCount++;
        } else if (status == 'completed') {
          // Check if completed this month
          final completedAt = data['completedAt'] as Timestamp?;
          if (completedAt != null && completedAt.toDate().isAfter(firstDayOfMonth)) {
            completedThisMonth++;
          }
        }
      }

      // Process assigned jobs (jobs where user is a worker)
      for (var doc in assignedJobsQuery.docs) {
        final data = doc.data();
        final status = (data['status'] ?? '').toString().toLowerCase();

        if (status == 'active') {
          // Check if it's upcoming or current
          final scheduledStart = data['scheduledStartTime'] as Timestamp?;
          if (scheduledStart != null && scheduledStart.toDate().isAfter(now)) {
            upcomingCount++;
          } else {
            activeCount++;
          }
        } else if (status == 'ongoing') {
          ongoingCount++;
        } else if (status == 'completed') {
          // Check if completed this month
          final actualEnd = data['actualEndTime'] as Timestamp?;
          if (actualEnd != null && actualEnd.toDate().isAfter(firstDayOfMonth)) {
            completedThisMonth++;
          }
        }
      }

      return {
        'active': activeCount,
        'ongoing': ongoingCount,
        'upcoming': upcomingCount,
        'completed': completedThisMonth,
      };
    } catch (e) {
      debugPrint('Error fetching job statistics: $e');
      return {'active': 0, 'ongoing': 0, 'upcoming': 0, 'completed': 0};
    }
  }

  // Helper: KPI card with improved design
  Widget _kpiCard(String label, String value, {Color? color, IconData? icon}) {
    return Expanded(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                (color ?? AppTheme.brandYellow).withValues(alpha: 0.1),
                (color ?? AppTheme.brandYellow).withValues(alpha: 0.05),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 28, color: color ?? AppTheme.brandYellow),
                  const SizedBox(height: 8),
                ],
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: color ?? Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper: chart placeholder with improved design
  Widget _buildChartPlaceholder(String title) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.bar_chart_rounded,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Coming Soon',
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Profile completion banner — handles draft, unapproved and approved states
  Widget _buildProfileCompletionBanner(Map<String, dynamic>? companyData) {
    final status = (companyData?['status'] ?? '').toString().toLowerCase().trim();

    // ✅ Approved — show once, then never again after dismiss
    if (status == 'approved') {
      if (_approvedBannerDismissed) return const SizedBox.shrink();

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Card(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Colors.green.withValues(alpha: 0.6),
              width: 1.5,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.green.withValues(alpha: 0.12),
                  Colors.teal.withValues(alpha: 0.06),
                ],
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.verified_rounded,
                    color: Colors.green[700],
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile Approved ✓',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[800],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Your company profile has been verified and approved. You now have full access to all features.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: _dismissApprovedBanner,
                  child: Icon(
                    Icons.close,
                    size: 18,
                    color: Colors.green[700],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // ⏳ Waiting for approval — profile was submitted/updated but not yet approved
    if (status == 'unapproved' ||
        status == 'pending' ||
        status == 'under_review' ||
        status == 'submitted') {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Card(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Colors.blue.withValues(alpha: 0.6),
              width: 1.5,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.blue.withValues(alpha: 0.12),
                  Colors.indigo.withValues(alpha: 0.06),
                ],
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.hourglass_top_rounded,
                    color: Colors.blue[700],
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile Under Review',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[800],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Your profile has been submitted and is currently waiting for admin approval. We\'ll notify you once it\'s reviewed.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).textTheme.bodySmall?.color,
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

    // 📝 Draft / incomplete — show complete profile banner
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: Colors.amber.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.amber.withValues(alpha: 0.18),
                Colors.orange.withValues(alpha: 0.08),
              ],
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.amber[700],
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Complete Your Profile',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber[800],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your company profile is incomplete. Please fill in all required details to unlock full access and get approved.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfilePage(companyId: widget.companyId),
                            ),
                          ).then((_) => _refreshCompanyData());
                        },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Complete Profile'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber[700],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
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

  // Helper: quick action button with improved design
  Widget _quickAction(String label, IconData icon, VoidCallback onTap, {Color? color}) {
    return Expanded(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  (color ?? Theme.of(context).colorScheme.primary).withValues(alpha: 0.1),
                  (color ?? Theme.of(context).colorScheme.primary).withValues(alpha: 0.05),
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 32,
                  color: color ?? Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color ?? Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        title: FutureBuilder<Map<String, dynamic>?>(
          future: _companyDataFuture,
          builder: (context, snap) {
            final companyName = snap.data?['companyName'] as String? ?? 'Dashboard';
            return Text(
              companyName,

            );
          },
        ),
         actions: [
           FutureBuilder<Map<String, dynamic>?>(
             future: context.read<AuthCubit>().authRepository.getUserData(widget.userId),
             builder: (context, snapshot) {
               return Stack(
                 children: [
                   IconButton(
                     icon: const Icon(Icons.notifications_outlined),
                     onPressed: snapshot.connectionState == ConnectionState.done
                         ? () {
                       Navigator.push(
                         context,
                         MaterialPageRoute(
                           builder: (_) => NotificationsPage(userId: widget.userId, companyId: widget.companyId),
                         ),
                       );
                     }
                         : null,
                   ),
                   // Optional: Add notification badge
                   Positioned(
                     right: 8,
                     top: 8,
                     child: Container(
                       padding: const EdgeInsets.all(4),
                       decoration: BoxDecoration(
                         color: Colors.red,
                         shape: BoxShape.circle,
                       ),
                       constraints: const BoxConstraints(
                         minWidth: 8,
                         minHeight: 8,
                       ),
                     ),
                   ),
                 ],
               );
             },
           ),
           const SizedBox(width: 8),
         ],
       ),
       // 👉 Drawer Added Here
       drawer: Drawer(
         child: Column(
           children: [
             Expanded(
               child: ListView(
                 padding: EdgeInsets.zero,
                 children: [
                   FutureBuilder<Map<String, dynamic>?>(
                     future: _companyDataFuture,
                     builder: (context, snapshot) {
                       if (snapshot.connectionState == ConnectionState.waiting) {
                         return const DrawerHeader(
                           decoration: BoxDecoration(
                             gradient: LinearGradient(
                               begin: Alignment.topLeft,
                               end: Alignment.bottomRight,
                               colors: [AppTheme.brandYellow, Color(0xFFD4A942)],
                             ),
                           ),
                           child: Center(child: CircularProgressIndicator(color: Colors.white)),
                         );
                       }
                       final companyData = snapshot.data;
                       final companyName = companyData?['companyName'] as String? ?? 'Company';
                       final logoUrl = companyData?['logoUrl'] as String?;

                       return DrawerHeader(
                         decoration: BoxDecoration(
                           gradient: LinearGradient(
                             begin: Alignment.topLeft,
                             end: Alignment.bottomRight,
                             colors: [
                               Theme.of(context).colorScheme.primary,
                               Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                             ],
                           ),
                         ),
                         child: Row(
                           children: [
                             Container(
                               decoration: BoxDecoration(
                                 shape: BoxShape.circle,
                                 border: Border.all(
                                   color: Theme.of(context).colorScheme.onPrimary,
                                   width: 3,
                                 ),
                                 boxShadow: [
                                   BoxShadow(
                                     color: Colors.black.withValues(alpha: 0.2),
                                     blurRadius: 8,
                                     offset: const Offset(0, 2),
                                   ),
                                 ],
                               ),
                               child: CircleAvatar(
                                 radius: 32,
                                 backgroundColor: Theme.of(context).colorScheme.surface,
                                 backgroundImage: logoUrl != null && logoUrl.isNotEmpty
                                     ? NetworkImage(logoUrl)
                                     : null,
                                 child: logoUrl == null || logoUrl.isEmpty
                                     ? Icon(
                                   Icons.business,
                                   size: 32,
                                   color: Theme.of(context).colorScheme.primary,
                                 )
                                     : null,
                               ),
                             ),
                             const SizedBox(width: 16),
                             Expanded(
                               child: Column(
                                 mainAxisAlignment: MainAxisAlignment.center,
                                 crossAxisAlignment: CrossAxisAlignment.start,
                                 children: [
                                   Text(
                                     companyName,
                                     style: TextStyle(
                                       color: Theme.of(context).colorScheme.onPrimary,
                                       fontSize: 20,
                                       fontWeight: FontWeight.bold,
                                     ),
                                     maxLines: 2,
                                     overflow: TextOverflow.ellipsis,
                                   ),
                                   const SizedBox(height: 4),
                                   Text(
                                     "Workforce360",
                                     style: TextStyle(
                                       color: Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.9),
                                       fontSize: 14,
                                       fontWeight: FontWeight.w500,
                                     ),
                                   ),
                                 ],
                               ),
                             ),
                           ],
                         ),
                       );
                     },
                   ),
                   ListTile(
                     leading: Icon(Icons.person_outline, color: Theme.of(context).iconTheme.color),
                     title: Text("Profile", style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color)),
                     onTap: () {
                       Navigator.push(
                         context,
                         MaterialPageRoute(builder: (_) => ProfilePage(companyId: widget.companyId)),
                       ).then((_) => _refreshCompanyData());
                     },
                   ),

                    ListTile(
                      leading: Icon(Icons.support_agent, color: Theme.of(context).iconTheme.color),
                      title: Text("Help & Support", style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color)),
                      onTap: () async {
                        try {
                          // Show loading indicator
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => const Center(child: CircularProgressIndicator()),
                          );

                          // Fetch company profile from API
                          final response = await CompanyApiService.getCompanyProfile();

                          if (!mounted) return;
                          Navigator.pop(context); // Close loading dialog

                          if (response['success'] == true) {
                            final data = response['data'] as Map<String, dynamic>;
                            final companyId = data['id'] as String;
                            final companyName = data['companyName'] as String;

                            // Navigate to Help & Support with company data from API
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HelpSupportPage(
                                  companyId: companyId,
                                  companyName: companyName,
                                ),
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Failed to load company profile: ${response['error']}'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            Navigator.pop(context); // Close loading dialog if still open
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                    ),
                   ListTile(
                     leading: Icon(Icons.notifications_active, color: Theme.of(context).iconTheme.color),
                     title: Text("Notifications", style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color)),
                     onTap: () async {
                       Navigator.push(
                         context,
                         MaterialPageRoute(
                           builder: (_) => NotificationsPage(userId: widget.userId, companyId: widget.companyId),
                         ),
                       );
                     },
                   ),

                   // ListTile(
                   //   leading: Icon(Icons.admin_panel_settings, color: Theme.of(context).iconTheme.color),
                   //   title: Text("Admin Dashboard", style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color)),
                   //   onTap: () {
                   //     Navigator.pop(context); // Close drawer
                   //     Navigator.push(
                   //       context,
                   //       MaterialPageRoute(
                   //         builder: (_) => const AdminDashboardScreen(),
                   //       ),
                   //     );
                   //   },
                   // ),
                   //
                   const Divider(),

                   ListTile(
                     leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                     title: Text("Logout", style: TextStyle(color: Theme.of(context).colorScheme.error)),
                     onTap: () {
                       context.read<AuthCubit>().logout();
                     },
                   ),
                 ],
               ),
             ),
             Padding(
               padding: const EdgeInsets.symmetric(vertical: 12.0),
               child: Text(
                 "Version 1.0.0",
                 style: TextStyle(
                   color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                   fontSize: 12,
                 ),
               ),
             ),
           ],
         ),
       ),

       body: SingleChildScrollView(
         padding: const EdgeInsets.all(16),
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             // --- Firebase Token Display ---
             // FutureBuilder<String?>(
             //   future: FirebaseAuth.instance.currentUser?.getIdToken(true),
             //   builder: (context, snapshot) {
             //     if (snapshot.connectionState == ConnectionState.waiting) {
             //       return Card(
             //         elevation: 2,
             //         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
             //         child: Padding(
             //           padding: const EdgeInsets.all(12),
             //           child: Row(
             //             children: [
             //               SizedBox(
             //                 width: 16,
             //                 height: 16,
             //                 child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.primary),
             //               ),
             //               const SizedBox(width: 8),
             //               Text('Loading Firebase token...', style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color)),
             //             ],
             //           ),
             //         ),
             //       );
             //     }
             //
             //     if (snapshot.hasError || snapshot.data == null) {
             //       return Card(
             //         elevation: 2,
             //         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
             //         color: Colors.red.withValues(alpha: 0.1),
             //         child: Padding(
             //           padding: const EdgeInsets.all(12),
             //           child: Row(
             //             children: [
             //               Icon(Icons.error_outline, size: 16, color: Colors.red),
             //               const SizedBox(width: 8),
             //               Expanded(
             //                 child: Text('Firebase token unavailable', style: TextStyle(fontSize: 12, color: Colors.red)),
             //               ),
             //             ],
             //           ),
             //         ),
             //       );
             //     }
             //
             //     final token = snapshot.data!;
             //     final truncatedToken = token.length > 50 ? '${token.substring(0, 47)}...' : token;
             //
             //     return Card(
             //       elevation: 2,
             //       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
             //       child: Container(
             //         decoration: BoxDecoration(
             //           borderRadius: BorderRadius.circular(12),
             //           gradient: LinearGradient(
             //             begin: Alignment.topLeft,
             //             end: Alignment.bottomRight,
             //             colors: [
             //               Colors.blue.withValues(alpha: 0.1),
             //               Colors.purple.withValues(alpha: 0.05),
             //             ],
             //           ),
             //         ),
             //         child: Padding(
             //           padding: const EdgeInsets.all(12),
             //           child: Column(
             //             crossAxisAlignment: CrossAxisAlignment.start,
             //             children: [
             //               Row(
             //                 children: [
             //                   Icon(Icons.security, size: 16, color: Theme.of(context).colorScheme.primary),
             //                   const SizedBox(width: 8),
             //                   Text(
             //                     'Firebase Auth Token',
             //                     style: TextStyle(
             //                       fontSize: 12,
             //                       fontWeight: FontWeight.w600,
             //                       color: Theme.of(context).colorScheme.primary,
             //                     ),
             //                   ),
             //                   const Spacer(),
             //                   Tooltip(
             //                     message: 'Copy token',
             //                     child: GestureDetector(
             //                       onTap: () {
             //                         ScaffoldMessenger.of(context).clearSnackBars();
             //                         ScaffoldMessenger.of(context).showSnackBar(
             //                           SnackBar(
             //                             content: Text('Token copied to clipboard'),
             //                             backgroundColor: Colors.green,
             //                             duration: const Duration(seconds: 2),
             //                           ),
             //                         );
             //                         // Copy functionality (requires: flutter/services.dart - Clipboard)
             //                         // Clipboard.setData(ClipboardData(text: token));
             //                       },
             //                       child: Icon(Icons.content_copy, size: 14, color: Theme.of(context).colorScheme.primary),
             //                     ),
             //                   ),
             //                 ],
             //               ),
             //               const SizedBox(height: 8),
             //               Container(
             //                 width: double.infinity,
             //                 padding: const EdgeInsets.all(8),
             //                 decoration: BoxDecoration(
             //                   color: Colors.black.withValues(alpha: 0.03),
             //                   borderRadius: BorderRadius.circular(8),
             //                   border: Border.all(
             //                     color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
             //                   ),
             //                 ),
             //                 child: SelectableText(
             //                   token,
             //                   style: TextStyle(
             //                     fontSize: 11,
             //                     fontFamily: 'monospace',
             //                     color: Theme.of(context).textTheme.bodySmall?.color,
             //                     wordSpacing: 1,
             //                   ),
             //                 ),
             //               ),
             //             ],
             //           ),
             //         ),
             //       ),
             //     );
             //   },
             // ),

             //const SizedBox(height: 24),

             // --- Profile Completion Banner ---
             FutureBuilder<Map<String, dynamic>?>(
               future: _companyDataFuture,
               builder: (context, snap) {
                 if (snap.connectionState == ConnectionState.waiting) {
                   return const SizedBox.shrink();
                 }
                 return _buildProfileCompletionBanner(snap.data);
               },
             ),

             // --- Welcome Section ---
             FutureBuilder<Map<String, dynamic>?>(
               future: _companyDataFuture,
               builder: (context, snap) {
                 final companyName = snap.data?['companyName'] as String? ?? 'Company';
                 final logoUrl = snap.data?['logoUrl'] as String?;
                 return Card(
                   elevation: 2,
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                   child: Container(
                     decoration: BoxDecoration(
                       borderRadius: BorderRadius.circular(16),
                       gradient: LinearGradient(
                         begin: Alignment.topLeft,
                         end: Alignment.bottomRight,
                         colors: [
                           Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                           Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                         ],
                       ),
                     ),
                     padding: const EdgeInsets.all(16),
                     child: Row(
                       children: [
                         Container(
                           decoration: BoxDecoration(
                             shape: BoxShape.circle,
                             boxShadow: [
                               BoxShadow(
                                 color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                                 blurRadius: 8,
                                 offset: const Offset(0, 2),
                               ),
                             ],
                           ),
                           child: CircleAvatar(
                             radius: 32,
                             backgroundColor: Colors.white,
                             backgroundImage: logoUrl != null && logoUrl.isNotEmpty
                                 ? NetworkImage(logoUrl)
                                 : null,
                             child: logoUrl == null || logoUrl.isEmpty
                                 ? Icon(Icons.business, size: 32, color: Theme.of(context).colorScheme.primary)
                                 : null,
                           ),
                         ),
                         const SizedBox(width: 16),
                         Expanded(
                           child: Column(
                             crossAxisAlignment: CrossAxisAlignment.start,
                             children: [
                               Text(
                                 'Welcome Back!',
                                 style: TextStyle(
                                   fontSize: 14,
                                   color: Theme.of(context).textTheme.bodySmall?.color,
                                   fontWeight: FontWeight.w500,
                                 ),
                               ),
                               const SizedBox(height: 4),
                               Text(
                                 companyName,
                                 style: const TextStyle(
                                   fontSize: 20,
                                   fontWeight: FontWeight.bold,
                                 ),
                               ),
                             ],
                           ),
                         ),
                       ],
                     ),
                   ),
                 );
               },
             ),

             const SizedBox(height: 24),

             // Section Header: Overview
             Row(
               children: [
                 Container(
                   width: 4,
                   height: 24,
                   decoration: BoxDecoration(
                     color: Theme.of(context).colorScheme.primary,
                     borderRadius: BorderRadius.circular(2),
                   ),
                 ),
                 const SizedBox(width: 12),
                 const Text(
                   'Overview',
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     fontSize: 18,
                   ),
                 ),
               ],
             ),

             const SizedBox(height: 16),

             // Quick KPIs with real data from Firestore
             FutureBuilder<Map<String, int>>(
               future: _getJobStatistics(),
               builder: (context, snapshot) {
                 if (snapshot.connectionState == ConnectionState.waiting) {
                   return Column(
                     children: [
                       Row(children: [
                         _kpiCard('Active Jobs', '...', color: Colors.blue, icon: Icons.work_outline),
                         const SizedBox(width: 12),
                         _kpiCard('Ongoing', '...', color: Colors.orange, icon: Icons.pending_actions),
                         const SizedBox(width: 12),
                         _kpiCard('Upcoming', '...', color: Colors.teal, icon: Icons.schedule),
                       ]),
                       const SizedBox(height: 12),
                       Row(children: [
                         _kpiCard('Completed (Month)', '...', color: Colors.green, icon: Icons.check_circle_outline),
                       ]),
                     ],
                   );
                 }

                 final stats = snapshot.data ?? {'active': 0, 'ongoing': 0, 'upcoming': 0, 'completed': 0};
                 return Column(
                   children: [
                     Row(children: [
                       _kpiCard('Active Jobs', stats['active'].toString(), color: Colors.blue, icon: Icons.work_outline),
                       const SizedBox(width: 12),
                       _kpiCard('Ongoing', stats['ongoing'].toString(), color: Colors.orange, icon: Icons.pending_actions),
                       const SizedBox(width: 12),
                       _kpiCard('Upcoming', stats['upcoming'].toString(), color: Colors.teal, icon: Icons.schedule),
                     ]),
                     const SizedBox(height: 12),
                     Row(children: [
                       _kpiCard('Completed (Month)', stats['completed'].toString(), color: Colors.green, icon: Icons.check_circle_outline),
                     ]),
                   ],
                 );
               },
             ),

             const SizedBox(height: 24),

             // Section Header: Charts
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Row(
                   children: [
                     Container(
                       width: 4,
                       height: 24,
                       decoration: BoxDecoration(
                         color: Theme.of(context).colorScheme.primary,
                         borderRadius: BorderRadius.circular(2),
                       ),
                     ),
                     const SizedBox(width: 12),
                     const Text(
                       'Analytics',
                       style: TextStyle(
                         fontWeight: FontWeight.bold,
                         fontSize: 18,
                       ),
                     ),
                   ],
                 ),
                 PopupMenuButton<String>(
                   onSelected: (v) => setState(() => _chartDateRangeLabel = v),
                   itemBuilder: (_) => [
                     const PopupMenuItem(value: 'This Month', child: Text('This Month')),
                     const PopupMenuItem(value: 'Last 30 Days', child: Text('Last 30 Days')),
                     const PopupMenuItem(value: 'Last 3 Months', child: Text('Last 3 Months')),
                   ],
                   child: Container(
                     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                     decoration: BoxDecoration(
                       color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                       borderRadius: BorderRadius.circular(20),
                     ),
                     child: Row(
                       mainAxisSize: MainAxisSize.min,
                       children: [
                         Text(
                           _chartDateRangeLabel,
                           style: TextStyle(
                             fontSize: 13,
                             fontWeight: FontWeight.w500,
                             color: Theme.of(context).colorScheme.primary,
                           ),
                         ),
                         const SizedBox(width: 4),
                         Icon(
                           Icons.arrow_drop_down,
                           color: Theme.of(context).colorScheme.primary,
                           size: 20,
                         ),
                       ],
                     ),
                   ),
                 ),
               ],
             ),

             const SizedBox(height: 16),
             Row(children: [
               Expanded(child: _buildChartPlaceholder('Job Statistics by Month')),
               const SizedBox(width: 12),
               Expanded(child: _buildChartPlaceholder('Payment Trends')),
             ]),

             const SizedBox(height: 24),

             // Section Header: Quick Actions
             Row(
               children: [
                 Container(
                   width: 4,
                   height: 24,
                   decoration: BoxDecoration(
                     color: Theme.of(context).colorScheme.primary,
                     borderRadius: BorderRadius.circular(2),
                   ),
                 ),
                 const SizedBox(width: 12),
                 const Text(
                   'Quick Actions',
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     fontSize: 18,
                   ),
                 ),
               ],
             ),
             const SizedBox(height: 16),
              Row(children: [
                _quickAction('Post New Job', Icons.add_box_outlined, () async {
                  try {
                    // Show loading indicator
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => const Center(child: CircularProgressIndicator()),
                    );

                    // Fetch company profile from API
                    final response = await CompanyApiService.getCompanyProfile();

                    if (!mounted) return;
                    Navigator.pop(context); // Close loading dialog

                    if (response['success'] == true) {
                      final data = response['data'] as Map<String, dynamic>;
                      final companyId = data['id'] as String;

                      // Navigate to JobPostingPage with resolved companyId
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => JobPostingPage(companyId: companyId),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to load company profile: ${response['error']}'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      Navigator.pop(context); // Close loading dialog if still open
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                }),
                const SizedBox(width: 12),
                _quickAction('View Active Jobs', Icons.view_list_outlined, () {
                  // Navigate to Work Page to see active jobs
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => WorkPage(companyId: widget.companyId),
                    ),
                  );
                }),
                const SizedBox(width: 12),
                _quickAction('Request Help', Icons.flag_outlined, () async {
                  try {
                    // Show loading indicator
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => const Center(child: CircularProgressIndicator()),
                    );

                    // Fetch company profile from API
                    final response = await CompanyApiService.getCompanyProfile();

                    if (!mounted) return;
                    Navigator.pop(context); // Close loading dialog

                    if (response['success'] == true) {
                      final data = response['data'] as Map<String, dynamic>;
                      final companyId = data['id'] as String;
                      final companyName = data['companyName'] as String;

                      // Navigate to Help & Support with company data from API
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HelpSupportPage(
                            companyId: companyId,
                            companyName: companyName,
                          ),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to load company profile: ${response['error']}'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      Navigator.pop(context); // Close loading dialog if still open
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                }, color: Colors.redAccent),
              ]),

             const SizedBox(height: 24),

             // Section Header: Current Work
             Row(
               children: [
                 Container(
                   width: 4,
                   height: 24,
                   decoration: BoxDecoration(
                     color: Theme.of(context).colorScheme.primary,
                     borderRadius: BorderRadius.circular(2),
                   ),
                 ),
                 const SizedBox(width: 12),
                 const Text(
                   'Current Work',
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     fontSize: 18,
                   ),
                 ),
               ],
             ),
             const SizedBox(height: 16),
             StreamBuilder<QuerySnapshot>(
               stream: FirebaseFirestore.instance
                   .collection('jobs')
                   .where('assignedWorkers', arrayContains: widget.userId)
                   .where('status', whereIn: ['active', 'ongoing'])
                   .orderBy('scheduledStartTime', descending: false)
                   .limit(1)
                   .snapshots(),
               builder: (context, snapshot) {
                 if (snapshot.connectionState == ConnectionState.waiting) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Row(
                         mainAxisAlignment: MainAxisAlignment.center,
                         children: [
                           SizedBox(
                             width: 20,
                             height: 20,
                             child: CircularProgressIndicator(strokeWidth: 2),
                           ),
                           const SizedBox(width: 16),
                           const Text('Loading current work...'),
                         ],
                       ),
                     ),
                   );
                 }

                 final docs = snapshot.data?.docs ?? [];
                 if (docs.isEmpty) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Column(
                         children: [
                           Icon(
                             Icons.work_outline,
                             size: 48,
                             color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                           ),
                           const SizedBox(height: 12),
                           Text(
                             'No active work',
                             style: TextStyle(
                               color: Theme.of(context).textTheme.bodySmall?.color,
                               fontSize: 14,
                             ),
                           ),
                         ],
                       ),
                     ),
                   );
                 }

                 // Show the current job
                 final doc = docs.first;
                 final data = doc.data() as Map<String, dynamic>;
                 final jobId = doc.id;
                 final title = data['title'] ?? 'Untitled Job';
                 final location = data['location'] ?? 'No location';
                 final status = (data['status'] ?? 'active').toString().toLowerCase();
                 final companyName = data['companyName'] ?? 'Company';
                 final scheduledStart = data['scheduledStartTime'] as Timestamp?;
                 final wage = data['wage'] ?? 0.0;
                 final currency = data['currency'] ?? 'INR';

                 Color statusColor = status == 'ongoing' ? Colors.green : Colors.blue;
                 IconData statusIcon = status == 'ongoing' ? Icons.play_circle : Icons.schedule;
                 String statusText = status == 'ongoing' ? 'IN PROGRESS' : 'READY TO START';

                 return Card(
                   elevation: 2,
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                   child: InkWell(
                     onTap: () {
                       // Navigate to work screen
                       Navigator.push(
                         context,
                         MaterialPageRoute(
                           builder: (_) => WorkPage(
                             companyId: widget.companyId,
                             jobId: jobId,
                           ),
                         ),
                       );
                     },
                     borderRadius: BorderRadius.circular(16),
                     child: Container(
                       padding: const EdgeInsets.all(16),
                       decoration: BoxDecoration(
                         borderRadius: BorderRadius.circular(16),
                         gradient: LinearGradient(
                           begin: Alignment.topLeft,
                           end: Alignment.bottomRight,
                           colors: [
                             statusColor.withValues(alpha: 0.1),
                             statusColor.withValues(alpha: 0.05),
                           ],
                         ),
                       ),
                       child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           Row(
                             mainAxisAlignment: MainAxisAlignment.spaceBetween,
                             children: [
                               Container(
                                 padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                 decoration: BoxDecoration(
                                   color: statusColor,
                                   borderRadius: BorderRadius.circular(12),
                                 ),
                                 child: Row(
                                   mainAxisSize: MainAxisSize.min,
                                   children: [
                                     Icon(statusIcon, size: 14, color: Colors.white),
                                     const SizedBox(width: 4),
                                     Text(
                                       statusText,
                                       style: const TextStyle(
                                         color: Colors.white,
                                         fontWeight: FontWeight.bold,
                                         fontSize: 11,
                                       ),
                                     ),
                                   ],
                                 ),
                               ),
                               Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
                             ],
                           ),
                           const SizedBox(height: 12),
                           Text(
                             title,
                             style: const TextStyle(
                               fontSize: 18,
                               fontWeight: FontWeight.bold,
                             ),
                           ),
                           const SizedBox(height: 4),
                           Text(
                             companyName,
                             style: TextStyle(
                               fontSize: 14,
                               color: Colors.grey[600],
                             ),
                           ),
                           const SizedBox(height: 8),
                           Row(
                             children: [
                               Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
                               const SizedBox(width: 4),
                               Expanded(
                                 child: Text(
                                   location,
                                   style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                                   overflow: TextOverflow.ellipsis,
                                 ),
                               ),
                             ],
                           ),
                           if (scheduledStart != null) ...[
                             const SizedBox(height: 6),
                             Row(
                               children: [
                                 Icon(Icons.access_time, size: 16, color: Colors.grey[600]),
                                 const SizedBox(width: 4),
                                 Text(
                                   DateFormat('MMM dd, yyyy - hh:mm a').format(scheduledStart.toDate()),
                                   style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                                 ),
                               ],
                             ),
                           ],
                           const SizedBox(height: 8),
                           Row(
                             children: [
                               Icon(Icons.payments, size: 16, color: Theme.of(context).colorScheme.primary),
                               const SizedBox(width: 4),
                               Text(
                                 '${currency == 'INR' ? '₹' : '\$'}${wage.toString()}',
                                 style: TextStyle(
                                   fontSize: 15,
                                   fontWeight: FontWeight.bold,
                                   color: Theme.of(context).colorScheme.primary,
                                 ),
                               ),
                             ],
                           ),
                         ],
                       ),
                     ),
                   ),
                 );
               },
             ),

             const SizedBox(height: 24),

             // Section Header: Recent Job Posts
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Row(
                   children: [
                     Container(
                       width: 4,
                       height: 24,
                       decoration: BoxDecoration(
                         color: Theme.of(context).colorScheme.primary,
                         borderRadius: BorderRadius.circular(2),
                       ),
                     ),
                     const SizedBox(width: 12),
                     const Text(
                       'Recent Job Posts',
                       style: TextStyle(
                         fontWeight: FontWeight.bold,
                         fontSize: 18,
                       ),
                     ),
                   ],
                 ),
                 TextButton.icon(
                   onPressed: () {
                     // TODO: Navigate to Jobs screen/tab
                     ScaffoldMessenger.of(context).showSnackBar(
                       const SnackBar(content: Text('View All Jobs (Coming Soon)')),
                     );
                   },
                   icon: const Icon(Icons.arrow_forward, size: 16),
                   label: const Text('View All'),
                 ),
               ],
             ),
             const SizedBox(height: 16),
             FutureBuilder<QuerySnapshot>(
               future: FirebaseFirestore.instance
                   .collection('job_posts')
                   .where('createdBy', isEqualTo: widget.userId)
                   .orderBy('createdAt', descending: true)
                   .limit(3)
                   .get(),
               builder: (context, snapshot) {
                 if (snapshot.connectionState == ConnectionState.waiting) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Row(
                         mainAxisAlignment: MainAxisAlignment.center,
                         children: [
                           SizedBox(
                             width: 20,
                             height: 20,
                             child: CircularProgressIndicator(strokeWidth: 2),
                           ),
                           const SizedBox(width: 16),
                           const Text('Loading job posts...'),
                         ],
                       ),
                     ),
                   );
                 }

                 final docs = snapshot.data?.docs ?? [];
                 if (docs.isEmpty) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Column(
                         children: [
                           Icon(
                             Icons.post_add,
                             size: 48,
                             color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                           ),
                           const SizedBox(height: 12),
                           Text(
                             'No job posts yet',
                             style: TextStyle(
                               color: Theme.of(context).textTheme.bodySmall?.color,
                               fontSize: 14,
                             ),
                           ),
                         ],
                       ),
                     ),
                   );
                 }

                 return Card(
                   elevation: 2,
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                   child: Column(
                     children: [
                       for (var i = 0; i < docs.length; i++)
                         (() {
                           final data = docs[i].data() as Map<String, dynamic>;
                           final jobId = docs[i].id;
                           final title = data['title'] ?? data['subCategory'] ?? 'Untitled Job';
                           final status = (data['status'] ?? 'searching').toString().toLowerCase();
                           final wage = data['wage'] ?? 0;
                           final startTimestamp = data['startTimestamp'] as Timestamp? ?? data['startAt'] as Timestamp?;
                           final workerName = data['workerName'] as String?;

                           Color statusColor;
                           String statusLabel;
                           switch (status) {
                             case 'confirmed':
                             case 'active':
                               statusColor = Colors.blue;
                               statusLabel = 'Active';
                               break;
                             case 'ongoing':
                               statusColor = Colors.green;
                               statusLabel = 'Ongoing';
                               break;
                             case 'completed':
                               statusColor = Colors.grey;
                               statusLabel = 'Completed';
                               break;
                             case 'cancelled':
                               statusColor = Colors.red;
                               statusLabel = 'Cancelled';
                               break;
                             default:
                               statusColor = Colors.orange;
                               statusLabel = 'Searching';
                           }

                           return Column(
                             children: [
                               ListTile(
                                 contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                 title: Text(
                                   title,
                                   style: const TextStyle(
                                     fontWeight: FontWeight.w600,
                                     fontSize: 15,
                                   ),
                                 ),
                                 subtitle: Column(
                                   crossAxisAlignment: CrossAxisAlignment.start,
                                   children: [
                                     const SizedBox(height: 4),
                                     if (startTimestamp != null)
                                       Text(
                                         DateFormat('MMM dd, yyyy').format(startTimestamp.toDate()),
                                         style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                       ),
                                     if (workerName != null && workerName.isNotEmpty) ...[
                                       const SizedBox(height: 2),
                                       Text(
                                         'Worker: $workerName',
                                         style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                       ),
                                     ],
                                     const SizedBox(height: 4),
                                     Row(
                                       children: [
                                         Container(
                                           padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                           decoration: BoxDecoration(
                                             color: statusColor.withValues(alpha: 0.2),
                                             borderRadius: BorderRadius.circular(8),
                                           ),
                                           child: Text(
                                             statusLabel,
                                             style: TextStyle(
                                               fontSize: 11,
                                               fontWeight: FontWeight.bold,
                                               color: statusColor,
                                             ),
                                           ),
                                         ),
                                         const SizedBox(width: 8),
                                         Text(
                                           '₹$wage',
                                           style: TextStyle(
                                             fontSize: 13,
                                             fontWeight: FontWeight.bold,
                                             color: Theme.of(context).colorScheme.primary,
                                           ),
                                         ),
                                       ],
                                     ),
                                   ],
                                 ),
                                 trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
                                 onTap: () {
                                   // Navigate to work screen
                                   Navigator.push(
                                     context,
                                     MaterialPageRoute(
                                       builder: (_) => WorkPage(
                                         companyId: widget.companyId,
                                         jobId: jobId,
                                       ),
                                     ),
                                   );
                                 },
                               ),
                               if (i < docs.length - 1) const Divider(height: 1),
                             ],
                           );
                         })(),
                     ],
                   ),
                 );
               },
             ),

             const SizedBox(height: 24),

             // Section Header: Active Jobs
             StreamBuilder<QuerySnapshot>(
               stream: FirebaseFirestore.instance
                   .collection('job_details')
                   .where('assignedWorkerIds', arrayContains: widget.userId)
                   .where('status', whereIn: ['approved', 'assigned'])
                   .snapshots(),
               builder: (headerContext, headerSnapshot) {
                 final totalCount = headerSnapshot.data?.docs.length ?? 0;

                 return Row(
                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                   children: [
                     Row(
                       children: [
                         Container(
                           width: 4,
                           height: 24,
                           decoration: BoxDecoration(
                             color: Theme.of(context).colorScheme.primary,
                             borderRadius: BorderRadius.circular(2),
                           ),
                         ),
                         const SizedBox(width: 12),
                         const Text(
                           'Active Jobs',
                           style: TextStyle(
                             fontWeight: FontWeight.bold,
                             fontSize: 18,
                           ),
                         ),
                         if (totalCount > 0) ...[
                           const SizedBox(width: 8),
                           Container(
                             padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                             decoration: BoxDecoration(
                               color: Colors.blue,
                               borderRadius: BorderRadius.circular(12),
                             ),
                             child: Text(
                               '$totalCount',
                               style: const TextStyle(
                                 color: Colors.white,
                                 fontSize: 12,
                                 fontWeight: FontWeight.bold,
                               ),
                             ),
                           ),
                         ],
                       ],
                     ),
                     TextButton.icon(
                       onPressed: () {
                         Navigator.push(
                           context,
                           MaterialPageRoute(
                             builder: (_) => WorkPage(companyId: widget.companyId),
                           ),
                         );
                       },
                       icon: const Icon(Icons.arrow_forward, size: 16),
                       label: const Text('View All'),
                     ),
                   ],
                 );
               },
             ),
             const SizedBox(height: 16),
             StreamBuilder<QuerySnapshot>(
               stream: FirebaseFirestore.instance
                   .collection('job_details')
                   .where('assignedWorkerIds', arrayContains: widget.userId)
                   .where('status', whereIn: ['approved', 'assigned'])
                   .snapshots(),
               builder: (context, snapshot) {
                 if (snapshot.connectionState == ConnectionState.waiting) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Row(
                         mainAxisAlignment: MainAxisAlignment.center,
                         children: [
                           SizedBox(
                             width: 20,
                             height: 20,
                             child: CircularProgressIndicator(strokeWidth: 2),
                           ),
                           const SizedBox(width: 16),
                           const Text('Loading active jobs...'),
                         ],
                       ),
                     ),
                   );
                 }

                 var docs = snapshot.data?.docs ?? [];

                 debugPrint('🔍 Active Jobs Query Results from job_details: ${docs.length} jobs found for user ${widget.userId}');
                 if (docs.isNotEmpty) {
                   debugPrint('📋 Sample job statuses: ${docs.take(3).map((d) => (d.data() as Map)['status']).join(', ')}');
                 }

                 // Sort by startDate/startTime and limit to 5
                 docs = docs.toList()
                   ..sort((a, b) {
                     final aData = a.data() as Map<String, dynamic>;
                     final bData = b.data() as Map<String, dynamic>;

                     // Try to parse date and time from job_details format
                     final aDate = aData['startDate'] as String?;
                     final aTime = aData['startTime'] as String?;
                     final bDate = bData['startDate'] as String?;
                     final bTime = bData['startTime'] as String?;

                     DateTime? aDateTime;
                     DateTime? bDateTime;

                     if (aDate != null && aTime != null) {
                       try {
                         aDateTime = DateFormat('dd/MM/yyyy h:mm a').parse('$aDate $aTime');
                       } catch (_) {}
                     }

                     if (bDate != null && bTime != null) {
                       try {
                         bDateTime = DateFormat('dd/MM/yyyy h:mm a').parse('$bDate $bTime');
                       } catch (_) {}
                     }

                     if (aDateTime == null && bDateTime == null) return 0;
                     if (aDateTime == null) return 1;
                     if (bDateTime == null) return -1;

                     return aDateTime.compareTo(bDateTime);
                   });

                 // Limit to 5 jobs
                 if (docs.length > 5) {
                   docs = docs.sublist(0, 5);
                 }

                 if (docs.isEmpty) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Column(
                         children: [
                           Icon(
                             Icons.work_off_outlined,
                             size: 48,
                             color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                           ),
                           const SizedBox(height: 12),
                           Text(
                             'No active jobs assigned',
                             style: TextStyle(
                               color: Theme.of(context).textTheme.bodySmall?.color,
                               fontSize: 14,
                             ),
                           ),
                         ],
                       ),
                     ),
                   );
                 }

                 return Card(
                   elevation: 2,
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                   child: Column(
                     children: [
                       for (var i = 0; i < docs.length; i++)
                         (() {
                           final data = docs[i].data() as Map<String, dynamic>;
                           final jobId = docs[i].id;

                           // job_details uses subCategory for title
                           final title = data['subCategory'] ?? data['skillCategory'] ?? 'Untitled Job';

                           // location is a map with address field
                           final locationData = data['location'];
                           String location = 'No location';
                           if (locationData is Map) {
                             location = locationData['address'] ?? locationData['city'] ?? 'No location';
                           } else if (locationData is String) {
                             location = locationData;
                           }

                           final status = (data['status'] ?? 'approved').toString().toLowerCase();

                           // Get employer/company name from employerId
                           final employerId = data['employerId'] ?? '';
                           final companyName = employerId.isNotEmpty ? employerId : 'Company';

                           // Parse startDate and startTime
                           final startDate = data['startDate'] as String?;
                           final startTime = data['startTime'] as String?;
                           DateTime? scheduledStart;
                           if (startDate != null && startTime != null) {
                             try {
                               scheduledStart = DateFormat('dd/MM/yyyy h:mm a').parse('$startDate $startTime');
                             } catch (_) {}
                           }

                           final wage = data['wage'] ?? 0.0;
                           final wageType = data['wageType'] ?? 'hourly';

                           Color statusColor = status == 'assigned' ? Colors.blue : Colors.green;
                           String statusLabel = status == 'assigned' ? 'Assigned' : 'Approved';

                           return Column(
                             children: [
                               ListTile(
                                 contentPadding: const EdgeInsets.all(16),
                                 title: Text(
                                   title,
                                   style: const TextStyle(
                                     fontWeight: FontWeight.w600,
                                     fontSize: 15,
                                   ),
                                 ),
                                 subtitle: Column(
                                   crossAxisAlignment: CrossAxisAlignment.start,
                                   children: [
                                     const SizedBox(height: 6),
                                     Text(
                                       companyName,
                                       style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                                     ),
                                     const SizedBox(height: 4),
                                     Row(
                                       children: [
                                         Icon(Icons.location_on, size: 14, color: Colors.grey[600]),
                                         const SizedBox(width: 4),
                                         Expanded(
                                           child: Text(
                                             location,
                                             style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                             overflow: TextOverflow.ellipsis,
                                           ),
                                         ),
                                       ],
                                     ),
                                     if (scheduledStart != null) ...[
                                       const SizedBox(height: 4),
                                       Row(
                                         children: [
                                           Icon(Icons.access_time, size: 14, color: Colors.grey[600]),
                                           const SizedBox(width: 4),
                                           Text(
                                             DateFormat('MMM dd, hh:mm a').format(scheduledStart),
                                             style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                           ),
                                         ],
                                       ),
                                     ],
                                     const SizedBox(height: 8),
                                     Row(
                                       children: [
                                         Container(
                                           padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                           decoration: BoxDecoration(
                                             color: statusColor.withValues(alpha: 0.2),
                                             borderRadius: BorderRadius.circular(8),
                                           ),
                                           child: Text(
                                             statusLabel,
                                             style: TextStyle(
                                               fontSize: 11,
                                               fontWeight: FontWeight.bold,
                                               color: statusColor,
                                             ),
                                           ),
                                         ),
                                         const SizedBox(width: 12),
                                         Icon(Icons.payments, size: 14, color: Theme.of(context).colorScheme.primary),
                                         const SizedBox(width: 4),
                                         Text(
                                           '₹$wage/${wageType}',
                                           style: TextStyle(
                                             fontSize: 13,
                                             fontWeight: FontWeight.bold,
                                             color: Theme.of(context).colorScheme.primary,
                                           ),
                                         ),
                                       ],
                                     ),
                                   ],
                                 ),
                                 trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
                                 onTap: () {
                                   // Navigate to work screen
                                   Navigator.push(
                                     context,
                                     MaterialPageRoute(
                                       builder: (_) => WorkPage(
                                         companyId: widget.companyId,
                                         jobId: jobId,
                                       ),
                                     ),
                                   );
                                 },
                               ),
                               if (i < docs.length - 1) const Divider(height: 1),
                             ],
                           );
                         })(),
                     ],
                   ),
                 );
               },
             ),

             const SizedBox(height: 24),

             // Section Header: Recent Notifications
             Row(
               children: [
                 Container(
                   width: 4,
                   height: 24,
                   decoration: BoxDecoration(
                     color: Theme.of(context).colorScheme.primary,
                     borderRadius: BorderRadius.circular(2),
                   ),
                 ),
                 const SizedBox(width: 12),
                 const Text(
                   'Recent Notifications',
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     fontSize: 18,
                   ),
                 ),
               ],
             ),
             const SizedBox(height: 16),
             FutureBuilder<QuerySnapshot>(
               future: FirebaseFirestore.instance
                   .collection('notifications')
                   .where('userId', isEqualTo: widget.userId)
                   .orderBy('timestamp', descending: true)
                   .limit(3)
                   .get(),
               builder: (context, snapshot) {
                 if (snapshot.connectionState == ConnectionState.waiting) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Row(
                         mainAxisAlignment: MainAxisAlignment.center,
                         children: [
                           SizedBox(
                             width: 20,
                             height: 20,
                             child: CircularProgressIndicator(strokeWidth: 2),
                           ),
                           const SizedBox(width: 16),
                           const Text('Loading notifications...'),
                         ],
                       ),
                     ),
                   );
                 }
                 final docs = snapshot.data?.docs ?? [];
                 if (docs.isEmpty) {
                   return Card(
                     elevation: 2,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                     child: Padding(
                       padding: const EdgeInsets.all(24),
                       child: Column(
                         children: [
                           Icon(
                             Icons.notifications_off_outlined,
                             size: 48,
                             color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                           ),
                           const SizedBox(height: 12),
                           Text(
                             'No recent notifications',
                             style: TextStyle(
                               color: Theme.of(context).textTheme.bodySmall?.color,
                               fontSize: 14,
                             ),
                           ),
                         ],
                       ),
                     ),
                   );
                 }
                 return Card(
                   elevation: 2,
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                   child: Column(
                     children: [
                       for (final d in docs)
                         (() {
                           final item = d.data() as Map<String, dynamic>;
                           final isRead = item['isRead'] == true;
                           return ListTile(
                             dense: true,
                             leading: Container(
                               padding: const EdgeInsets.all(8),
                               decoration: BoxDecoration(
                                 color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                 shape: BoxShape.circle,
                               ),
                               child: Icon(
                                 Icons.notifications,
                                 color: Theme.of(context).colorScheme.primary,
                                 size: 20,
                               ),
                             ),
                             title: Text(
                               item['title']?.toString() ?? item['message']?.toString() ?? 'Notification',
                               style: TextStyle(
                                 fontWeight: isRead ? FontWeight.normal : FontWeight.w600,
                               ),
                             ),
                             subtitle: item['message'] != null
                                 ? Text(
                                     item['message'].toString(),
                                     maxLines: 2,
                                     overflow: TextOverflow.ellipsis,
                                   )
                                 : null,
                             trailing: !isRead
                                 ? Container(
                                     width: 8,
                                     height: 8,
                                     decoration: BoxDecoration(
                                       color: Theme.of(context).colorScheme.primary,
                                       shape: BoxShape.circle,
                                     ),
                                   )
                                 : null,
                             onTap: () => Navigator.push(
                               context,
                               MaterialPageRoute(
                                 builder: (_) => NotificationsPage(userId: widget.userId, companyId: widget.companyId),
                               ),
                             ),
                           );
                         })(),
                       const Divider(height: 1),
                       Padding(
                         padding: const EdgeInsets.symmetric(vertical: 8),
                         child: TextButton.icon(
                           onPressed: () => Navigator.push(
                             context,
                             MaterialPageRoute(
                               builder: (_) => NotificationsPage(userId: widget.userId,companyId: widget.companyId),
                             ),
                           ),
                           icon: const Icon(Icons.view_list_outlined, size: 18),
                           label: const Text('View All Notifications'),
                         ),
                       ),
                     ],
                   ),
                 );
               },
             ),

             const SizedBox(height: 24),
           ],
         ),
       ),
    );
  }
}

