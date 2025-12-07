import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _refreshTimer;
  bool _isSending = false;
  bool _isLoadingMessages = true;

  final List<_ChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _fetchMessages();
    _startAutoRefresh();
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
        const Duration(seconds: 1), (_) => _fetchMessages(showLoader: false));
  }

  Future<void> _fetchMessages({bool showLoader = true}) async {
    if (showLoader) {
      setState(() {
        _isLoadingMessages = true;
      });
    }

    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('ipAddress');
    final port = prefs.getString('port');
    final senderSno = prefs.getInt('sno');

    if (ip == null || port == null || senderSno == null) {
      _showSnackbar("IP/Port or User ID missing. Please login again.");
      if (showLoader) {
        setState(() {
          _isLoadingMessages = false;
        });
      }
      return;
    }

    final url = Uri.parse("http://$ip:$port/api/auth/chat/messages/$senderSno");

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> messageList = data['messages'] ?? [];

        final parsedMessages = messageList
            .map((item) => _ChatMessage(
                  text: item['message'] ?? '',
                  isUser:
                      (item['sender_role'] ?? '').toString().toLowerCase() ==
                          'user',
                  timestamp: DateTime.tryParse(item['created_at'] ?? '') ??
                      DateTime.now(),
                ))
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

        setState(() {
          _messages
            ..clear()
            ..addAll(parsedMessages);
        });

        _scrollToBottom();
      } else {
        _showSnackbar("Failed to load chat history.");
      }
    } catch (e) {
      _showSnackbar("No internet connection. Check your network.");
    } finally {
      if (mounted) {
        if (showLoader) {
          setState(() {
            _isLoadingMessages = false;
          });
        }
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('ipAddress');
    final port = prefs.getString('port');
    final senderSno = prefs.getInt('sno');

    if (ip == null || port == null || senderSno == null) {
      _showSnackbar("IP/Port or User ID missing. Please login again.");
      return;
    }

    final url = Uri.parse("http://$ip:$port/api/auth/chat/send");

    setState(() {
      _isSending = true;
    });

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"sender_sno": senderSno, "message": text}),
      );

      if (response.statusCode == 200) {
        setState(() {
          _messageController.clear();
        });
        await _fetchMessages(showLoader: false);
      } else {
        _showSnackbar("Failed to send message. Please try again.");
      }
    } catch (e) {
      _showSnackbar("No internet connection. Check your network.");
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0x1101c030),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.support_agent,
                        color: Color(0xFF01c030)),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Chat Support",
                        style: GoogleFonts.urbanist(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        "Typically replies within minutes",
                        style: GoogleFonts.urbanist(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _isLoadingMessages
                  ? const Center(
                      child: CircularProgressIndicator(
                      color: const Color(0xFF01c030),
                    ))
                  : _messages.isEmpty
                      ? Center(
                          child: Text(
                            "No messages yet. Start the conversation!",
                            style: GoogleFonts.urbanist(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final message = _messages[index];
                            return Align(
                              alignment: message.isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.75,
                                ),
                                decoration: BoxDecoration(
                                  color: message.isUser
                                      ? const Color(0xFF01c030)
                                      : Colors.grey.shade100,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomLeft: Radius.circular(
                                        message.isUser ? 16 : 4),
                                    bottomRight: Radius.circular(
                                        message.isUser ? 4 : 16),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: message.isUser
                                      ? CrossAxisAlignment.end
                                      : CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      message.text,
                                      style: GoogleFonts.urbanist(
                                        color: message.isUser
                                            ? Colors.white
                                            : Colors.black,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatTimestamp(message.timestamp),
                                      style: GoogleFonts.urbanist(
                                        fontSize: 11,
                                        color: message.isUser
                                            ? Colors.white70
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 08, 16, 08),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _messageController,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                cursorColor: const Color(0xFF01c030),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: "Type a message...",
                  hintStyle: GoogleFonts.urbanist(
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  _isSending ? Colors.grey : const Color(0xFF01c030),
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(14),
            ),
            onPressed: _isSending ? null : _sendMessage,
            child: _isSending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.send, color: Colors.white, size: 20),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime time) {
    return DateFormat('MMM dd · hh:mm a').format(time);
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.urbanist(color: Colors.white),
        ),
        backgroundColor: Colors.black87,
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  _ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}
