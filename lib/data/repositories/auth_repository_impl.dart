import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/firebase_sync_service.dart';

/// Authentication repository that uses Firebase Auth when configured and
/// falls back cleanly to persisted local accounts when operating offline.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required FirebaseSyncService firebaseSync,
  }) : _firebaseSync = firebaseSync;

  final FirebaseSyncService _firebaseSync;

  static const _kCurrentSessionKey = 'auth_current_session_v1';
  static const _kLocalAccountsKey = 'auth_local_accounts_v1';

  @override
  Future<AuthUser?> getCurrentUser() async {
    if (_firebaseSync.isAvailable) {
      try {
        final fbUser = FirebaseAuth.instance.currentUser;
        if (fbUser != null) {
          return _fromFirebaseUser(fbUser);
        }
      } catch (_) {}
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCurrentSessionKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return AuthUser.fromMap(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!_isValidEmail(normalizedEmail)) {
      throw const AuthFailure('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const AuthFailure('Password must be at least 6 characters.');
    }

    if (_firebaseSync.isAvailable) {
      try {
        final credential =
            await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser == null) {
          throw const AuthFailure('Unable to sign in. Please try again.');
        }
        final user = _fromFirebaseUser(fbUser);
        await _persistSession(user);
        return user;
      } on FirebaseAuthException catch (e) {
        throw AuthFailure(_mapFirebaseError(e));
      }
    }

    final accounts = await _loadLocalAccounts();
    final record = accounts[normalizedEmail];
    if (record == null) {
      throw const AuthFailure(
        'No account found for this email. Please sign up first.',
      );
    }

    final salt = record['salt'] as String? ?? '';
    final expectedHash = record['password_hash'] as String? ?? '';
    final actualHash = _hashPassword(password, salt);
    if (actualHash != expectedHash) {
      throw const AuthFailure('Incorrect password. Please try again.');
    }

    final user = AuthUser(
      uid: record['uid'] as String? ?? 'local_$normalizedEmail',
      email: normalizedEmail,
      displayName:
          record['display_name'] as String? ?? _nameFromEmail(normalizedEmail),
      isGuest: false,
      isFirebaseBacked: false,
      createdAt: DateTime.tryParse(record['created_at'] as String? ?? ''),
    );
    await _persistSession(user);
    return user;
  }

  @override
  Future<AuthUser> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (trimmedName.length < 2) {
      throw const AuthFailure('Please enter your full name.');
    }
    if (!_isValidEmail(normalizedEmail)) {
      throw const AuthFailure('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const AuthFailure('Password must be at least 6 characters.');
    }

    if (_firebaseSync.isAvailable) {
      try {
        final credential =
            await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser == null) {
          throw const AuthFailure('Account creation failed. Please try again.');
        }
        await fbUser.updateDisplayName(trimmedName);
        await fbUser.reload();
        final refreshed = FirebaseAuth.instance.currentUser ?? fbUser;
        final user = _fromFirebaseUser(
          refreshed,
          fallbackName: trimmedName,
        );
        await _persistSession(user);
        return user;
      } on FirebaseAuthException catch (e) {
        throw AuthFailure(_mapFirebaseError(e));
      }
    }

    final accounts = await _loadLocalAccounts();
    if (accounts.containsKey(normalizedEmail)) {
      throw const AuthFailure(
        'An account with this email already exists. Please log in instead.',
      );
    }

    final now = DateTime.now();
    final uid = 'local_${now.microsecondsSinceEpoch}';
    final salt = '${now.microsecondsSinceEpoch}_$normalizedEmail';
    accounts[normalizedEmail] = {
      'uid': uid,
      'email': normalizedEmail,
      'display_name': trimmedName,
      'salt': salt,
      'password_hash': _hashPassword(password, salt),
      'created_at': now.toIso8601String(),
    };
    await _saveLocalAccounts(accounts);

    final user = AuthUser(
      uid: uid,
      email: normalizedEmail,
      displayName: trimmedName,
      isGuest: false,
      isFirebaseBacked: false,
      createdAt: now,
    );
    await _persistSession(user);
    return user;
  }

  @override
  Future<AuthUser> continueAsGuest() async {
    if (_firebaseSync.isAvailable) {
      try {
        final credential = await FirebaseAuth.instance.signInAnonymously();
        final fbUser = credential.user;
        if (fbUser != null) {
          final user = AuthUser(
            uid: fbUser.uid,
            email: 'guest@contextos.local',
            displayName: 'Guest User',
            isGuest: true,
            isFirebaseBacked: true,
            createdAt: DateTime.now(),
          );
          await _persistSession(user);
          return user;
        }
      } on FirebaseAuthException catch (e) {
        throw AuthFailure(_mapFirebaseError(e));
      }
    }

    final user = AuthUser(
      uid: 'guest_${DateTime.now().millisecondsSinceEpoch}',
      email: 'guest@contextos.local',
      displayName: 'Guest User',
      isGuest: true,
      isFirebaseBacked: false,
      createdAt: DateTime.now(),
    );
    await _persistSession(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    if (_firebaseSync.isAvailable) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kCurrentSessionKey);
    } catch (_) {}
  }

  Future<Map<String, Map<String, dynamic>>> _loadLocalAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLocalAccountsKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (key, value) => MapEntry(key, Map<String, dynamic>.from(value as Map)),
    );
  }

  Future<void> _saveLocalAccounts(
    Map<String, Map<String, dynamic>> accounts,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocalAccountsKey, jsonEncode(accounts));
  }

  Future<void> _persistSession(AuthUser user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCurrentSessionKey, jsonEncode(user.toMap()));
    } catch (_) {}
  }

  AuthUser _fromFirebaseUser(User fbUser, {String? fallbackName}) {
    final email = fbUser.email ?? 'guest@contextos.local';
    final name =
        (fbUser.displayName != null && fbUser.displayName!.trim().isNotEmpty)
            ? fbUser.displayName!.trim()
            : (fallbackName ??
                (fbUser.isAnonymous ? 'Guest User' : _nameFromEmail(email)));
    return AuthUser(
      uid: fbUser.uid,
      email: email,
      displayName: name,
      isGuest: fbUser.isAnonymous,
      isFirebaseBacked: true,
      createdAt: fbUser.metadata.creationTime,
    );
  }

  static bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  static String _nameFromEmail(String email) {
    final prefix = email.split('@').first;
    if (prefix.isEmpty) return 'ContextOS User';
    return prefix[0].toUpperCase() + prefix.substring(1);
  }

  /// Web-safe password hash for demo/local authentication.
  static String _hashPassword(String password, String salt) {
    return '${password.hashCode}_${salt.hashCode}';
  }

  static String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'The email address format is invalid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }
}
