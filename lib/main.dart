import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'core/app_colors.dart';
import 'models/user_model.dart';
import 'pages/auth/login_page.dart';
import 'pages/auth/profile_page.dart';
import 'pages/student/student_dashboard_page.dart';
import 'services/user_service.dart';
import 'pages/admin/admin_main_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const CampusCareApp());
}

class CampusCareApp extends StatelessWidget {
  const CampusCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryTeal),
        useMaterial3: true,
      ),
      home: const AdminMainPage(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 1. Tampilkan loading sebentar saat Firebase mengecek sesi tersimpan
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primaryTeal),
            ),
          );
        }

        final user = snapshot.data;

        // 2. Jika belum login -> tampilkan halaman Login
        if (user == null) {
          return const LoginPage();
        }

        // 3. Jika email adalah Admin Sarpras -> langsung ke Dashboard Admin
        if (user.email?.toLowerCase() == 'admin@campuscare.ac.id') {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Admin Dashboard (Placeholder)'),
              backgroundColor: AppColors.primaryTeal,
              foregroundColor: Colors.white,
            ),
            body: const Center(
              child: Text('Berhasil Masuk sebagai Admin Sarpras!'),
            ),
          );
        }

        // 4. Jika Mahasiswa -> cek apakah Nama & NIM sudah tersimpan di Firestore
        return FutureBuilder<UserModel?>(
          future: UserService().getUserProfile(user.uid),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: AppColors.background,
                body: Center(
                  child: CircularProgressIndicator(color: AppColors.primaryTeal),
                ),
              );
            }

            final profile = profileSnapshot.data;
            if (profile == null || profile.nim.isEmpty) {
              return const CompleteProfilePage();
            }

            return const StudentDashboardPage();
          },
        );
      },
    );
  }
}