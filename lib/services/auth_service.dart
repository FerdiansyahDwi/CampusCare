import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'fcm_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  static bool _isGoogleInitialized = false;

  Future<void> _ensureGoogleInitialized() async {
    if (_isGoogleInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: '147668113502-69q4o2jo3lsifv64b51v1rb0ic0m9sfr.apps.googleusercontent.com',
    );
    _isGoogleInitialized = true;
  }

  // Login menggunakan Akun Google (dipakai Mahasiswa maupun Admin)
  Future<User?> signInWithGoogle() async {
    await _ensureGoogleInitialized();

    final GoogleSignInAccount googleUser = await GoogleSignIn.instance
        .authenticate();

    final GoogleSignInAuthentication googleAuth = googleUser.authentication;

    final AuthCredential credential = GoogleAuthProvider.credential(
      idToken: googleAuth.idToken,
    );

    final UserCredential userCredential = await _auth.signInWithCredential(
      credential,
    );
    return userCredential.user;
  }

  // Keluar dari akun (aman untuk semua kondisi sesi)
  Future<void> signOut() async {
    try {
      await FcmService.instance.cleanupOnLogout();
    } catch (_) {
      // Tetap lanjut logout meski pembersihan FCM gagal/offline
    }
    try {
      await _ensureGoogleInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Abaikan jika sesi Google belum aktif / sudah keluar
    }
    await _auth.signOut();
  }
}
