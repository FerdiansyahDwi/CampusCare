import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'core/app_colors.dart';
import 'models/user_model.dart';
import 'pages/admin/admin_main_page.dart';
import 'pages/auth/login_page.dart';
import 'pages/auth/profile_page.dart';
import 'pages/student/student_dashboard_page.dart';
import 'services/fcm_service.dart';
import 'services/notification_service.dart';
import 'services/offline_report_service.dart';
import 'services/user_service.dart';
import 'widgets/campus_care_loader.dart';
import 'widgets/campus_refresh_wrapper.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  await OfflineReportService.instance.init();
  await NotificationService().initLocalNotifications();
  await FcmService.instance.init();
  runApp(const CampusCareApp());
}

class CampusCareApp extends StatelessWidget {
  const CampusCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusCare',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const CampusScrollBehavior(),
      navigatorKey: NotificationService.navigatorKey,
      scaffoldMessengerKey: NotificationService.scaffoldMessengerKey,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryTeal),
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),
      home: const AuthWrapper(),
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
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CampusCareLoader(message: 'Menyiapkan CampusCare...'),
            ),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return const LoginPage();
        }

        // Cek langsung email resmi Admin sebelum mengecek profil mahasiswa di Firestore
        if (user.email?.toLowerCase() == 'admin@campuscare.ac.id') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            NotificationService().consumePendingNotification(isAdmin: true);
          });
          return const AdminMainPage();
        }

        return FutureBuilder<UserModel?>(
          future: UserService().getUserProfile(user.uid),
          builder: (context, profileSnap) {
            if (profileSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: AppColors.background,
                body: Center(
                  child: CampusCareLoader(message: 'Memuat profil akun...'),
                ),
              );
            }

            final profile = profileSnap.data;
            if (profile != null && profile.role.toLowerCase() == 'admin') {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                NotificationService().consumePendingNotification(isAdmin: true);
              });
              return const AdminMainPage();
            }

            if (profile == null || profile.nim.isEmpty) {
              return const CompleteProfilePage();
            }

            WidgetsBinding.instance.addPostFrameCallback((_) {
              NotificationService().consumePendingNotification(isAdmin: false);
            });
            return const StudentDashboardPage();
          },
        );
      },
    );
  }
}
