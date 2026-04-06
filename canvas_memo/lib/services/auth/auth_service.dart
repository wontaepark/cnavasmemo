import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  // Check if Firebase was successfully initialized
  bool get isInitialized => Firebase.apps.isNotEmpty;

  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Stream<User?> get userChanges {
    if (!isInitialized) return Stream.value(null);
    return FirebaseAuth.instance.authStateChanges();
  }

  User? get currentUser {
    if (!isInitialized) return null;
    return FirebaseAuth.instance.currentUser;
  }

  Future<UserCredential?> signIn(String email, String password) async {
    if (!isInitialized) {
      throw 'Firebase not initialized. Please check your configuration.';
    }
    try {
      return await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      debugPrint('Sign in error: $e');
      rethrow;
    }
  }

  Future<UserCredential?> signUp(String email, String password) async {
    if (!isInitialized) {
      throw 'Firebase not initialized. Please check your configuration.';
    }
    try {
      return await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      debugPrint('Sign up error: $e');
      rethrow;
    }
  }

  Future<UserCredential?> signInWithGoogle() async {
    if (!isInitialized) {
      throw 'Firebase not initialized. Please check your configuration.';
    }
    
    try {
      if (kIsWeb) {
        // Web flow: sign in with popup
        GoogleAuthProvider googleProvider = GoogleAuthProvider();
        return await FirebaseAuth.instance.signInWithPopup(googleProvider);
      } else {
        // Native flow: using google_sign_in package
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) return null; // Aborted

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final AuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        return await FirebaseAuth.instance.signInWithCredential(credential);
      }
    } catch (e) {
      debugPrint('Google Sign-In error: $e');
      rethrow;
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    if (!isInitialized) {
      throw 'Firebase not initialized. Please check your configuration.';
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    } catch (e) {
      debugPrint('Password Reset failed: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    if (!isInitialized) return;
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Google Sign-In signOut error: $e');
    }
    await FirebaseAuth.instance.signOut();
  }
}
