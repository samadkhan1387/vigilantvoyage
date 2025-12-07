import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_advanced_drawer/flutter_advanced_drawer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vigilantvoyage/screens/auth/Login.dart';
import 'package:vigilantvoyage/screens/chat/Chat.dart';
import 'package:vigilantvoyage/screens/home/HomePage.dart';
import 'package:vigilantvoyage/screens/home/Navigation.dart';
import 'package:vigilantvoyage/screens/profile/Profile.dart';
import 'package:vigilantvoyage/screens/profile/Settings.dart';
import 'package:vigilantvoyage/screens/support/AboutUs.dart';
import 'package:vigilantvoyage/screens/support/ContactUs.dart';
import 'package:vigilantvoyage/screens/support/EmergencyContacts.dart';
import 'package:vigilantvoyage/screens/support/Faqs.dart';
import 'package:vigilantvoyage/screens/support/Feedback.dart';
import 'package:vigilantvoyage/screens/support/Gallery.dart';
import 'package:vigilantvoyage/screens/support/Notification.dart';
import 'package:vigilantvoyage/screens/weather/weather.dart';

class Entrypoint extends StatefulWidget {
  const Entrypoint({super.key});

  @override
  _EntrypointState createState() => _EntrypointState();
}

class _EntrypointState extends State<Entrypoint> {
  final AdvancedDrawerController _drawerController = AdvancedDrawerController();
  int _selectedIndex = 0; // Default selected HomePage
  File? _profileImage; // Holds the selected image
  Timer? _timer;
  bool _isDeleting = false; // Track delete API loading state

  final List<Widget> _pages = [
    const HomePage(),
    const NotificationsPage(),
    const NavigationScreen(),
    const WeatherScreen(),
    const ChatScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _loadProfileImage(); // Load initially
    _startAutoRefresh();
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();

    // Save the values you want to keep
    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    // Clear everything
    await prefs.clear();

    // Restore the values you want to keep
    if (ip != null) {
      await prefs.setString('ipAddress', ip);
    }
    if (port != null) {
      await prefs.setString('port', port);
    }

    // Navigate to LoginScreen
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  /// Starts a timer to refresh the image every 2 seconds
  void _startAutoRefresh() {
    _timer = Timer.periodic(const Duration(seconds: 2), (timer) {
      _loadProfileImage();
    });
  }

  Future<void> _deleteUserAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('sno'); // Assumes user_id is stored as int

    if (userId == null) {
      // User ID not found, fallback to logout
      await _logout();
      return;
    }

    setState(() {
      _isDeleting = true;
    });

    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    if (ip == null || port == null) {
      setState(() {
        _isDeleting = false;
      });
      if (mounted) {
        _showCustomSnackbar(
            context,
            "IP or Port not configured. Please configure in Settings.",
            Colors.red,
            Icons.error);
      }
      return;
    }

    final url = Uri.parse('http://$ip:$port/api/auth/user/$userId');

    try {
      final response = await http.delete(url);

      if (response.statusCode == 200) {
        _showCustomSnackbar(context, "Account Deleted Successfully!",
            Colors.green, Icons.check_circle);
        await prefs.clear();

        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      } else {
        if (!mounted) return;
        _showCustomSnackbar(context, "Account Deletion Failed. Try again!",
            Colors.red, Icons.warning);
      }
    } catch (e) {
      if (!mounted) return;
      _showCustomSnackbar(
          context,
          "No internet connection. Check your network.",
          Colors.orange,
          Icons.wifi_off);
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  void _showCustomSnackbar(BuildContext context, String message,
      Color backgroundColor, IconData icon) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.urbanist(fontSize: 16, color: Colors.white),
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void DeleteAccountDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20), // Rounded corners
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                /// Warning Icon (Red Circle with Exclamation Mark)
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: const BoxDecoration(
                    color: Color(0xFFD9534F), // Red Background
                    shape: BoxShape.circle,
                  ),
                  child: SvgPicture.asset(
                    "assets/icons/error.svg", // Ensure correct path
                    width: 30,
                    height: 30,
                    colorFilter: const ColorFilter.mode(
                        Color(0xFFFFFFFF), BlendMode.srcIn),
                  ),
                ),

                const SizedBox(height: 10),

                /// Title
                Text(
                  "Account Deletion!",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.urbanist(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),

                const SizedBox(height: 8),

                /// Message Text
                Text(
                  "Are you sure you want to delete your account? Once deleted, you can't access your account.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.urbanist(
                    fontSize: 14,
                    color: Colors.black54,
                  ),
                ),

                const SizedBox(height: 20),

