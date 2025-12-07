import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class ContactUsScreen extends StatelessWidget {
  List<Map<String, String>> socialMedia = [
    {
      "icon": "assets/social/facebook.png",
      "name": "Facebook",
      "url": "https://www.facebook.com/pappu.bacha.96995"
    },
    {
      "icon": "assets/social/insta.png",
      "name": "Instagram",
      "url": "https://www.instagram.com/muhammad_daniyal_007/#"
    },
    {
      "icon": "assets/social/linkedin.png",
      "name": "LinkedIn",
      "url": "https://www.linkedin.com/in/muhammad-daniyal-mughal-85b072277"
    },
    {
      "icon": "assets/social/whatsapp.png",
      "name": "WhatsApp",
      "url": "whatsapp"
    }, // Special case
  ];

  ContactUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Soft green background
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "Contact Us",
          style: GoogleFonts.urbanist(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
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
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 5),
              Text(
                "Don’t hesitate to contact us whether you have a suggestion on our improvement, a complaint to discuss or an issue to solve.",
                style: GoogleFonts.urbanist(
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 20),

              /// **Call & Email Section**
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _contactOption(
                    Icons.phone,
                    "Call us",
                    "Our team is on the line\nMon-Fri • 9-17",
                    () => _launchURL("tel:+923309314667"),
                  ),
                  const SizedBox(width: 10),
                  _contactOption(
                    Icons.email,
                    "Email us",
                    "Our team is online\nMon-Fri • 9-17",
                    () => _launchURL("mailto:vigilantvoyage@gmail.com"),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              /// **Social Media Section**
              Text(
                "Contact us in Social Media",
                style: GoogleFonts.urbanist(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 10),

              /// **Social Media List**
              Expanded(
                child: ListView.builder(
                  itemCount: socialMedia.length,
                  itemBuilder: (context, index) {
                    final item = socialMedia[index];

                    return _socialMediaCard(
                      item["icon"]!,
                      item["name"]!,
                      item["url"] == "whatsapp"
                          ? _launchWhatsApp
                          : () => _launchURL(item["url"]!),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// **Widget for Call & Email Options**
  Widget _contactOption(
      IconData icon, String title, String description, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFdbf4db),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade300, width: 1),
          ),
          child: Column(
            children: [
              Icon(icon, size: 30, color: Colors.black),
              const SizedBox(height: 8),
              Text(
                title,
                style: GoogleFonts.urbanist(
                    fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 5),
              Text(
                description,
                textAlign: TextAlign.center,
                style:
                    GoogleFonts.urbanist(fontSize: 12, color: Colors.black87),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// **Widget for Social Media Card**
  Widget _socialMediaCard(String iconPath, String name, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFdbf4db),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300, width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Image.asset(iconPath, width: 30, height: 30),
                const SizedBox(width: 10),
                Text(
                  name,
                  style: GoogleFonts.urbanist(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Icon(Icons.link, size: 18, color: Colors.black54),
          ],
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

  void _launchWhatsApp() async {
    const String phoneNumber = '+923309314667';
    const String whatsappUrl = "whatsapp://send?phone=$phoneNumber";

    try {
      if (await canLaunch(whatsappUrl)) {
        await launch(whatsappUrl);
      } else {
        const String webWhatsappUrl = "https://wa.me/$phoneNumber";
        await launch(webWhatsappUrl);
      }
    } catch (e) {
      print("Error launching WhatsApp: $e");
    }
  }
}
