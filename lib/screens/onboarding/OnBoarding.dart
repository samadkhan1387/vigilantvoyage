import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vigilantvoyage/screens/auth/Login.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  _OnboardingScreenState createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> onboardingData = [
    {
      "image": "assets/images/onboard.png",
      "title": [
        {"text": "Stay Alert, Stay ", "color": Colors.black},
        {"text": "Safe", "color": const Color(0xFF01c030)},
      ],
      "description": "Monitor your driving behavior with real-time alerts to avoid distractions and drowsiness."
    },
    {
      "image": "assets/images/onboard1.png",
      "title": [
        {"text": "Emergency ", "color": Colors.black},
        {"text": "Assistance", "color": const Color(0xFF01c030)},
        {"text": " at Your Fingertips", "color": Colors.black},
      ],
      "description": "In case of emergencies, Vigilant Voyage notifies your contacts and provides critical updates."
    },
    {
      "image": "assets/images/onboard2.png",
      "title": [
        {"text": "Analyze and Improve Your ", "color": Colors.black},
        {"text": "Driving", "color": const Color(0xFF01c030)},
      ],
      "description": "Get insights into your driving habits and tips to stay safe on the road."
    }
  ];

  void _onSkip() {
    _controller.jumpToPage(onboardingData.length - 1);
  }

  void _onNext() {
    if (_currentPage < onboardingData.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
    } else {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (context) => const LoginScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _controller,
                    itemCount: onboardingData.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentPage = index;
                      });
                    },
                    physics: const ClampingScrollPhysics(),
                    itemBuilder: (context, index) {
                      return Column(
                        children: [
                          Container(
                            height: MediaQuery.of(context).size.height * 0.58,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              image: DecorationImage(
                                image: AssetImage(onboardingData[index]["image"]!),
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                              ),
                              borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(25),
                                bottomRight: Radius.circular(25),
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              children: [
                                RichText(
                                  textAlign: TextAlign.center,
                                  text: TextSpan(
                                    children: onboardingData[index]["title"].map<InlineSpan>((part) {
                                      return TextSpan(
                                        text: part["text"],
                                        style: GoogleFonts.urbanist(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w500,
                                          color: part["color"],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  onboardingData[index]["description"]!,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.urbanist(fontSize: 17, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  Positioned(
                    top: 60,
                    right: 20,
                    child: GestureDetector(
                      onTap: _onSkip,
                      child: const Text(
                        "Skip",
                        style: TextStyle(fontSize: 15, color: Colors.white,),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                onboardingData.length,
                    (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: _currentPage == index ? 32 : 10,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _currentPage == index ? const Color(0xFF01c030) : Colors.grey,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF01c030),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _onNext,
                  child: Text(
                    _currentPage == onboardingData.length - 1 ? "Next" : "Get Started",
                    style: const TextStyle(fontSize: 15, color: Colors.white,),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
