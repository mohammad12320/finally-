import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'ضع_هنا_WEB_API_KEY',
    appId: 'ضع_هنا_WEB_APP_ID',
    messagingSenderId: 'ضع_هنا_SENDER_ID',
    projectId: 'ضع_هنا_PROJECT_ID',
    authDomain: 'ضع_هنا_PROJECT_ID.firebaseapp.com',
    storageBucket: 'ضع_هنا_PROJECT_ID.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'ضع_هنا_ANDROID_API_KEY',
    appId: 'ضع_هنا_ANDROID_APP_ID',
    messagingSenderId: 'ضع_هنا_SENDER_ID',
    projectId: 'ضع_هنا_PROJECT_ID',
    storageBucket: 'ضع_هنا_PROJECT_ID.appspot.com',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'ضع_هنا_IOS_API_KEY',
    appId: 'ضع_هنا_IOS_APP_ID',
    messagingSenderId: 'ضع_هنا_SENDER_ID',
    projectId: 'ضع_هنا_PROJECT_ID',
    storageBucket: 'ضع_هنا_PROJECT_ID.appspot.com',
    iosBundleId: 'com.anjezli.anjezliApp',
  );

  static const FirebaseOptions macos = ios;

  static const FirebaseOptions windows = web;
}
