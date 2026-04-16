import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  // Add navigatorKey for global navigation
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  Future<void> initialize() async {
    // Request permission for notifications
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('User granted permission');
    } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
      print('User granted provisional permission');
    } else {
      print('User declined or has not accepted permission');
    }

    // Initialize local notifications
    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings =
    InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle background messages
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);

    // Handle terminated app messages
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleBackgroundMessage(message);
      }
    });
  }

  Future<String?> getToken() async {
    return await _firebaseMessaging.getToken();
  }

  Future<void> saveTokenToFirestore(String userId) async {
    String? token = await getToken();
    if (token != null) {
      try {
        // Save to users collection (for workers)
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .update({'fcmToken': token});
        print('✅ FCM Token saved to users collection: $token');

        // Check if user is an employer and save to companies_users collection
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();

          final userTier = userDoc.data()?['tier'] as int?;
          final companyId = userDoc.data()?['companyId'] as String?;

          // If tier is 2+ (employer) or companyId exists, save to companies_users
          if ((userTier != null && userTier >= 2) || (companyId != null && companyId.isNotEmpty)) {
            final finalCompanyId = companyId ?? userId;

            await FirebaseFirestore.instance
                .collection('companies_users')
                .doc(finalCompanyId)
                .update({'fcmToken': token});
            print('✅ FCM Token saved to companies_users collection for $finalCompanyId: $token');
          } else {
            // Try to find company by userId in companies_users
            final companyQuery = await FirebaseFirestore.instance
                .collection('companies_users')
                .where('userId', isEqualTo: userId)
                .limit(1)
                .get();

            if (companyQuery.docs.isNotEmpty) {
              final company = companyQuery.docs.first;
              await company.reference.update({'fcmToken': token});
              print('✅ FCM Token saved to companies_users (found by userId): $token');
            }
          }
        } catch (e) {
          print('⚠️ Could not save FCM token to companies_users: $e');
        }
      } catch (e) {
        print('❌ Error saving FCM token: $e');
      }
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    print('Received foreground message: ${message.messageId}');
    _showLocalNotification(message);
  }

  void _handleBackgroundMessage(RemoteMessage message) {
    print('Received background message: ${message.messageId}');
    final jobId = message.data['jobId']?.toString();
    _navigateToNotification(jobId: jobId);
  }

  void _onNotificationTapped(NotificationResponse response) {
    print('Notification tapped: ${response.payload}');
    final jobId = response.payload?.toString();
    _navigateToNotification(jobId: jobId);
  }

  void _navigateToNotification({String? jobId}) {
    final navigator = NotificationService.navigatorKey.currentState;
    if (navigator == null) {
      print('Navigator not ready, cannot navigate');
      return;
    }
    navigator.pushNamed(
      '/notification',
      arguments: {'jobId': jobId},
    );
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
    AndroidNotificationDetails(
      'job_notifications',
      'Job Notifications',
      channelDescription: 'Notifications for job assignments and updates',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
    DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      message.notification?.title ?? 'Job Update',
      message.notification?.body ?? 'You have a new job notification',
      platformChannelSpecifics,
      payload: message.data['jobId'],
    );
  }

  Future<void> sendJobAssignmentNotification({
    required String userId,
    required String jobTitle,
    required String jobId,
    required String wage,
  }) async {
    try {
      // Get user's FCM token
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      final fcmToken = userDoc.data()?['fcmToken'];

      if (fcmToken != null) {
        // Send notification via Cloud Functions or your backend
        // For now, we'll create a document that triggers a cloud function
        await FirebaseFirestore.instance
            .collection('notifications_queue')
            .add({
          'userId': userId,
          'fcmToken': fcmToken,
          'title': 'New Job Assignment',
          'body': 'You have been assigned to: $jobTitle - ₹$wage',
          'data': {
            'jobId': jobId,
            'type': 'job_assignment',
          },
          'createdAt': FieldValue.serverTimestamp(),
          'processed': false,
        });

        print('Notification queued for user: $userId');
      }
    } catch (e) {
      print('Error sending notification: $e');
    }
  }

  // General notification method
  Future<void> sendNotification({
    required String title,
    required String body,
    Map<String, dynamic>? payload,
  }) async {
    try {
      // Create a local notification immediately
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
      AndroidNotificationDetails(
        'job_notifications',
        'Job Notifications',
        channelDescription: 'Notifications for job assignments and updates',
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
        icon: '@mipmap/ic_launcher',
      );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
      DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
        title,
        body,
        platformChannelSpecifics,
        payload: payload?['jobId'],
      );

      print('Local notification sent: $title');
    } catch (e) {
      print('Error sending local notification: $e');
    }
  }

  Future<void> subscribeToTopic(String topic) async {
    await _firebaseMessaging.subscribeToTopic(topic);
  }

  Future<void> unsubscribeFromTopic(String topic) async {
    await _firebaseMessaging.unsubscribeFromTopic(topic);
  }
}

// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling a background message: ${message.messageId}');
}
