/// Authenticated user identity for ContextOS (Firebase-backed or local session).
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.isGuest = false,
    this.isFirebaseBacked = false,
    this.createdAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool isGuest;
  final bool isFirebaseBacked;
  final DateTime? createdAt;

  String get initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : 'U';
    }
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'email': email,
        'display_name': displayName,
        'is_guest': isGuest,
        'is_firebase_backed': isFirebaseBacked,
        'created_at': createdAt?.toIso8601String(),
      };

  factory AuthUser.fromMap(Map<String, dynamic> map) {
    return AuthUser(
      uid: map['uid'] as String? ?? '',
      email: map['email'] as String? ?? '',
      displayName: map['display_name'] as String? ?? 'User',
      isGuest: map['is_guest'] as bool? ?? false,
      isFirebaseBacked: map['is_firebase_backed'] as bool? ?? false,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'] as String)
          : null,
    );
  }
}

/// Domain exception thrown on authentication validation or credential errors.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}
