import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show consolidateHttpClientResponseBytes, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../firebase_options.dart';
import 'post_service.dart';
import '../widgets/post_details_sheet.dart';

// Top-level handler required by FCM for background/terminated messages.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint(
    '[FCM background] ${message.notification?.title}: '
    '${message.notification?.body}',
  );
}

class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const _channelId = 'starpage_notifications';
  static const _channelName = 'Starpage Notifications';
  static const _channelDesc = 'Likes, comments, follows and messages.';

  static final AndroidNotificationChannel _channel =
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
        playSound: true,
      );

  /// Call once after Firebase.initializeApp()
  static Future<void> initialize({
    GlobalKey<NavigatorState>? navigatorKey,
  }) async {
    // 1️⃣ Register background handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // 2️⃣ Create Android high-importance channel
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    // 3️⃣ Init flutter_local_notifications (used for foreground display)
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) {
        _handleNotificationPayload(details.payload, navigatorKey);
      },
    );

    // 4️⃣ Request permission (Android 13+, iOS)
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 5️⃣ Force on-screen notifications while app is foregrounded
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

    // 6️⃣ Handle foreground messages manually with local notification
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final notification = message.notification;
      final android = message.notification?.android;
      final data = message.data;

      if (notification != null && android != null) {
        final String? avatarUrl =
            data['triggeredByImageUrl'] ??
            data['authorImageUrl'] ??
            data['imageUrl'];
        ByteArrayAndroidBitmap? largeIconBitmap;

        if (avatarUrl != null && avatarUrl.isNotEmpty) {
          largeIconBitmap = await _getBitmapFromUrl(avatarUrl);
        }

        _localNotifications.show(
          id: notification.hashCode,
          title: notification.title,
          body: notification.body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.id,
              _channel.name,
              channelDescription: _channel.description,
              importance: Importance.high,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
              largeIcon: largeIconBitmap,
            ),
          ),
          payload: _payloadFromMessage(message),
        );
      }
    });

    // 7️⃣ Notification tapped while app was in background (not terminated)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationPayload(_payloadFromMessage(message), navigatorKey);
    });

    // 8️⃣ Notification tapped from terminated state
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationPayload(
        _payloadFromMessage(initialMessage),
        navigatorKey,
      );
    }

    // 9️⃣ Persist FCM token for the current user
    await _saveFcmToken();

    // Token may refresh — keep Firestore up to date
    FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      await _persistToken(token);
    });
  }

  // ─── helpers ────────────────────────────────────────────────────────────

  static Future<ByteArrayAndroidBitmap?> _getBitmapFromUrl(String url) async {
    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode == 200) {
        final bytes = await consolidateHttpClientResponseBytes(response);
        return ByteArrayAndroidBitmap(bytes);
      }
    } catch (e) {
      debugPrint('[FCM] Error downloading notification avatar: $e');
    }
    return null;
  }

  static String? _payloadFromMessage(RemoteMessage message) {
    final data = message.data;
    if (data['type'] != null) {
      return '${data['type']};${data['postId'] ?? ''};${data['senderId'] ?? ''}';
    }
    return null;
  }

  static void _handleNotificationPayload(
    String? payload,
    GlobalKey<NavigatorState>? navigatorKey,
  ) {
    if (payload == null || navigatorKey == null) return;
    final parts = payload.split(';');
    final type = parts.isNotEmpty ? parts[0] : '';
    final postId = parts.length > 1 ? parts[1] : '';

    final context = navigatorKey.currentContext;

    // Handle deep linking to post
    if (postId.isNotEmpty &&
        context != null &&
        (type == 'like_post' ||
            type == 'comment' ||
            type == 'mention_followers' ||
            type == 'mention_user' ||
            type == 'repost_post' ||
            type == 'like_comment')) {
      _openPostDetails(context, postId);
      return;
    }

    // Navigate to notifications screen if it's a general notification
    if (type == 'follow' ||
        type == 'like_post' ||
        type == 'comment' ||
        type == 'mention_followers' ||
        type == 'repost_post' ||
        type == 'mention_user') {
      navigatorKey.currentState?.pushNamed('/notifications');
      return;
    }

    // DM — navigate to messages tab
    if (type == 'message') {
      navigatorKey.currentState?.pushNamed('/messages');
      return;
    }
  }

  static Future<void> _openPostDetails(
    BuildContext context,
    String postId,
  ) async {
    try {
      // Small delay to ensure navigator/context is fully active if app just started
      await Future.delayed(const Duration(milliseconds: 300));

      final post = await PostService().getPost(postId);
      if (post != null && context.mounted) {
        final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          useRootNavigator: true,
          backgroundColor: Colors.transparent,
          builder: (sheetContext) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.9,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (sheetContext, scrollController) => PostDetailsSheet(
              post: post,
              currentUserId: currentUserId,
              scrollController: scrollController,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('[FCM] Error opening post details: $e');
    }
  }

  static Future<void> _saveFcmToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) await _persistToken(token);
  }

  /// Call after login/signup to ensure the current user's token is stored.
  static Future<void> syncTokenForCurrentUser() async {
    await _saveFcmToken();
  }

  static Future<void> _persistToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'fcmToken': token, 'fcmTokenUpdatedAt': DateTime.now()},
      );
    } catch (e) {
      debugPrint('[FCM] token persist failed: $e');
    }
  }

  /// Call when a user logs out to clear the token so they stop receiving
  /// notifications for the signed-out account.
  static Future<void> clearToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'fcmToken': FieldValue.delete()},
      );
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('[FCM] clearToken failed: $e');
    }
  }
}
