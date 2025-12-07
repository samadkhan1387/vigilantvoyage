import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vigilantvoyage/screens/profile/EditProfile.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "Settings",
          style: GoogleFonts.urbanist(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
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
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: ListView(
            children: [
              SettingsTile(
                icon: Icons.person_outline,
                title: "Edit Profile Details",
                onTap: () {
                  Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const Editprofile()));
                },
              ),
              SettingsTile(
                icon: Icons.alarm,
                title: "Set Dialog Time",
                onTap: () {
                  _showTimeDialog(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ✅ Function to Show Custom Dialog
  void _showTimeDialog(BuildContext context) async {
    TextEditingController timeController = TextEditingController();
    String? errorMessage;

    // Load current timer value
    final prefs = await SharedPreferences.getInstance();
    final currentTimer = prefs.getInt('dialogTimerSeconds') ?? 20;
    timeController.text = currentTimer.toString();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15)),
              backgroundColor: Colors.white,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.75,
                height: 300,
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      "Set Dialog Timer",
                      style: GoogleFonts.urbanist(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Add time in seconds to set the dialog timer.",
                      style: GoogleFonts.urbanist(
                          fontSize: 14, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),

                    /// Numeric Input Field with Validation
                    TextField(
                      controller: timeController,
                      keyboardType: TextInputType.number,
                      cursorColor: Colors.black,
                      decoration: InputDecoration(
                        suffixIcon: const Icon(Icons.timer, color: Colors.grey),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        hintText: "Enter Time in Seconds",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (value) {
                        setState(() {
                          if (value.isEmpty) {
                            errorMessage = "Alert Time is Required!";
                          } else if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
                            errorMessage = "Only Numbers are Allowed!";
                          } else {
                            final intValue = int.tryParse(value);
                            if (intValue == null || intValue < 1) {
                              errorMessage = "Time must be at least 1 second!";
                            } else if (intValue > 300) {
                              errorMessage = "Time cannot exceed 300 seconds!";
                            } else {
                              errorMessage = null;
                            }
                          }
                        });
                      },
                    ),

                    if (errorMessage != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        errorMessage!,
                        style: GoogleFonts.urbanist(
                            fontSize: 14, color: Colors.red),
                      ),
                    ],

                    const SizedBox(height: 20),

                    /// Save Button (Always Enabled)
                    SizedBox(
                      width: 120,
                      height: 45,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: errorMessage != null
                            ? null
                            : () async {
                                if (timeController.text.isNotEmpty &&
                                    errorMessage == null) {
                                  final prefs =
                                      await SharedPreferences.getInstance();
                                  final timerValue =
                                      int.tryParse(timeController.text) ?? 20;
                                  await prefs.setInt(
                                      'dialogTimerSeconds', timerValue);

                                  if (context.mounted) {
                                    Navigator.pop(context);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Center(
                                          child: Text(
                                            "Timer has been set to $timerValue Seconds",
                                            style: GoogleFonts.urbanist(
                                                fontSize: 16,
                                                color: Colors.white),
                                          ),
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                        backgroundColor: Colors.green,
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                  print(
                                      "✅ Timer saved to SharedPreferences: $timerValue seconds");
                                }
                              },
                        child: Text(
                          "Save",
                          style: GoogleFonts.urbanist(
                            fontSize: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// ✅ Reusable Settings Tile Widget
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300, width: 1),
      ),
      child: ListTile(
        leading: Icon(icon, color: Colors.black),
        title: Text(
          title,
          style: GoogleFonts.urbanist(
            fontSize: 16,
            color: Colors.black,
          ),
        ),
        trailing: const Icon(Icons.arrow_forward_ios,
            size: 16, color: Colors.black54),
        onTap: onTap,
      ),
    );
  }
}
