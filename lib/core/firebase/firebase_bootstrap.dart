import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../firebase_options.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _isReady = false;
  static String? _initError;

  static bool get isReady => _isReady;
  static String? get initError => _initError;

  static Future<bool> init() async {
    try {
      final options = DefaultFirebaseOptions.currentPlatform;
      if (options.apiKey.startsWith('REPLACE_WITH') ||
          options.projectId.startsWith('REPLACE_WITH')) {
        _isReady = false;
        _initError =
            'Firebase is not configured yet. Run `flutterfire configure` to connect your Firebase project.';
        return false;
      }

      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      _isReady = true;
      _initError = null;
      return true;
    } catch (e) {
      debugPrint('Firebase initialization skipped/failed: $e');
      _isReady = false;
      _initError = e.toString();
      return false;
    }
  }
}
