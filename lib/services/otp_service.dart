import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

class OtpService {
  OtpService([FirebaseFirestore? firestore]) : _firestore = firestore;
  final FirebaseFirestore? _firestore;
  final Map<String, String> _localOtps = {};

  Future<String> sendOtp(String email) async {
    final otp = (100000 + Random().nextInt(900000)).toString();
    _localOtps[email] = otp;

    try {
      if (_firestore != null) {
        await _firestore.collection('password_otps').doc(email).set({
          'email': email,
          'otp': otp,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (_) {
      // Local simulation is enough if Firebase isn't configured yet.
    }

    return otp;
  }

  Future<bool> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final localOtp = _localOtps[email];
    if (localOtp == otp) {
      return true;
    }

    try {
      if (_firestore == null) return false;
      final snapshot = await _firestore.collection('password_otps').doc(email).get();
      final data = snapshot.data();
      return data != null && data['otp'] == otp;
    } catch (_) {
      return false;
    }
  }
}
