import '../entities/auth_user.dart';

/// Repository contract for user authentication and session persistence.
abstract class AuthRepository {
  Future<AuthUser?> getCurrentUser();

  Future<AuthUser> signIn({
    required String email,
    required String password,
  });

  Future<AuthUser> signUp({
    required String fullName,
    required String email,
    required String password,
  });

  Future<AuthUser> continueAsGuest();

  Future<void> signOut();
}
