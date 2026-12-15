import 'package:flutter/material.dart';
import 'core/app_colors.dart';
import 'pages/login_screen.dart';
import 'pages/profile_screen.dart';
import 'pages/room_qr_management_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryTeal),
        scaffoldBackgroundColor: AppColors.background,
        useMaterial3: true,
      ),
      home: const LoginScreen(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/rooms': (context) => const RoomQrManagementPage(),
        '/profile': (context) => const ProfileScreen(),
      },
    );
  }
}
