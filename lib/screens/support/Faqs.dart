import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class FAQScreen extends StatefulWidget {
  const FAQScreen({super.key});

  @override
  _FAQScreenState createState() => _FAQScreenState();
}

class _FAQScreenState extends State<FAQScreen> {
  final List<Map<String, String>> faqs = [
    {
      "question": "What is Vigilant Voyage?",
      "answer":
          "Vigilant Voyage is an AI-powered driver monitoring app designed to detect drowsiness, distractions, and ensure road safety."
    },
    {
      "question": "How does the app detect drowsiness?",
      "answer":
          "The app uses your smartphone's camera and AI algorithms to analyze facial expressions and detect signs of drowsiness."
    },
    {
      "question": "Does the app work offline?",
      "answer":
          "Some features, like basic monitoring, work offline, but real-time alerts and emergency notifications require an internet connection."
    },
    {
      "question": "Is my data secure?",
      "answer":
          "Yes, we prioritize your privacy. All data is encrypted and stored securely with strict access controls."
    }
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "FAQs",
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
            child: const Icon(
              Icons.arrow_back,
              color: Colors.black,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView.builder(
                  itemCount: faqs.length,
                  itemBuilder: (context, index) {
                    return _faqExpansionTile(
                        faqs[index]["question"]!, faqs[index]["answer"]!);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _faqExpansionTile(String question, String answer) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFdbf4db),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300, width: 1),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        iconColor: Colors.black,
        collapsedIconColor: Colors.black,
        title: Text(
          question,
          style: GoogleFonts.urbanist(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Text(
              answer,
              style: GoogleFonts.urbanist(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
