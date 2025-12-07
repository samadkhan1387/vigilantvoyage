import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vigilantvoyage/config/Config.dart';
import 'package:vigilantvoyage/screens/auth/ForgetPassword.dart';
import 'package:vigilantvoyage/screens/auth/Signup.dart';
import 'package:vigilantvoyage/screens/home/EntryPoint.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isPasswordVisible = false;
  bool _isLoading = false;

// ✅ Save user login details in SharedPreferences
  Future<void> _saveLoginState(Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('loginTime', DateTime.now().toIso8601String());

    // ✅ Save user details
    await prefs.setInt('sno', userData['sno']);
    await prefs.setString('full_name', userData['full_name']);
    await prefs.setString('email', userData['email']);
    await prefs.setString('phone_number', userData['phone_number']);
    await prefs.setString('date_of_birth', userData['date_of_birth']);
    await prefs.setString('created_at', userData['created_at']);
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    if (ip == null || port == null) {
      setState(() {
        _isLoading = false;
      });
      _showCustomSnackbar(
          context,
          "IP or Port not configured. Please configure in Settings.",
          Colors.red,
          Icons.error);
      return;
    }

    final url = Uri.parse("http://$ip:$port/api/auth/login");

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "email": _emailController.text,
          "password": _passwordController.text,
        }),
      );
      print(response.body);

      setState(() {
        _isLoading = false;
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body); // ✅ Parse response
        final userRole = data['user']?['role']?.toString().trim().toLowerCase();

        if (userRole == 'user') {
          await _saveLoginState(
              data['user']); // ✅ Save user data in SharedPreferences
          _showCustomSnackbar(
              context, "Login successful!", Colors.green, Icons.check_circle);
          Navigator.pushReplacement(context,
              MaterialPageRoute(builder: (context) => const Entrypoint()));
        } else {
          _showCustomSnackbar(context, "Access restricted to user role only.",
              Colors.red, Icons.block);
          return;
        }
      } else if (response.statusCode == 401) {
        _showCustomSnackbar(
            context, "Invalid email or password!", Colors.red, Icons.error);
      } else if (response.statusCode == 403) {
        _showCustomSnackbar(context, "User is inactive. Contact admin.",
            Colors.red, Icons.block);
      } else {
        _showCustomSnackbar(
            context, "Login failed. Try again!", Colors.red, Icons.warning);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showCustomSnackbar(
          context,
          "No internet connection. Check your network.",
          Colors.orange,
          Icons.wifi_off);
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

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        exit(0); // ✅ Closes the app
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          leading: GestureDetector(
            onTap: () => exit(0),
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
          actions: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ConfigScreen()),
                );
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: SvgPicture.asset(
                  "assets/icons/setting.svg", // Replace with your right side SVG path
                  width: 20,
                  height: 20,
                  colorFilter: const ColorFilter.mode(
                      Color(0xFF1B1E28), BlendMode.srcIn),
                ),
              ),
            ),
          ],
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
                    Image.asset(
                      'assets/images/vv.png', // Replace with your logo path
                      height: 35,
                    ),
                    const SizedBox(height: 30),
                    Text(
                      "Login now",
                      style: GoogleFonts.urbanist(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Please sign in to continue our app",
                      style: GoogleFonts.urbanist(
                        fontSize: 16,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 30),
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
                                r'^[a-zA-Z0-9]+([._-][a-zA-Z0-9]+)*@[a-zA-Z0-9-]+\.[a-zA-Z]{2,}$')
                            .hasMatch(value)) {
                          return 'Please enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 15),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_isPasswordVisible,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        hintText: "Password",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isPasswordVisible
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.grey,
                          ),
                          onPressed: () {
                            setState(() {
                              _isPasswordVisible = !_isPasswordVisible;
                            });
                          },
                        ),
                      ),
                      cursorColor: Colors.black,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        } else if (value.length < 6) {
                          return 'Password must be at least 6 characters';
                        } else if (!RegExp(r'[A-Z]').hasMatch(value)) {
                          return 'Password must contain at least 1 uppercase letter';
                        } else if (!RegExp(r'[a-z]').hasMatch(value)) {
                          return 'Password must contain at least 1 lowercase letter';
                        } else if (!RegExp(r'\d').hasMatch(value)) {
                          return 'Password must contain at least 1 number';
                        } else if (!RegExp(r'[@$!%*?&]').hasMatch(value)) {
                          return 'Password must contain at least 1 special character (@\$!%*?&)';
                        }
                        return null; // ✅ Password is valid
                      },
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const ForgetpasswordScreen()));
                        },
                        child: Text(
                          "Forgot Password?",
                          style: GoogleFonts.urbanist(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF01c030),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _isLoading ? null : _login,
                        child: _isLoading
                            ? const CircularProgressIndicator(
                                color: Colors.white)
                            : Text("Login",
                                style: GoogleFonts.urbanist(
                                    fontSize: 16, color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don’t have an account?",
                          style: GoogleFonts.urbanist(
                            fontSize: 14,
                            color: Colors.black,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        const SignupScreen()));
                          },
                          child: Text(
                            "Sign up",
                            style: GoogleFonts.urbanist(
                              fontSize: 14,
                              color: const Color(0xFF01c030),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 50),
                    Text(
                      "Follow Us on",
                      style: GoogleFonts.urbanist(
                        fontSize: 14,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => _launchURL(
                            'https://www.facebook.com/pappu.bacha.96995',
                          ),
                          child: Image.asset(
                            "assets/social/facebook.png",
                            height: 40,
                          ),
                        ),
                        const SizedBox(width: 20),
                        GestureDetector(
                          onTap: () => _launchURL(
                            'https://www.instagram.com/muhammad_daniyal_007/#',
                          ),
                          child: Image.asset(
                            "assets/social/insta.png",
                            height: 40,
                          ),
                        ),
                        const SizedBox(width: 20),
                        GestureDetector(
                          onTap: () => _launchURL(
                            'https://www.linkedin.com/in/muhammad-daniyal-mughal-85b072277',
                          ),
                          child: Image.asset(
                            "assets/social/linkedin.png",
                            height: 40,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      print("Could not launch $url");
    }
  }
}
