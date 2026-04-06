import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'app.dart';
import 'firebase_options.dart';

void main() async {
  // Ensure Flutter is initialized before anything else
  WidgetsFlutterBinding.ensureInitialized();
  
  // Wait for Firebase to initialize before starting the app.
  // We keep this block as simple as possible to avoid White Screens.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('Firebase initialized successfully.');
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
    // We still run the app so it can fall back to local mode.
  }

  runApp(
    const ProviderScope(
      child: CanvasMemoApp(),
    ),
  );
}
