import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final GlobalKey<ScaffoldMessengerState> s7MessengerKey =
    GlobalKey<ScaffoldMessengerState>();

@pragma('vm:entry-point')
Future<void> s7FirebaseBackgroundHandler(RemoteMessage message) async {
  if (Platform.isAndroid) {
    await Firebase.initializeApp();
  }
}

class S7PushNotifications {
  S7PushNotifications._();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (!Platform.isAndroid || _initialized) return;
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(s7FirebaseBackgroundHandler);
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title ?? 'S7 SCRIM';
      final body = message.notification?.body ?? '';
      s7MessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(body.isEmpty ? title : '$title: $body')),
      );
    });
    FirebaseMessaging.instance.onTokenRefresh.listen(_saveToken);
    _initialized = true;
    await registerCurrentDevice();
  }

  static Future<void> registerCurrentDevice() async {
    if (!Platform.isAndroid || !_initialized) return;
    await _saveToken(await FirebaseMessaging.instance.getToken());
  }

  static Future<void> _saveToken(String? token) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (token == null || user == null) return;
    try {
      await Supabase.instance.client.from('device_tokens').upsert({
        'user_id': user.id,
        'token': token,
        'platform': 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'token');
    } catch (error) {
      debugPrint('FCM token registration failed: $error');
    }
  }

  static Future<void> removeCurrentDevice() async {
    if (!Platform.isAndroid || !_initialized) return;
    final token = await FirebaseMessaging.instance.getToken();
    final user = Supabase.instance.client.auth.currentUser;
    if (token == null || user == null) return;
    try {
      await Supabase.instance.client.from('device_tokens')
          .delete().eq('token', token).eq('user_id', user.id);
    } catch (error) {
      debugPrint('FCM token removal failed: $error');
    }
  }
}
