import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vigilantvoyage/screens/auth/OTPVerification.dart';

class ForgetpasswordScreen extends StatefulWidget {
  const ForgetpasswordScreen({super.key});

  @override
  _ForgetpasswordScreenState createState() => _ForgetpasswordScreenState();
}

class _ForgetpasswordScreenState extends State<ForgetpasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isLoading = false; // ✅ Track API loading state

  Future<void> _requestOTP() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true; // ✅ Show loading indicator
    });
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    if (ip == null || port == null) {
      setState(() {
        _isLoading = false;
      });
      _showCustomSnackbar("IP or Port not configured. Please configure in Settings.",
          Colors.red, Icons.error);
      return;
    }

    final String apiUrl = "http://$ip:$port/api/auth/request-otp";
    final Map<String, dynamic> requestBody = {
      "email": _emailController.text,
    };

    try {
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );

      setState(() {
        _isLoading = false; // ✅ Hide loading indicator
      });

      if (response.statusCode == 200) {
        _showCustomSnackbar(
            "OTP sent successfully", Colors.green, Icons.check_circle);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                OtpverificationScreen(email: _emailController.text),
          ),
        );
      } else if (response.statusCode == 404) {
        _showCustomSnackbar("User not found", Colors.red, Icons.error);
      } else {
        _showCustomSnackbar(
            "Something went wrong! Try again.", Colors.red, Icons.warning);
      }
    } catch (e) {
      setState(() {
        _isLoading = false; // ✅ Hide loading on error
      });
      _showCustomSnackbar("No internet connection. Check your network.",
          Colors.red, Icons.wifi_off);
    }
  }

  void _showCustomSnackbar(
      String message, Color backgroundColor, IconData icon) {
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
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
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
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 30),
                  Text(
                    "Forget Password?",
                    style: GoogleFonts.urbanist(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: Colors.black),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Enter your email address to reset your password",
                    textAlign: TextAlign.center,
                    style:
                        GoogleFonts.urbanist(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 25),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      suffixIcon: const Icon(Icons.email, color: Colors.grey),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      hintText: "Email",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    cursorColor: Colors.black,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your email';
                      } else if (!RegExp(
                              r"^[a-zA-Z0-9.]+@[a-zA-Z0-9]+\.[a-zA-Z]+")
                          .hasMatch(value)) {
                        return 'Enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF01c030),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _isLoading
                          ? null
                          : _requestOTP, // ✅ Disable button when loading
                      child: _isLoading
                          ? const CircularProgressIndicator(
                              color: Colors.white) // ✅ Show loader
                          : Text(
                              "Reset Password",
                              style: GoogleFonts.urbanist(
                                  fontSize: 16, color: Colors.white),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
