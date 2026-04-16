import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:io';

import 'package:workforce360_customer_app/presentation/screens/login/login_screen.dart';
import 'package:workforce360_customer_app/presentation/screens/registration/registration_flow_screen.dart';
import 'package:workforce360_customer_app/presentation/screens/splash/splash_screen.dart';
import 'package:workforce360_customer_app/presentation/widgets/main_navigation_screen.dart';
import 'package:workforce360_customer_app/service/notification_service.dart';
import 'config/app_theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/services/firebase_auth_service.dart';
import 'data/services/api_service.dart';
import 'logic/bloc/auth/auth_cubit.dart';
import 'logic/bloc/auth/auth_state.dart';
import 'logic/bloc/dashboard/dashboard_cubit.dart';

// Background handler
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('Background message: ${message.notification?.title}');
}

// Check internet connectivity
Future<bool> checkConnectivity() async {
  try {
    final result = await InternetAddress.lookup('google.com');
    return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
  } catch (_) {
    return false;
  }
}

// Initialize local notifications plugin
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Set background message handler
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Initialize notification service
  await NotificationService().initialize();


  //Enable Debug Provider for App Check
  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.debug,
  );

  final authService = AuthService();
  final authRepo = AuthRepository(authService);

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>(
          create: (_) {
            final cubit = AuthCubit(authRepo);
            cubit.initializeAuth();
            return cubit;
          },
        ),
        BlocProvider<DashboardCubit>(
          create: (_) => DashboardCubit(authRepo),
        ),
      ],
      child: const WorkforceApp(),
    ),
  );
}

class WorkforceApp extends StatefulWidget {
  const WorkforceApp({super.key});

  @override
  State<WorkforceApp> createState() => _WorkforceAppState();
}

class _WorkforceAppState extends State<WorkforceApp> {
  bool _isOnline = true;
  bool _isChecking = false;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Check connectivity immediately
    _checkConnectivityImmediate();
    _monitorConnectivity();
  }

  // Check connectivity immediately on app start
  Future<void> _checkConnectivityImmediate() async {
    final isOnline = await checkConnectivity();
    if (mounted) {
      setState(() {
        _isOnline = isOnline;
      });
    }
  }

  // Monitor connectivity periodically
  void _monitorConnectivity() {
    Future.delayed(const Duration(seconds: 3), () async {
      if (!mounted) return;

      final isOnline = await checkConnectivity();
      if (_isOnline != isOnline) {
        if (mounted) {
          setState(() {
            _isOnline = isOnline;
          });
        }

        if (isOnline && mounted) {
          // Internet is back - refresh auth state to trigger normal flow
          debugPrint('✅ Internet connection restored - refreshing app...');
          if (mounted) {
            setState(() {
              _isChecking = true;
            });
          }

          // Give a short delay for UI to update, then refresh auth
          await Future.delayed(const Duration(milliseconds: 500));
          if (mounted) {
            context.read<AuthCubit>().initializeAuth();
            setState(() {
              _isChecking = false;
            });
          }
        }
      }

      // Check again after 5 seconds
      _monitorConnectivity();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: "Workforce360",
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: _isOnline
          ? BlocBuilder<AuthCubit, AuthState>(
              buildWhen: (previous, current) {
                // Only rebuild if navigation state changes
                if (current is AuthLoading ||
                    current is AuthAuthenticated ||
                    current is AuthNeedsRegistration ||
                    current is AuthInitial ||
                    current is AuthUnauthenticated ||
                    current is OTPError) {
                  return true;
                }
                return false;
              },
              builder: (context, state) {
                // Show splash screen while checking initial auth state
                if (state is AuthInitial || state is AuthLoading) {
                  return const SplashScreen();
                }

                if (state is AuthAuthenticated) {
                  return MainNavigation(
                      userId: state.userId, companyId: state.companyId);
                } else if (state is AuthNeedsRegistration) {
                  return RegistrationFlowScreen(userId: state.userId);
                } else if (state is AuthUnauthenticated || state is OTPError) {
                  return const LoginScreen();
                }
                return const LoginScreen();
              },
            )
          : Scaffold(
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.wifi_off,
                      size: 100,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'You are Offline',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'Please turn on your internet connection to continue',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: Colors.grey[600]),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton.icon(
                      onPressed: _isChecking ? null : _checkConnectivityImmediate,
                      icon: _isChecking
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.refresh),
                      label: Text(_isChecking ? 'Checking...' : 'Try Again'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
