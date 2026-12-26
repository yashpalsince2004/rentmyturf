import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:rentmyturf/screens/booking/todays_booking_screen.dart';
import 'package:rentmyturf/screens/dashboard/owner_dashboard.dart';
import 'package:rentmyturf/screens/login/owner_login_screen.dart';
import 'package:rentmyturf/screens/login/owner_otp_screen.dart';
import 'package:rentmyturf/screens/login/owner_phone_login_screen.dart';
import 'package:rentmyturf/screens/profile/profile_screen.dart';
import 'package:rentmyturf/screens/turf/add_turf_screen.dart';

import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final initialRoute =
      FirebaseAuth.instance.currentUser == null ? "/login" : "/dashboard";

  runApp(MyApp(initialRoute: initialRoute));
}

class MyApp extends StatelessWidget {
  final String initialRoute;
  const MyApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      initialRoute: initialRoute,
      routes: {
        "/login": (context) => const OwnerLoginScreen(),
        "/phoneLogin": (context) => const OwnerPhoneLoginScreen(),
        "/otp": (context) => OwnerOtpScreen(verificationId: ""),
        "/dashboard": (context) => const OwnerDashboard(),
        "/addTurf": (context) => const AddTurfScreen(),
        "/profile": (context) => const ProfileScreen(),
        "/todaysBookings": (context) => const TodaysBookingScreen(),
      },
    );
  }
}
