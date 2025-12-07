import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Map<String, dynamic>> warnings = [];
  Timer? _timer;
  bool _hasNetworkError = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchWarnings();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Start auto-refresh every 3 seconds
  void _startAutoRefresh() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _fetchWarnings();
    });
  }

  /// Fetch warnings from API
  Future<void> _fetchWarnings() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno'); // Get sno as an integer
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (port == null) {
        setState(() {
          _hasNetworkError = true;
          _errorMessage = 'Configuration error';
        });
        return;
      }

      final url = Uri.parse("http://$ip:$port/api/auth/warnings/user/$sno");
      print('🌐 Fetching warnings from: $url');

      final response = await http.get(url);

      print('📡 Warnings API Response:');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final warningsList = responseData['warnings'] as List<dynamic>;

        List<Map<String, dynamic>> fetchedWarnings =
            warningsList.map((warning) {
          return {
            'id': warning['id'],
            'alert_type': warning['alert_type']?.toString() ?? '',
            'created_at': warning['created_at']?.toString() ?? '',
          };
        }).toList();

        if (mounted) {
          setState(() {
            warnings = fetchedWarnings;
            _hasNetworkError = false;
            _errorMessage = '';
          });
        }
      } else if (response.statusCode == 500) {
        setState(() {
          _hasNetworkError = true;
          _errorMessage = 'Server error. Please try again later.';
        });
      } else {
        setState(() {
          _hasNetworkError = true;
          _errorMessage = 'Server error';
        });
      }
    } catch (e) {
      print('❌ Warnings API Error: $e');
      setState(() {
        _hasNetworkError = true;
        _errorMessage = 'Network error';
      });
    }
  }

  /// Format date and time
  String _formatDateTime(String dateTimeString) {
    try {
      DateTime dateTime = DateTime.parse(dateTimeString);
      return DateFormat('MMM dd, yyyy • hh:mm a').format(dateTime);
    } catch (e) {
      return dateTimeString;
    }
  }

  /// Build error state widget
  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 35,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 20),
          Text(
            _errorMessage,
            style: GoogleFonts.urbanist(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Build empty state widget
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none,
            size: 35,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 20),
          Text(
            'No warnings found',
            style: GoogleFonts.urbanist(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      /// **AppBar Without Back Button**
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          "Activity & Warnings",
          style: GoogleFonts.urbanist(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        automaticallyImplyLeading: false,
      ),

      /// **Conditional Body Content**
      body: SafeArea(
        child: _hasNetworkError
            ? _buildErrorState()
            : warnings.isEmpty
                ? _buildEmptyState()
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: warnings.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFdbf4db),
                                  borderRadius: BorderRadius.circular(50),
                                  border: Border.all(
                                      color: Colors.grey.shade300, width: 1),
                                ),
                                child: Row(
                                  children: [
                                    /// **Bell Icon**
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF01c030),
                                        shape: BoxShape.circle,
                                      ),
                                      child: SvgPicture.asset(
                                        "assets/icons/notifi.svg",
                                        width: 25,
                                        height: 25,
                                        colorFilter: const ColorFilter.mode(
                                            Colors.white, BlendMode.srcIn),
                                      ),
                                    ),
                                    const SizedBox(width: 15),

                                    /// **Warning Text**
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            warnings[index]['alert_type'] ?? '',
                                            style: GoogleFonts.urbanist(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF1B1E28),
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            _formatDateTime(warnings[index]
                                                    ['created_at'] ??
                                                ''),
                                            style: GoogleFonts.urbanist(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w400,
                                              color: const Color(0xFF1B1E28),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8)
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
