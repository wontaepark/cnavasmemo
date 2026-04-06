import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/auth/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).userChanges;
});

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AsyncValue<User?>>((ref) {
  return AuthNotifier(ref.watch(authServiceProvider));
});

class AuthNotifier extends StateNotifier<AsyncValue<User?>> {
  final AuthService _authService;

  AuthNotifier(this._authService) : super(const AsyncValue.loading()) {
    _authService.userChanges.listen((user) {
      debugPrint('Auth State Changed (Real-time): ${user?.email}');
      state = AsyncValue.data(user);
    });
  }

  Future<void> login(String email, String password) async {
    debugPrint('Attempting Login: $email');
    state = const AsyncValue.loading();
    try {
      final cred = await _authService.signIn(email, password);
      debugPrint('Login Success: ${cred?.user?.email}');
      state = AsyncValue.data(cred?.user);
    } catch (e, stack) {
      debugPrint('Login Failed: $e');
      state = AsyncValue.error(e, stack);
      rethrow;
    }
  }

  Future<void> register(String email, String password) async {
    debugPrint('Attempting Register: $email');
    state = const AsyncValue.loading();
    try {
      final cred = await _authService.signUp(email, password);
      debugPrint('Register Success: ${cred?.user?.email}');
      state = AsyncValue.data(cred?.user);
    } catch (e, stack) {
      debugPrint('Register Failed: $e');
      state = AsyncValue.error(e, stack);
      rethrow;
    }
  }

  Future<void> loginWithGoogle() async {
    debugPrint('Attempting Google Login');
    state = const AsyncValue.loading();
    try {
      final cred = await _authService.signInWithGoogle();
      if (cred != null) {
        debugPrint('Google Login Success: ${cred.user?.email}');
        state = AsyncValue.data(cred.user);
      } else {
        // Sign-in aborted or failed without exception
        state = AsyncValue.data(null);
      }
    } catch (e, stack) {
      debugPrint('Google Login Failed: $e');
      state = AsyncValue.error(e, stack);
      rethrow;
    }
  }

  Future<void> resetPassword(String email) async {
    debugPrint('Attempting Password Reset: $email');
    state = const AsyncValue.loading();
    try {
      await _authService.sendPasswordResetEmail(email);
      debugPrint('Password Reset Email Sent: $email');
      state = const AsyncValue.data(null);
    } catch (e, stack) {
      debugPrint('Password Reset Failed: $e');
      state = AsyncValue.error(e, stack);
      rethrow;
    }
  }

  Future<void> logout() async {
    debugPrint('Attempting Logout');
    await _authService.signOut();
    debugPrint('Logout Success');
    state = const AsyncValue.data(null);
  }
}
