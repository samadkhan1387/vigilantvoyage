import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vigilantvoyage/screens/home/EntryPoint.dart';
import 'package:vigilantvoyage/screens/onboarding/Splash.dart';
import 'package:vigilantvoyage/screens/weather/weatherProvider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final bool isLoggedIn =
      await checkLoginStatus(); // Check login state before launching

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => WeatherProvider()),
      ],
      child: MyApp(isLoggedIn: isLoggedIn),
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;

  const MyApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Vigilant Voyage',
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: const TextScaler.linear(1.0)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: isLoggedIn
          ? const Entrypoint()
          : const SplashScreen(), // Navigate accordingly
    );
  }
}

// ✅ Check if user is logged in
Future<bool> checkLoginStatus() async {
  final prefs = await SharedPreferences.getInstance();
  final String? loginTime = prefs.getString('loginTime');

  if (loginTime == null) return false; // No login record

  final DateTime lastLogin = DateTime.parse(loginTime);
  final DateTime now = DateTime.now();

  if (now.difference(lastLogin).inHours >= 24) {
    await prefs.clear(); // ✅ Auto logout after 24 hours
    return false;
  }

  return prefs.getBool('isLoggedIn') ??
      false; // Keep user logged in if still within 24 hours
}
