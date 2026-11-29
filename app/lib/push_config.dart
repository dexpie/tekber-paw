import 'package:firebase_core/firebase_core.dart';

/// Public client identifiers only. No FCM service-account key belongs in the app.
const _appId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
const _apiKey = String.fromEnvironment('FIREBASE_ANDROID_KEY');
const _senderId = String.fromEnvironment('FIREBASE_ANDROID_SENDER');
const _projectId = String.fromEnvironment('FIREBASE_ANDROID_PROJECT');
FirebaseOptions? get pawMapFirebaseOptions =>
    [_appId, _apiKey, _senderId, _projectId].every((value) => value.isNotEmpty)
    ? const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
      )
    : null;
