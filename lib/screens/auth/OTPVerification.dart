import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:vigilantvoyage/screens/auth/NewPassword.dart';

class OtpverificationScreen extends StatefulWidget {
  final String email;
  const OtpverificationScreen({super.key, required this.email});

  @override
  _OtpverificationScreenState createState() => _OtpverificationScreenState();
}

class _OtpverificationScreenState extends State<OtpverificationScreen> {
  final TextEditingController _otpController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  int _secondsRemaining = 60;
  late Timer _timer;
  bool _isResendEnabled = false;
  bool _isLoading = false; // ✅ Track OTP verification loading
  bool _isLoadingResend = false; // ✅ Track Resend OTP loading

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _isResendEnabled = false;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() {
          _secondsRemaining--;
        });
      } else {
        _timer.cancel();
        setState(() {
          _isResendEnabled = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _verifyOTP() async {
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

    final String apiUrl = "http://$ip:$port/api/auth/verify-otp";
    final Map<String, dynamic> requestBody = {
      "email": widget.email,
      "otp": _otpController.text,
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
            "✅ OTP verified successfully", Colors.green, Icons.check_circle);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => NewpasswordScreen(email: widget.email),
          ),
        );
      } else if (response.statusCode == 400) {
        _showCustomSnackbar(
            "Invalid OTP. Please try again.", Colors.red, Icons.error);
      } else {
        _showCustomSnackbar(
            "Something went wrong! Try again.", Colors.red, Icons.warning);
      }
    } catch (e) {
      setState(() {
        _isLoading = false; // ✅ Hide loading on error
      });
      _showCustomSnackbar("No internet connection. Check your network.",
          Colors.orange, Icons.wifi_off);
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

  /// **Resend OTP API**
  Future<void> _resendOTP() async {
    setState(() {
      _isLoadingResend = true; // ✅ Show loader on resend button
      _isResendEnabled = false;
    });
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    if (ip == null || port == null) {
      setState(() {
        _isLoadingResend = false;
        _isResendEnabled = true;
      });
      _showCustomSnackbar("IP or Port not configured. Please configure in Settings.",
          Colors.red, Icons.error);
      return;
    }

    final String apiUrl = "http://$ip:$port/api/auth/request-otp";
    final Map<String, dynamic> requestBody = {
      "email": widget.email,
    };

    try {
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );

      setState(() {
        _isLoadingResend = false; // ✅ Hide loader
      });

      if (response.statusCode == 200) {
        _showCustomSnackbar(
            "OTP resent successfully!", Colors.green, Icons.check_circle);
        _secondsRemaining = 60;
        _startTimer();
      } else {
        _showCustomSnackbar(
            "Failed to resend OTP. Try again.", Colors.red, Icons.error);
        setState(() {
          _isResendEnabled = true; // ✅ Enable button if failed
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingResend = false; // ✅ Hide loader
        _isResendEnabled = true; // ✅ Enable button
      });
      _showCustomSnackbar("No internet connection. Check your network.",
          Colors.orange, Icons.wifi_off);
    }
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
            padding:
                const EdgeInsets.all(8), // Added padding for better touch area
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(100),
            ),
            child: SvgPicture.asset(
              "assets/icons/left.svg", // Ensure the correct file path
              width: 20, // Adjusted icon size
              height: 20, // Adjusted icon size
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
                    "OTP Verification?",
                    style: GoogleFonts.urbanist(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      "Enter the OTP Verification Code Sent to Your Email",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.urbanist(
                        fontSize: 16,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 25),
                  Pinput(
                    controller: _otpController,
                    length: 6,
                    defaultPinTheme: PinTheme(
                      width: 60,
                      height: 50,
                      textStyle: GoogleFonts.urbanist(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    "Remaining : 00:${_secondsRemaining.toString().padLeft(2, '0')}",
                    style: GoogleFonts.urbanist(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isResendEnabled
                              ? _resendOTP
                              : null, // ✅ Disable when waiting
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.grey),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: _isLoadingResend
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Color(0xFF01c030),
                                  ),
                                ) // ✅ Show loader inside button
                              : Text(
                                  "Resend",
                                  style: GoogleFonts.urbanist(
                                    fontSize: 16,
                                    color: _isResendEnabled
                                        ? Colors.black
                                        : Colors.grey,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoading
                              ? null
                              : _verifyOTP, // ✅ Disable button when loading
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF01c030),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: _isLoading
                              ? const CircularProgressIndicator(
                                  color: Colors.white) // ✅ Show loader
                              : Text("Verify",
                                  style: GoogleFonts.urbanist(
                                      fontSize: 16, color: Colors.white)),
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
    );
  }
}
