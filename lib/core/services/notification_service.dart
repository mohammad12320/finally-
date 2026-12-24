import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../data/repositories/request_repository.dart';
import '../../features/chat/request_chat_screen.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  final _messaging = FirebaseMessaging.instance;
  final _reqRepo = RequestRepository();
  bool _started = false;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;

  /// Starts notifications. Call only after the user is signed in and has a
  /// profile, so the permission prompt does not appear on first launch.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
      await syncToken();
      _tokenSub = _messaging.onTokenRefresh.listen(_saveToken);
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
      _foregroundSub = FirebaseMessaging.onMessage.listen(_showForeground);
      final initial = await _messaging.getInitialMessage();
      if (initial != null) {
        Future.delayed(const Duration(milliseconds: 500), () => _handleMessage(initial));
      }
    } catch (e) {
      _started = false;
      debugPrint('Notification start error: $e');
    }
  }

  Future<void> stop() async {
    await _tokenSub?.cancel();
    await _openedSub?.cancel();
    await _foregroundSub?.cancel();
    _tokenSub = _openedSub = _foregroundSub = null;
    _started = false;
  }

  Future<void> syncToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) await _saveToken(token);
    } catch (e) {
      debugPrint('syncToken error: $e');
    }
  }

  /// Removes this device's token from the current account so a signed-out
  /// device stops receiving that user's notifications.
  Future<void> clearToken() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final token = await _messaging.getToken();
      if (uid != null && token != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('tokens')
            .doc(token)
            .delete();
      }
    } catch (e) {
      debugPrint('clearToken error: $e');
    }
    await stop();
  }

  Future<void> _saveToken(String token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('tokens')
        .doc(token)
        .set({'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  }

  /// Foreground messages are not shown by the system, so show them in-app.
  void _showForeground(RemoteMessage message) {
    final n = message.notification;
    final messenger = messengerKey.currentState;
    if (n == null || messenger == null) return;
    final text = [n.title, n.body].whereType<String>().where((s) => s.isNotEmpty).join('\n');
    if (text.isEmpty) return;
    final hasRequest = (message.data['requestId'] as String?)?.isNotEmpty == true;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 6),
        action: hasRequest
            ? SnackBarAction(label: 'عرض', onPressed: () => _handleMessage(message))
            : null,
      ));
  }

  Future<void> _handleMessage(RemoteMessage message) async {
    final requestId = message.data['requestId'] as String?;
    if (requestId == null || requestId.isEmpty) return;
    final req = await _reqRepo.getRequestById(requestId);
    if (req == null) return;
    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => RequestChatScreen(request: req)),
    );
  }
}