                /// Buttons Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    /// "No" Button
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFD9534F), // Red Color
                          side: const BorderSide(
                              color: Color(0xFFD9534F)), // Red Border
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          "No",
                          style: GoogleFonts.urbanist(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    /// "Yes" Button
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isDeleting
                            ? null
                            : () async {
                                Navigator.pop(context); // Close dialog
                                await _deleteUserAccount();
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(0xFF01c030), // Green Color
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: _isDeleting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                "Yes",
                                style: GoogleFonts.urbanist(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Load profile image from SharedPreferences
  Future<void> _loadProfileImage() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? imagePath = prefs.getString('profile_image');

    if (imagePath != null && imagePath.isNotEmpty) {
      File file = File(imagePath);
      if (file.existsSync()) {
        setState(() {
          _profileImage = file;
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel(); // Stop timer when widget is removed
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdvancedDrawer(
      controller: _drawerController,
      backdropColor: const Color(0xFF01c030),
      animationCurve: Curves.easeInOut,
      animationDuration: const Duration(milliseconds: 300),
      childDecoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(15)),
      ),
      drawer: _buildDrawerContent(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: _selectedIndex == 0
            ? AppBar(
                backgroundColor: Colors.white,
                leading: IconButton(
                  icon: SvgPicture.asset(
                    "assets/icons/menu.svg",
                    width: 25,
                    height: 25,
                    colorFilter: const ColorFilter.mode(
                        Color(0xFF888888), BlendMode.srcIn),
                  ),
                  onPressed: () =>
                      _drawerController.showDrawer(), // Open drawer
                ),
                title: Image.asset(
                  'assets/images/vv.png', // Replace with your logo path
                  height: 35,
                ),
                centerTitle: true,
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 15),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const ProfilePage()),
                        );
                      },
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.black26, blurRadius: 6)
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.grey.shade300,
                          backgroundImage: _profileImage != null &&
                                  _profileImage!.existsSync()
                              ? FileImage(_profileImage!)
                              : const AssetImage("assets/images/splash.png")
                                  as ImageProvider,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : null, // Hide AppBar if not on HomePage
        body: _pages[_selectedIndex], // Display selected page
        bottomNavigationBar: _buildBottomNavigationBar(),
      ),
    );
  }

  Widget _buildDrawerContent() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 05),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Centered Logo
            Center(
              child: Image.asset(
                'assets/images/splash.png', // Replace with your logo path
                width: 150, // Adjust size as needed
                height: 150,
                fit: BoxFit.contain,
              ),
            ),

            // Drawer Items
            _buildDrawerItem(Icons.settings, "Settings", () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const SettingsScreen()));
            }),
            _buildDrawerItem(Icons.video_camera_back_outlined, "Recent Videos",
                () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const GalleryScreen()));
            }),
            _buildDrawerItem(Icons.quick_contacts_dialer, "Emergency Contacts",
                () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const EmergencyContacts()));
            }),
            _buildDrawerItem(Icons.contact_mail, "Contact Us", () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (context) => ContactUsScreen()));
            }),
            _buildDrawerItem(Icons.info, "About Us", () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const AboutUsScreen()));
            }),
            _buildDrawerItem(Icons.help_outline, "FAQ's", () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (context) => const FAQScreen()));
            }),
            _buildDrawerItem(Icons.feedback, "Feedback & Complains", () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const FeedbackScreen()));
            }),

            const Spacer(), // Push content below to the bottom

            // Sign Out Button
            Center(
              child: ElevatedButton(
                onPressed: () {
                  _logout();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B1E28),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 35, vertical: 10),
                ),
                child: Text(
                  "Sign Out",
                  style: GoogleFonts.urbanist(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 05),
            Center(
              child: ElevatedButton(
                onPressed: () {
                  DeleteAccountDialog(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                ),
                child: Text(
                  "Delete Your Account",
                  style: GoogleFonts.urbanist(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10), // Spacing before version info

            // App Version and Copyright
            Column(
              children: [
                Text(
                  "Version 1.0.0", // Replace with dynamic version if needed
                  style: GoogleFonts.urbanist(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 0),
                Text(
                  "© 2025 Vigilant Voyage", // Update with your company name
                  style: GoogleFonts.urbanist(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(
        title,
        style: GoogleFonts.urbanist(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }

  Widget _buildBottomNavigationBar() {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.only(left: 16, right: 16, bottom: 10, top: 10),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Colors.black12, blurRadius: 0, spreadRadius: 1)
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: Colors.black,
            unselectedItemColor: Colors.grey,
            showSelectedLabels: false,
            showUnselectedLabels: false,
            items: [
              _buildNavItem(
                iconBuilder: (color) => SvgPicture.asset(
                  "assets/icons/home.svg",
                  width: 25,
                  height: 25,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
                label: "Home",
                index: 0,
              ),
              _buildNavItem(
                iconBuilder: (color) => SvgPicture.asset(
                  "assets/icons/notifi.svg",
                  width: 25,
                  height: 25,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
                label: "Notifications",
                index: 1,
              ),
              _buildNavItem(
                iconBuilder: (color) => SvgPicture.asset(
                  "assets/icons/location.svg",
                  width: 25,
                  height: 25,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
                label: "Location",
                index: 2,
                isCenter: true,
              ),
              _buildNavItem(
                iconBuilder: (color) => SvgPicture.asset(
                  "assets/icons/weather.svg",
                  width: 25,
                  height: 25,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
                label: "Weather",
                index: 3,
              ),
              _buildNavItem(
                iconBuilder: (color) => Icon(
                  Icons.chat_bubble_outline,
                  color: color,
                  size: 24,
                ),
                label: "Chat",
                index: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem({
    required Widget Function(Color color) iconBuilder,
    required String label,
    required int index,
    bool isCenter = false,
  }) {
    bool isSelected = _selectedIndex == index;
    final color = isSelected ? Colors.white : const Color(0xFF888888);
    return BottomNavigationBarItem(
      icon: Container(
        padding: const EdgeInsets.all(10),
        decoration: isSelected
            ? const BoxDecoration(shape: BoxShape.circle, color: Colors.black)
            : null,
        child: iconBuilder(color),
      ),
      label: label,
    );
  }
}
