import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static Stream<User?> authStateChanges() => _auth.authStateChanges();

  static User? get currentUser => _auth.currentUser;

  static Future<UserCredential> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    if (kIsWeb) {
      return await _auth.signInWithPopup(provider);
    } else {
      throw UnimplementedError('Mobile Google Sign-In not implemented here');
    }
  }

  static Future<void> signOut() async => _auth.signOut();
}
