import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';


class EmergencyContacts extends StatefulWidget {
  const EmergencyContacts({super.key});

  @override
  _EmergencyContactsState createState() => _EmergencyContactsState();
}

class _EmergencyContactsState extends State<EmergencyContacts> {
  List<Map<String, dynamic>> contacts = [];

  Timer? _timer;
  bool _hasNetworkError = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchEmergencyContacts();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Start auto-refresh timer every 3 seconds
  void _startAutoRefresh() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _fetchEmergencyContacts();
    });
  }

  /// Fetch emergency contacts from API
  Future<void> _fetchEmergencyContacts() async {
    print('🚀 Starting to fetch emergency contacts...');

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      final url =
          Uri.parse("http://$ip:$port/api/auth/emergency-contact/user/$sno");
      print('🌐 Making GET request to: $url');

      final response = await http.get(
        url,
        headers: {"Content-Type": "application/json"},
      );

      print('📡 Response received:');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');

      if (response.statusCode == 200) {
        print('✅ Success! Parsing response...');

        try {
          final responseData = jsonDecode(response.body);
          final List<dynamic> contactsData = responseData['contacts'] ?? [];

          print('📋 Parsed Contacts Data: $contactsData');
          print('📊 Total Contacts: ${responseData['totalContacts'] ?? 0}');
          print('📈 Remaining Slots: ${responseData['remainingSlots'] ?? 0}');

          // Convert API response to our UI format
          List<Map<String, dynamic>> fetchedContacts =
              contactsData.map<Map<String, dynamic>>((contact) {
            String name = contact['savedcontactname']?.toString() ?? '';
            // Capitalize first letter of each word in the name
            name = name
                .split(' ')
                .map((word) => word.isNotEmpty
                    ? word[0].toUpperCase() + word.substring(1).toLowerCase()
                    : '')
                .join(' ');

            return {
              'id': contact['id'],
              'name': name,
              'phone': contact['phone_number']?.toString() ?? '',
              'email': contact['email']?.toString() ?? '',
            };
          }).toList();

          print('🔄 Converted Contacts for UI: $fetchedContacts');

          // Update contacts from API
          if (mounted) {
            setState(() {
              contacts = fetchedContacts;
              _hasNetworkError = false;
              _errorMessage = '';
            });
            print('🎯 UI updated with ${fetchedContacts.length} contacts');
          }
        } catch (parseError) {
          print('❌ JSON Parse Error: $parseError');
          if (mounted) {
            setState(() {
              _hasNetworkError = true;
              _errorMessage = 'Invalid response format.';
            });
          }
        }
      } else {
        print('❌ Server Error: Status ${response.statusCode}');
        if (mounted) {
          setState(() {
            _hasNetworkError = true;
            _errorMessage = 'Server error. Please try again.';
          });
        }
      }
    } catch (e) {
      print('❌ Network/General Error: $e');
      print('Error Type: ${e.runtimeType}');
      if (mounted) {
        setState(() {
          _hasNetworkError = true;
          _errorMessage = 'Network error. Check your connection.';
        });
      }
    }

    print('🏁 Finished fetching emergency contacts');
  }

  /// Save emergency contact via API
  Future<bool> _saveEmergencyContact(
      String name, String phone, String email) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null || port == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'IP or Port not configured. Please configure in Settings.',
              style: GoogleFonts.urbanist(),
            ),
            backgroundColor: Colors.red,
          ),
        );
        return false;
      }

      final url = Uri.parse("http://$ip:$port/api/auth/emergency-contact/save");
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          'sno': sno,
          'savedcontactname': name,
          'phone_number': phone,
          'email': email,
        }),
      );
      print(response.body);

      if (response.statusCode == 201) {
        _showCustomSnackbar("Emergency contact saved successfully!",
            Colors.green, Icons.check_circle);
        // Refresh the contacts list immediately
        _fetchEmergencyContacts();
        return true;
      } else if (response.statusCode == 400) {
        _showCustomSnackbar(
            "Failed to save contact", Colors.red, Icons.warning);
        return false;
      } else if (response.statusCode == 500) {
        _showCustomSnackbar(
            "Something went wrong! Try again.", Colors.red, Icons.warning);
        return false;
      } else {
        _showCustomSnackbar(
            "Failed to save contact. Try again.", Colors.red, Icons.error);
        return false;
      }
    } catch (e) {
      _showCustomSnackbar("No internet connection. Check your network.",
          Colors.orange, Icons.wifi_off);
      return false;
    }
  }

  /// Show custom snackbar with consistent styling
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
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// Show delete confirmation dialog
  void _showDeleteConfirmation(int index) {
    String contactName = contacts[index]["name"]!;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            title: Text(
              "Delete Contact",
              style: GoogleFonts.urbanist(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            content: Text(
              "Are you sure you want to delete $contactName?",
              style: GoogleFonts.urbanist(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  "Cancel",
                  style: GoogleFonts.urbanist(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _deleteContact(index);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  "Delete",
                  style: GoogleFonts.urbanist(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Delete contact via API
  Future<void> _deleteContact(int index) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null || port == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'IP or Port not configured. Please configure in Settings.',
              style: GoogleFonts.urbanist(),
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Get the contact ID from the stored contact data
      int contactId = contacts[index]['id'];

      final url = Uri.parse(
          "http://$ip:$port/api/auth/emergency-contact/delete/$contactId");
      print('🗑️ Making DELETE request to: $url');

      final response = await http.delete(
        url,
        headers: {"Content-Type": "application/json"},
      );

      print('📡 Delete Response:');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');

      if (response.statusCode == 200) {
        _showCustomSnackbar(
            "Contact deleted successfully!", Colors.green, Icons.check_circle);
        // Refresh the contacts list
        _fetchEmergencyContacts();
      } else {
        _showCustomSnackbar(
            "Failed to delete contact. Try again.", Colors.red, Icons.error);
      }
    } catch (e) {
      print('❌ Delete Error: $e');
      _showCustomSnackbar("Network error. Check your connection.",
          Colors.orange, Icons.wifi_off);
    }
  }

  /// Build error state widget
  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_off,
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
            Icons.contact_phone_outlined,
            size: 35,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 20),
          Text(
            'No contacts added',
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

  /// ✅ Show Dialog to Add Contact
  void _showAddContactDialog() {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final emailController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext modalContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final mediaQuery = MediaQuery.of(context);

            OutlineInputBorder inputBorder(Color color) {
              return OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: color, width: 1),
              );
            }

            InputDecoration fieldDecoration({
              required String hint,
              required IconData icon,
            }) {
              return InputDecoration(
                prefixIcon: Icon(icon, color: Colors.grey.shade600),
                hintText: hint,
                filled: true,
                fillColor: Colors.grey.shade100,
                enabledBorder: inputBorder(Colors.transparent),
                focusedBorder: inputBorder(const Color(0xFF01c030)),
                errorBorder: inputBorder(Colors.red.shade400),
                focusedErrorBorder: inputBorder(Colors.red.shade400),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              );
            }

            Future<void> handleSave() async {
              if (isLoading) return;
              if (!formKey.currentState!.validate()) return;

              setSheetState(() => isLoading = true);

              final success = await _saveEmergencyContact(
                nameController.text.trim(),
                phoneController.text.trim(),
                emailController.text.trim(),
              );

              if (success && context.mounted) {
                Navigator.of(context).pop();
              } else {
                setSheetState(() => isLoading = false);
              }
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: mediaQuery.viewInsets.bottom + 24,
                ),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(maxHeight: mediaQuery.size.height * 0.9),
                  child: Material(
                    borderRadius: BorderRadius.circular(24),
                    clipBehavior: Clip.antiAlias,
                    color: Colors.white,
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                        child: Form(
                          key: formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                            Center(
                              child: Container(
                                width: 44,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              "Add Emergency Contact",
                              style: GoogleFonts.urbanist(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "Keep your trusted circle updated for quick help during emergencies.",
                              style: GoogleFonts.urbanist(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              "Contact Name",
                              style: GoogleFonts.urbanist(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: nameController,
                              enabled: !isLoading,
                              cursorColor: Colors.black,
                              textCapitalization: TextCapitalization.words,
                              decoration: fieldDecoration(
                                hint: "Enter full name",
                                icon: Icons.person_outline,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return "Name is required";
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            Text(
                              "Phone Number",
                              style: GoogleFonts.urbanist(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: phoneController,
                              enabled: !isLoading,
                              cursorColor: Colors.black,
                              keyboardType: TextInputType.phone,
                              decoration: fieldDecoration(
                                hint: "03012345678",
                                icon: Icons.phone_outlined,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return "Phone number is required";
                                }
                                if (value.trim().length < 7) {
                                  return "Enter a valid phone number";
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            Text(
                              "Email Address",
                              style: GoogleFonts.urbanist(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: emailController,
                              enabled: !isLoading,
                              cursorColor: Colors.black,
                              keyboardType: TextInputType.emailAddress,
                              decoration: fieldDecoration(
                                hint: "contact@email.com",
                                icon: Icons.email_outlined,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return "Email address is required";
                                }
                                final emailRegex =
                                    RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                                if (!emailRegex.hasMatch(value.trim())) {
                                  return "Enter a valid email address";
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 28),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: isLoading
                                        ? null
                                        : () => Navigator.of(context).pop(),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      side: BorderSide(
                                          color: Colors.grey.shade300),
                                    ),
                                    child: Text(
                                      "Cancel",
                                      style: GoogleFonts.urbanist(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: handleSave,
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      backgroundColor: const Color(0xFF01c030),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      elevation: 0,
                                    ),
                                    child: isLoading
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                      Colors.white),
                                            ),
                                          )
                                        : Text(
                                            "Save Contact",
                                            style: GoogleFonts.urbanist(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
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
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      /// **AppBar with Plus Button to Add Contact**
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 0,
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
        title: Text(
          "Emergency Contacts",
          style: GoogleFonts.urbanist(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        actions: [
          GestureDetector(
            onTap: _showAddContactDialog,
            child: Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(100),
              ),
              child: SvgPicture.asset(
                "assets/icons/plus.svg", // Ensure correct file path
                width: 20,
                height: 20,
                colorFilter:
                    const ColorFilter.mode(Color(0xFF1B1E28), BlendMode.srcIn),
              ),
            ),
          ),
        ],
      ),

      /// **Scrollable Contact List**
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _hasNetworkError
              ? _buildErrorState()
              : contacts.isEmpty
                  ? _buildEmptyState()
                  : SingleChildScrollView(
                      child: Column(
                        children: [
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: contacts.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFdbf4db),
                                  borderRadius: BorderRadius.circular(100),
                                  border: Border.all(
                                      color: Colors.grey.shade300, width: 1),
                                ),
                                child: Row(
                                  children: [
                                    /// **Phone Icon**
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF01c030),
                                        shape: BoxShape.circle,
                                      ),
                                      child: SvgPicture.asset(
                                        "assets/icons/phone.svg",
                                        width: 25,
                                        height: 25,
                                        colorFilter: const ColorFilter.mode(
                                            Colors.white, BlendMode.srcIn),
                                      ),
                                    ),
                                    const SizedBox(width: 15),

                                    /// **Contact Name & Phone**
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            contacts[index]["name"]!,
                                            style: GoogleFonts.urbanist(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF1B1E28),
                                            ),
                                          ),
                                          const SizedBox(height: 0),
                                          Text(
                                            contacts[index]["phone"]!,
                                            style: GoogleFonts.urbanist(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w400,
                                              color: const Color(0xFF1B1E28),
                                            ),
                                          ),
                                          if ((contacts[index]['email'] ?? '')
                                              .toString()
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 0),
                                            Text(
                                              contacts[index]["email"]!,
                                              style: GoogleFonts.urbanist(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w400,
                                                color: const Color(0xFF1B1E28),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),

                                    /// **Delete Icon**
                                    GestureDetector(
                                      onTap: () => _showDeleteConfirmation(index),
                                      child: Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.delete_outline,
                                          size: 25,
                                          color: Colors.red.shade600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}
