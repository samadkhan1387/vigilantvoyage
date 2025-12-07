import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vigilantvoyage/screens/support/Notification.dart';
import 'package:vigilantvoyage/screens/travel/Drive.dart';
import 'package:vigilantvoyage/screens/weather/WeatherInfoHeader.dart';
import 'package:vigilantvoyage/screens/weather/locationError.dart';
import 'package:vigilantvoyage/screens/weather/mainWeatherInfo.dart';
import 'package:vigilantvoyage/screens/weather/requestError.dart';
import 'package:vigilantvoyage/screens/weather/weatherProvider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _warningsCount = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    requestWeather();
    _fetchWarningsCount();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> requestWeather() async {
    await Provider.of<WeatherProvider>(context, listen: false)
        .getWeatherData(context);
  }

  /// Start auto-refresh every 3 seconds
  void _startAutoRefresh() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _fetchWarningsCount();
    });
  }

  /// Fetch warnings count from API
  Future<void> _fetchWarningsCount() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null) {
        return;
      }

      final url = Uri.parse("http://$ip:$port/api/auth/warnings/user/$sno");
      print('🏠 HomePage: Fetching warnings count from: $url');

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final totalWarnings = responseData['totalWarnings'] ?? 0;

        if (mounted) {
          setState(() {
            _warningsCount = totalWarnings;
          });
        }
        print('🏠 HomePage: Warnings count updated to: $_warningsCount');
      }
    } catch (e) {
      print('❌ HomePage: Warnings count API Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const DriveScreen()),
                    );
                  },
                  child: Container(
                    height: 90,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF01c030),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SvgPicture.asset(
                          "assets/icons/steering.svg",
                          width: 45,
                          height: 45,
                          colorFilter: const ColorFilter.mode(
                              Colors.white, BlendMode.srcIn),
                        ),
                        Text(
                          "Start Drive",
                          style: GoogleFonts.urbanist(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SvgPicture.asset(
                          "assets/icons/right.svg",
                          width: 30,
                          height: 30,
                          colorFilter: const ColorFilter.mode(
                              Colors.white, BlendMode.srcIn),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  "Drive Summary",
                  style: GoogleFonts.urbanist(
                    color: const Color(0xFF1B1E28),
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEEEEE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Activity & Warning",
                            style: GoogleFonts.urbanist(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1B1E28),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFD33D3D),
                            ),
                            child: SvgPicture.asset(
                              "assets/icons/notifi.svg",
                              width: 25,
                              height: 25,
                              colorFilter: const ColorFilter.mode(
                                  Colors.white, BlendMode.srcIn),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) =>
                                    const NotificationsPage()), // Replace with your Notification screen
                          );
                        },
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 0),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD33D3D),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SvgPicture.asset(
                                  "assets/icons/alert.svg",
                                  width: 25,
                                  height: 25,
                                  colorFilter: const ColorFilter.mode(
                                      Colors.white, BlendMode.srcIn),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  "$_warningsCount Alerts",
                                  style: GoogleFonts.urbanist(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                /// **Weather Section with Error Handling**
                Consumer<WeatherProvider>(
                  builder: (context, weatherProv, _) {
                    if (!weatherProv.isLoading &&
                        !weatherProv.isLocationserviceEnabled) {
                      return const LocationServiceErrorDisplay();
                    }
                    if (!weatherProv.isLoading &&
                        weatherProv.locationPermission !=
                            LocationPermission.always &&
                        weatherProv.locationPermission !=
                            LocationPermission.whileInUse) {
                      return const LocationPermissionErrorDisplay();
                    }
                    if (weatherProv.isRequestError) {
                      return const RequestErrorDisplay();
                    }
                    return const Column(
                      children: [
                        WeatherInfoHeader(),
                        SizedBox(height: 20),
                        MainWeatherInfo(),
                        SizedBox(height: 20),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
