import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/bloc/auth/auth_cubit.dart';
import '../../service/notification_service.dart';
import '../screens/bank_and_wallet/bank_wallet_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/job/job_screen.dart';

import '../screens/job_posting/job_posting_screen.dart';


class MainNavigation extends StatefulWidget {
  final String userId;
  final String? companyId;
  const MainNavigation({super.key, required this.userId, this.companyId});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  int? userTier;
  String? companyId;
  bool isLoadingTier = true;
  late List<Widget> _pages;

  // Method to switch to Jobs tab when job is posted
  void _navigateToJobsTab() {
    setState(() {
      _currentIndex = 1; // Jobs tab index
    });
  }

  @override
  void initState() {
    super.initState();
    _fetchUserTier();
    _saveFCMToken();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _fetchUserTier() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(widget.userId).get();
      final tier = doc.data()?['tier'] ?? 1;
      final userCompanyId = doc.data()?['companyId'] as String?;

      // If companyId not in user doc, try to find it in companies_users collection
      String? finalCompanyId = userCompanyId;
      if (finalCompanyId == null || finalCompanyId.isEmpty) {
        final q = await FirebaseFirestore.instance
            .collection('companies_users')
            .where('userId', isEqualTo: widget.userId)
            .limit(1)
            .get();
        if (q.docs.isNotEmpty) {
          finalCompanyId = q.docs.first.id;
        }
      }


      setState(() {
        userTier = tier;
        companyId = finalCompanyId;
        isLoadingTier = false;
        _pages = [
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: HomeDashboard(userId: widget.userId, companyId: finalCompanyId ?? widget.companyId ?? ''),
          ),
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: JobsPage(companyId: finalCompanyId ?? widget.companyId ?? ''),
          ),
          // BlocProvider.value(
          //   value: context.read<AuthCubit>(),
          //   child: WorkPage(companyId: finalCompanyId ?? widget.companyId ?? ''),
          // ),

          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: JobPostingPage(
              companyId: finalCompanyId ?? widget.companyId ?? '',
              onJobPosted: _navigateToJobsTab,
            ),
          ),
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: WalletBankPage(companyId: finalCompanyId ?? widget.companyId ?? ''),
          ),

        ];
      });
    } catch (e) {
      setState(() {
        userTier = 1;
        isLoadingTier = false;
        _pages = [
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: HomeDashboard(userId: widget.userId, companyId: widget.companyId ?? ''),
          ),
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: JobsPage(companyId: widget.companyId ?? ''),
          ),
          // BlocProvider.value(
          //   value: context.read<AuthCubit>(),
          //   child: WorkPage(companyId: widget.companyId ?? ''),
          // ),

          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: JobPostingPage(
              companyId: companyId ?? '',
              onJobPosted: _navigateToJobsTab,
            ),
          ),
          BlocProvider.value(
            value: context.read<AuthCubit>(),
            child: WalletBankPage(companyId: companyId ?? ''),
          ),
        ];
      });
    }
  }

  Future<void> _saveFCMToken() async {
    try {
      await NotificationService().saveTokenToFirestore(widget.userId);
    } catch (e) {
      print('Error saving FCM token: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingTier) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
        onTap: (index) => setState(() => _currentIndex = index),
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          const BottomNavigationBarItem(icon: Icon(Icons.work), label: "Jobs"),
          const BottomNavigationBarItem(icon: Icon(Icons.add_box_outlined), label: "Post Job"),
          const BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: "Wallet"),
        ],
      ),
    );
  }
}
