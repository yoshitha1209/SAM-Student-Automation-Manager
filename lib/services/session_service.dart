import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages persistent user sessions and login state
/// Handles storage of login state, selected role, and user profile data
class SessionService {
  SessionService._();
  static final SessionService _instance = SessionService._();
  static SessionService get instance => _instance;

  // Use secure storage for sensitive data on mobile, shared preferences for web
  late final FlutterSecureStorage _secureStorage;
  late final SharedPreferences _prefs;

  bool _isInitialized = false;

  // Keys for storage
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _selectedRoleKey = 'selected_role';
  static const String _userEmailKey = 'user_email';
  static const String _userNameKey = 'user_name';
  static const String _userRolesKey = 'user_roles';
  static const String _userClassIdsKey = 'user_class_ids';
  static const String _lastLoginTimeKey = 'last_login_time';

  /// Initialize the session service
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _prefs = await SharedPreferences.getInstance();
      
      // Use secure storage on mobile platforms, fallback to shared prefs on web
      if (kIsWeb || Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        // For web/desktop, we'll use SharedPreferences with encryption for sensitive data
        _secureStorage = FlutterSecureStorage(
          aOptions: _getAndroidOptions(),
          iOptions: _getIOSOptions(),
        );
      } else {
        _secureStorage = const FlutterSecureStorage();
      }

      _isInitialized = true;
      debugPrint('SessionService initialized successfully');
    } catch (e) {
      debugPrint('Error initializing SessionService: $e');
      // Fallback to basic shared preferences
      _prefs = await SharedPreferences.getInstance();
      _secureStorage = FlutterSecureStorage();
      _isInitialized = true;
    }
  }

  AndroidOptions _getAndroidOptions() => const AndroidOptions(
        encryptedSharedPreferences: true,
      );

  IOSOptions _getIOSOptions() => const IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      );

  /// Check if user is currently logged in
  bool get isLoggedIn {
    if (!_isInitialized) return false;
    return _prefs.getBool(_isLoggedInKey) ?? false;
  }

  /// Get the selected role for the current session
  String? get selectedRole {
    if (!_isInitialized) return null;
    return _prefs.getString(_selectedRoleKey);
  }

  /// Get the current user's email
  String? get userEmail {
    if (!_isInitialized) return null;
    return _prefs.getString(_userEmailKey);
  }

  /// Get the current user's name
  String? get userName {
    if (!_isInitialized) return null;
    return _prefs.getString(_userNameKey);
  }

  /// Get the current user's roles
  List<String> get userRoles {
    if (!_isInitialized) return [];
    final rolesJson = _prefs.getString(_userRolesKey);
    if (rolesJson == null) return [];
    try {
      final List<dynamic> rolesList = jsonDecode(rolesJson);
      return rolesList.cast<String>();
    } catch (e) {
      debugPrint('Error parsing user roles: $e');
      return [];
    }
  }

  /// Get the current user's class IDs
  List<String> get userClassIds {
    if (!_isInitialized) return [];
    final classIdsJson = _prefs.getString(_userClassIdsKey);
    if (classIdsJson == null) return [];
    try {
      final List<dynamic> classIdsList = jsonDecode(classIdsJson);
      return classIdsList.cast<String>();
    } catch (e) {
      debugPrint('Error parsing user class IDs: $e');
      return [];
    }
  }

  /// Get the last login time
  DateTime? get lastLoginTime {
    if (!_isInitialized) return null;
    final timestamp = _prefs.getInt(_lastLoginTimeKey);
    if (timestamp == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(timestamp);
  }

  /// Create a new user session after successful login
  Future<void> createSession({
    required String email,
    required String name,
    required String selectedRole,
    required List<String> roles,
    required List<String> classIds,
  }) async {
    if (!_isInitialized) await initialize();

    try {
      // Store basic session info in shared preferences
      await _prefs.setBool(_isLoggedInKey, true);
      await _prefs.setString(_selectedRoleKey, selectedRole);
      await _prefs.setString(_userEmailKey, email);
      await _prefs.setString(_userNameKey, name);
      await _prefs.setString(_userRolesKey, jsonEncode(roles));
      await _prefs.setString(_userClassIdsKey, jsonEncode(classIds));
      await _prefs.setInt(_lastLoginTimeKey, DateTime.now().millisecondsSinceEpoch);

      // Store sensitive data in secure storage
      await _secureStorage.write(key: 'auth_token', value: 'firebase_auth_token');
      await _secureStorage.write(key: 'session_id', value: _generateSessionId());

      debugPrint('Session created for user: $email with role: $selectedRole');
    } catch (e) {
      debugPrint('Error creating session: $e');
      rethrow;
    }
  }

  /// Update the selected role in current session
  Future<void> updateSelectedRole(String newRole) async {
    if (!_isInitialized) await initialize();

    try {
      await _prefs.setString(_selectedRoleKey, newRole);
      debugPrint('Updated selected role to: $newRole');
    } catch (e) {
      debugPrint('Error updating selected role: $e');
    }
  }

  /// Clear all session data (logout)
  Future<void> clearSession() async {
    if (!_isInitialized) await initialize();

    try {
      // Clear shared preferences
      await _prefs.remove(_isLoggedInKey);
      await _prefs.remove(_selectedRoleKey);
      await _prefs.remove(_userEmailKey);
      await _prefs.remove(_userNameKey);
      await _prefs.remove(_userRolesKey);
      await _prefs.remove(_userClassIdsKey);
      await _prefs.remove(_lastLoginTimeKey);

      // Clear secure storage
      await _secureStorage.deleteAll();

      debugPrint('Session cleared successfully');
    } catch (e) {
      debugPrint('Error clearing session: $e');
    }
  }

  /// Validate current session (check if still valid)
  Future<bool> validateSession() async {
    if (!_isInitialized) await initialize();

    if (!isLoggedIn) return false;

    // Check if session is not too old (optional: implement session expiry)
    final lastLogin = lastLoginTime;
    if (lastLogin == null) return false;

    // Session expires after 30 days (you can adjust this)
    final now = DateTime.now();
    final sessionAge = now.difference(lastLogin);
    if (sessionAge.inDays > 30) {
      debugPrint('Session expired, clearing session');
      await clearSession();
      return false;
    }

    return true;
  }

  /// Get session summary for debugging
  Map<String, dynamic> getSessionSummary() {
    return {
      'isLoggedIn': isLoggedIn,
      'selectedRole': selectedRole,
      'userEmail': userEmail,
      'userName': userName,
      'userRoles': userRoles,
      'userClassIds': userClassIds,
      'lastLoginTime': lastLoginTime?.toIso8601String(),
    };
  }

  /// Generate a unique session ID
  String _generateSessionId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = DateTime.now().microsecondsSinceEpoch;
    return 'session_${timestamp}_$random';
  }

  /// Check if user has a specific role
  bool hasRole(String role) {
    return userRoles.contains(role.toLowerCase());
  }

  /// Get primary role (highest privilege)
  String get primaryRole {
    final roles = userRoles;
    if (roles.contains('admin')) return 'admin';
    if (roles.contains('fa') || roles.contains('advisor')) return 'advisor';
    if (roles.contains('mentor')) return 'course mentor';
    if (roles.contains('cr')) return 'CR';
    if (roles.contains('student')) return 'student';
    return roles.isNotEmpty ? roles.first : 'student';
  }
}
