import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../../features/products/presentation/screens/track_order_screen.dart';
import '../firebase/firebase_bootstrap.dart';
import '../theme/app_colors.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await FirebaseBootstrap.init();
}

class PushNotificationService {
  PushNotificationService._();

  static GlobalKey<NavigatorState>? _navigatorKey;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<RemoteMessage>? _openedAppSub;

  static Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;
    if (!FirebaseBootstrap.isReady) return;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _foregroundSub?.cancel();
    _foregroundSub = FirebaseMessaging.onMessage.listen(_handleForeground);

    _openedAppSub?.cancel();
    _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleTap(initial));
    }
  }

  static void _handleForeground(RemoteMessage message) {
    final context = _navigatorKey?.currentContext;
    if (context == null) return;
    final title = message.notification?.title ?? 'Order Update';
    final body = message.notification?.body ?? '';
    final orderId = message.data['orderId'] as String?;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text('$title${body.isNotEmpty ? '\n$body' : ''}'),
        backgroundColor: AppColors.darkText,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        action: (orderId != null && orderId.isNotEmpty)
            ? SnackBarAction(
                label: 'Track',
                textColor: AppColors.primary,
                onPressed: () => _openOrderTracking(orderId),
              )
            : null,
      ),
    );
  }

  static void _handleTap(RemoteMessage message) {
    final orderId = message.data['orderId'] as String?;
    if (orderId != null && orderId.isNotEmpty) {
      _openOrderTracking(orderId);
    }
  }

  static void _openOrderTracking(String orderId) {
    _navigatorKey?.currentState?.push(
      MaterialPageRoute(builder: (_) => TrackOrderScreen(orderId: orderId)),
    );
  }

  static Future<void> syncAdminTopic(bool isAdmin) async {
    if (!FirebaseBootstrap.isReady) return;
    try {
      final messaging = FirebaseMessaging.instance;
      if (isAdmin) {
        await messaging.subscribeToTopic('admin_orders');
      } else {
        await messaging.unsubscribeFromTopic('admin_orders');
      }
    } catch (_) {}
  }
}
