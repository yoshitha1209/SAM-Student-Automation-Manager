import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Sends a persistent in-app reminder to hostellers every evening (8–9:30 PM).
///
/// Behaviour:
/// - Checks every 60 seconds whether it's between 20:00 and 21:30.
/// - If yes, and the student has NOT acknowledged today's reminder, shows a
///   non-dismissible dialog (they must tap "Done – I've scanned my face ID!").
/// - On acknowledgement, writes a Firestore doc so the dialog won't reappear
///   for the rest of the day even if the app is restarted.
/// - Also writes a notification doc so it appears in the Notifications tab.
class HostellerNotificationService {
  HostellerNotificationService._();
  static final HostellerNotificationService _instance =
      HostellerNotificationService._();
  static HostellerNotificationService get instance => _instance;

  // ── state ──────────────────────────────────────────────────────────────────
  Timer? _timer;
  String? _userId;
  bool _isHosteller = false;
  bool _dialogVisible = false;
  bool _notificationsEnabled = true;

  // Weak reference to the navigator so we can show dialogs
  GlobalKey<NavigatorState>? _navigatorKey;

  static const _messages = [
    "Hello! Don't miss out on outing 😶‍🌫️ — give your Face ID now!",
    "Your ID card 🪪 is at risk of being blocked. Scan your face!",
    "Hostel attendance calling! Your face is missing from roll call 📸",
    "The warden is looking for you! Scan your face ID 🏃‍♂️",
    "Face ID expiring soon ⏰ — go renew it right now!",
    "Missing from dinner? Your face wasn't scanned 🚨 — do it now!",
    "Reminder: Hostel face scan is mandatory tonight 🏠",
  ];

  // ── public API ─────────────────────────────────────────────────────────────

  /// Call once when the student dashboard mounts.
  void initialize({
    required String? accommodationType,
    required String userId,
    required GlobalKey<NavigatorState> navigatorKey,
    bool notificationsEnabled = true,
  }) {
    _timer?.cancel();
    _userId = userId;
    _navigatorKey = navigatorKey;
    _isHosteller = accommodationType == 'hosteller';
    _notificationsEnabled = notificationsEnabled;

    if (!_isHosteller || !_notificationsEnabled) return;

    // Check immediately (in case app opened during the window)
    _checkAndMaybeShow();

    // Then check every 60 seconds
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      _checkAndMaybeShow();
    });
  }

  /// Re-initializes the service when the student updates their accommodation type
  /// from the profile tab (no navigatorKey needed — it's already set).
  void updateAccommodationType(String? accommodationType) {
    _isHosteller = accommodationType == 'hosteller';
    _timer?.cancel();
    _timer = null;
    _dialogVisible = false;

    if (!_isHosteller || _userId == null || _navigatorKey == null) return;

    _checkAndMaybeShow();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      _checkAndMaybeShow();
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  // ── internals ──────────────────────────────────────────────────────────────

  Future<void> _checkAndMaybeShow() async {
    if (!_isHosteller || _userId == null || _dialogVisible || !_notificationsEnabled) return;

    final now = DateTime.now();
    final inWindow = _inNotificationWindow(now);
    if (!inWindow) return;

    // Check if already acknowledged today
    final acknowledged = await _isAcknowledgedToday();
    if (acknowledged) return;

    _showReminderDialog();
  }

  bool _inNotificationWindow(DateTime t) {
    // 20:00 – 21:30
    if (t.hour == 20) return true;
    if (t.hour == 21 && t.minute <= 30) return true;
    return false;
  }

  Future<bool> _isAcknowledgedToday() async {
    final today = _todayKey();
    try {
      final doc = await FirebaseFirestore.instance
          .collection('hosteller_ack')
          .doc('${_userId}_$today')
          .get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  void _showReminderDialog() {
    final ctx = _navigatorKey?.currentContext;
    if (ctx == null) return;
    _dialogVisible = true;

    final msg = _messages[Random().nextInt(_messages.length)];

    // Write notification to Firestore so it appears in the Notifications tab
    _writeNotification(msg);

    showDialog<void>(
      context: ctx,
      barrierDismissible: false, // must tap the button
      builder: (_) => _HostellerReminderDialog(
        message: msg,
        onDone: () async {
          Navigator.of(ctx, rootNavigator: true).pop();
          _dialogVisible = false;
          await _acknowledge();
        },
      ),
    );
  }

  Future<void> _acknowledge() async {
    if (_userId == null) return;
    final today = _todayKey();
    try {
      await FirebaseFirestore.instance
          .collection('hosteller_ack')
          .doc('${_userId}_$today')
          .set({
        'userId': _userId,
        'date': today,
        'acknowledgedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> _writeNotification(String message) async {
    if (_userId == null) return;
    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'toId': _userId,
        'fromId': 'system',
        'type': 'hosteller_reminder',
        'title': '🏠 Hostel Face ID Reminder',
        'message': message,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }
}

// ─── Dialog widget ────────────────────────────────────────────────────────────
class _HostellerReminderDialog extends StatelessWidget {
  const _HostellerReminderDialog({
    required this.message,
    required this.onDone,
  });

  final String message;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFD97706)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.face_retouching_natural_rounded,
                  color: Colors.white, size: 36),
            ),
            const SizedBox(height: 16),

            // Title
            const Text(
              '🏠 Hostel Face ID Reminder',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),

            // Message
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFFD97706).withValues(alpha: 0.3)),
              ),
              child: Text(
                message,
                style: const TextStyle(fontSize: 14),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),

            Text(
              'This reminder will keep appearing until you confirm.',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // Done button — only way to dismiss
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onDone,
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('Done — I\'ve scanned my Face ID!'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
