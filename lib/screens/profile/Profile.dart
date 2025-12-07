import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  _ProfilePageState createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? userData;
  Timer? _timer;
  File? _profileImage; // Holds the selected image

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _loadProfileImage(); // Load saved profile image
    _startAutoRefresh(); // Fetch data every 3 seconds
  }

  /// **Start Timer to Fetch Data Every 3 Seconds**
  void _startAutoRefresh() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _fetchUserData();
    });
  }

  /// **Fetch User Data from API**
  Future<void> _fetchUserData() async {
    try {
      // Retrieve sno from SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno'); // Get sno as an integer
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null || port == null) {
        debugPrint("IP or Port not configured");
        return;
      }

      final String apiUrl = "http://$ip:$port/api/auth/user/$sno";

      final response = await http.get(Uri.parse(apiUrl));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        if (data.containsKey('user')) {
          final user = data['user'];

          // Only update UI if data has changed
          if (userData == null || !_isDataSame(userData!, user)) {
            setState(() {
              userData = user;
            });
          }
        }
      } else {
        debugPrint("Failed to fetch user data: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetching user data: $e");
    }
  }

  /// **Check if data has changed to prevent UI flickering**
  bool _isDataSame(Map<String, dynamic> oldData, Map<String, dynamic> newData) {
    return oldData["full_name"] == newData["full_name"] &&
        oldData["email"] == newData["email"] &&
        oldData["phone_number"] == newData["phone_number"] &&
        oldData["date_of_birth"] == newData["date_of_birth"];
  }

  /// Load profile image from SharedPreferences
  Future<void> _loadProfileImage() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? imagePath = prefs.getString('profile_image');

    if (imagePath != null && imagePath.isNotEmpty) {
      setState(() {
        _profileImage = File(imagePath);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel(); // Stop timer when page is closed
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "Profile",
          style: GoogleFonts.urbanist(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        centerTitle: true,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(100),
            ),
            child: SvgPicture.asset(
              "assets/icons/left.svg",
              width: 20,
              height: 20,
              colorFilter:
                  const ColorFilter.mode(Color(0xFF1B1E28), BlendMode.srcIn),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              /// **Profile Header: Image + Name + Email**
              Row(
                children: [
                  /// **Profile Picture**
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.grey.shade300,
                    backgroundImage:
                        _profileImage != null && _profileImage!.existsSync()
                            ? FileImage(_profileImage!)
                            : const AssetImage("assets/images/profile.png")
                                as ImageProvider,
                  ),
                  const SizedBox(width: 10),

                  /// **User Name & Email**
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userData?["full_name"] ?? "Loading...",
                        style: GoogleFonts.urbanist(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        userData?["email"] ?? "Loading...",
                        style: GoogleFonts.urbanist(
                          fontSize: 15,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 30),

              /// **Profile Details with Dividers**
              _profileDetail("Name", userData?["full_name"] ?? "Loading..."),
              _divider(),
              _profileDetail(
                  "Phone Number", userData?["phone_number"] ?? "Loading..."),
              _divider(),
              _profileDetail("Email", userData?["email"] ?? "Loading..."),
              _divider(),
              _profileDetail("Date of Birth",
                  userData?["date_of_birth"]?.split("T")[0] ?? "Loading..."),
              _divider(),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  /// **Profile Detail Row Widget**
  Widget _profileDetail(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.urbanist(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.urbanist(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  /// **Divider Widget**
  Widget _divider() {
    return Divider(color: Colors.grey.shade300, thickness: 1);
  }
}
