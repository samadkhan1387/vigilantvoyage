import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vigilantvoyage/screens/profile/Settings.dart';

class Editprofile extends StatefulWidget {
  const Editprofile({super.key});

  @override
  _EditprofileState createState() => _EditprofileState();
}

class _EditprofileState extends State<Editprofile> {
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

      // Directly append sno after "user/"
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

  /// **Pick an image from gallery & save it**
  Future<void> _pickImage() async {
    final pickedFile =
        await ImagePicker().pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });

      // Save image path in SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('profile_image', pickedFile.path);
    }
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
        leading: GestureDetector(
          onTap: () => Navigator.pushReplacement(context,
              MaterialPageRoute(builder: (context) => const SettingsScreen())),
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
                  GestureDetector(
                    onTap: _pickImage,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey.shade300,
                      backgroundImage: _profileImage != null
                          ? FileImage(_profileImage!)
                          : const AssetImage("assets/images/profile.png")
                              as ImageProvider,
                      child: _profileImage == null
                          ? const Icon(Icons.camera_alt,
                              color: Color(0xFF01c030), size: 30)
                          : null,
                    ),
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

              const SizedBox(height: 10),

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
              const SizedBox(height: 10),
              Center(
                child: SizedBox(
                  width: 150,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _showEditBottomSheet, // Open edit dialog
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF01c030),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      "Edit Profile",
                      style: GoogleFonts.urbanist(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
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

  void _showEditBottomSheet() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int? sno = prefs.getInt('sno');

    TextEditingController nameController =
        TextEditingController(text: userData?["full_name"] ?? "");
    TextEditingController emailController =
        TextEditingController(text: userData?["email"] ?? "");
    TextEditingController phoneController =
        TextEditingController(text: userData?["phone_number"] ?? "");
    String rawDob = userData?["date_of_birth"] ?? "";
    String formattedDob = rawDob.isNotEmpty ? rawDob.split("T")[0] : "";

    TextEditingController dobController =
        TextEditingController(text: formattedDob);

    final GlobalKey<FormState> formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled:
          true, // IMPORTANT: allows bottom sheet to resize with keyboard
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        // Use MediaQuery to get keyboard height and adjust padding
        final mediaQuery = MediaQuery.of(context);
        return Padding(
          padding: EdgeInsets.only(
            bottom: mediaQuery.viewInsets.bottom, // keyboard height
            left: 16,
            right: 16,
            top: 16,
          ),
          child: DraggableScrollableSheet(
            expand: false,
            minChildSize: 0.4,
            maxChildSize: 0.6,
            initialChildSize: 0.6,
            builder: (context, scrollController) {
              return SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 50,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    Text(
                      "Edit Profile",
                      style: GoogleFonts.urbanist(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),
                    Form(
                      key: formKey,
                      child: Column(
                        children: [
                          _buildValidatedField(
                            "Full Name",
                            nameController,
                            Icons.person,
                            (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your full name';
                              }
                              if (!RegExp(r'^[A-Za-z]+( [A-Za-z]+)*$')
                                  .hasMatch(value)) {
                                return 'Only alphabets are allowed';
                              }
                              return null;
                            },
                          ),
                          // Uncomment to enable email edit if needed
                          // _buildValidatedField(
                          //   "Email",
                          //   emailController,
                          //   Icons.email,
                          //   (value) {
                          //     if (value == null || value.isEmpty) return 'Please enter your email';
                          //     if (!RegExp(r'^[a-zA-Z0-9]+([._-][a-zA-Z0-9]+)*@[a-zA-Z0-9-]+\.[a-zA-Z]{2,}$').hasMatch(value))
                          //       return 'Enter a valid email';
                          //     return null;
                          //   },
                          // ),
                          _buildValidatedField(
                            "Phone Number",
                            phoneController,
                            Icons.phone,
                            (value) {
                              if (value == null || value.isEmpty) {
                                return 'Enter your phone number';
                              }
                              if (!RegExp(r'^0\d{10}$').hasMatch(value)) {
                                return 'Must be 11 digits and start with 0';
                              }
                              return null;
                            },
                          ),
                          GestureDetector(
                            onTap: () async {
                              DateTime? pickedDate = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(1900),
                                lastDate: DateTime.now(),
                                builder: (context, child) {
                                  return Theme(
                                    data: ThemeData.light().copyWith(
                                      primaryColor: const Color(0xFF01c030),
                                      colorScheme: const ColorScheme.light(
                                        primary: Color(0xFF01c030),
                                        onPrimary: Colors.white,
                                        onSurface: Colors.black,
                                      ),
                                      dialogBackgroundColor: Colors.white,
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (pickedDate != null) {
                                dobController.text =
                                    DateFormat('yyyy-MM-dd').format(pickedDate);
                              }
                            },
                            child: AbsorbPointer(
                              child: _buildValidatedField(
                                "Date of Birth",
                                dobController,
                                Icons.calendar_today,
                                (value) => value!.isEmpty
                                    ? 'Select your date of birth'
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              SizedBox(
                                width: 120,
                                height: 45,
                                child: TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text("Cancel",
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 16)),
                                ),
                              ),
                              SizedBox(
                                width: 120,
                                height: 45,
                                child: ElevatedButton(
                                  onPressed: () async {
                                    if (formKey.currentState!.validate()) {
                                      await _updateUserDetails(
                                        sno ?? 1,
                                        nameController.text,
                                        emailController.text,
                                        phoneController.text,
                                        dobController.text,
                                      );
                                      Navigator.pop(context);
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF01c030),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text("Save",
                                      style: TextStyle(
                                          fontSize: 16, color: Colors.white)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildValidatedField(String label, TextEditingController controller,
      IconData icon, String? Function(String?) validator) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.grey.shade100,
          hintText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
        validator: validator,
      ),
    );
  }

  /// **Send updated details to API**
  Future<void> _updateUserDetails(
      int sno, String name, String email, String phone, String dob) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    if (ip == null || port == null) {
      debugPrint("IP or Port not configured");
      return;
    }

    final String apiUrl = "http://$ip:$port/api/auth/update-user";

    final Map<String, dynamic> updatedData = {
      "sno": sno,
      "full_name": name,
      "email": email,
      "phone_number": phone,
      "date_of_birth": dob,
    };

    print(updatedData);

    try {
      final response = await http.put(
        Uri.parse(apiUrl),
        headers: {"Content-Type": "application/json"},
        body: json.encode(updatedData),
      );

      if (response.statusCode == 200) {
        _fetchUserData(); // Refresh profile data after update
        _showSnackbar(
            "Profile updated successfully!", Colors.green, Icons.check_circle);
      } else {
        _showSnackbar("Failed to update profile", Colors.red, Icons.error);
      }
    } catch (e) {
      _showSnackbar("No internet connection. Check your network.",
          Colors.orange, Icons.wifi_off);
    }
  }

  void _showSnackbar(String message, Color color, IconData icon) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(width: 10),
            Expanded(
                child: Text(message,
                    style: GoogleFonts.urbanist(
                        fontSize: 16, color: Colors.white))),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
