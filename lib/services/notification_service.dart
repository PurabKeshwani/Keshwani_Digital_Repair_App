import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  final _firebaseMessaging = FirebaseMessaging.instance;
  final _supabase = Supabase.instance.client;
  final _localNotifications = FlutterLocalNotificationsPlugin();

  // Android Channel for Heads-Up Notifications
  final _androidChannel = const AndroidNotificationChannel(
    'high_importance_channel', // id
    'High Importance Notifications', // title
    description:
        'This channel is used for important notifications.', // description
    importance: Importance.max,
  );

  Future<String> initNotifications() async {
    print("🔔 NotificationService: Requesting permission...");

    // 1. Request Permission
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    print('🔔 User granted permission: ${settings.authorizationStatus}');

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. Initialize Local Notifications
      await _initLocalNotifications();

      // 3. Get Token
      final fcmToken = await _firebaseMessaging.getToken();
      print('🔔 FCM Token: $fcmToken');

      // 4. Save Token (if logged in)
      if (fcmToken != null) {
        final saveResult = await _saveTokenToSupabase(fcmToken);

        // 5. Listen for Foreground Messages
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final notification = message.notification;
          final android = message.notification?.android;

          // If notification exists and it's an Android device
          if (notification != null && android != null) {
            _localNotifications.show(
              notification.hashCode,
              notification.title,
              notification.body,
              NotificationDetails(
                android: AndroidNotificationDetails(
                  _androidChannel.id,
                  _androidChannel.name,
                  channelDescription: _androidChannel.description,
                  icon: '@mipmap/ic_launcher', // Use app icon
                  // IMPORTANT: These settings ensure Heads-Up Display
                  importance: Importance.max,
                  priority: Priority.high,
                  visibility: NotificationVisibility.public,
                ),
              ),
              payload: message.data.toString(),
            );
          }
        });

        _firebaseMessaging.onTokenRefresh.listen(_saveTokenToSupabase);
        return saveResult;
      } else {
        return 'Error: Failed to get FCM Token';
      }
    } else {
      print('🔔 Permission declined or not accepted.');
      return 'Permission declined';
    }
  }

  Future<void> _initLocalNotifications() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    // Create the channel on the device (Android-specific)
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);

    await _localNotifications.initialize(settings);
  }

  Future<String> _saveTokenToSupabase(String token) async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      print('🔔 Cannot save token: No user logged in.');
      return 'user_null';
    }

    try {
      print('🔔 Saving token to Supabase for user: ${user.id}');
      await _supabase.from('user_fcm_tokens').upsert({
        'user_id': user.id,
        'fcm_token': token,
        'last_updated': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id');
      print('🔔 Token saved successfully!');
      return 'Success: Token Saved';
    } catch (e) {
      print('🔔 Error saving FCM token: $e');
      return 'Error saving: $e';
    }
  }
}
