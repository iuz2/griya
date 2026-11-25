import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app.dart';

void main() async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
        await Firebase.initializeApp(
            options: const FirebaseOptions(
                apiKey: "AIzaSyB0dbEGCk58XyJqAOxd6E1hPo55wtDpk00",
                appId: "1:720608313095:android:1bbcbd15589bcf84098fa2",
                messagingSenderId: "720608313095",
                projectId: "docu-merge-c7e70",
                databaseURL: "https://docu-merge-c7e70-default-rtdb.firebaseio.com",
                storageBucket: "docu-merge-c7e70.firebasestorage.app",
            ),
        );
    try {
        await FirebaseAuth.instance.setLanguageCode('id');
    } catch (e) {
        debugPrint('setLanguageCode gagal: $e');
    }
    } catch (e) {
    debugPrint('Firebase initializeApp gagal: $e');
    }

    runApp(const GriyaApp());
}
