import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  List<MediaFile> mediaFiles = [];
  bool isLoading = true;
  String? errorMessage;
  Timer? _refreshTimer;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _fetchMediaFiles();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (mounted && !_isRefreshing) {
        _refreshMediaFiles();
      }
    });
  }

  Future<void> _fetchMediaFiles() async {
    try {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });

      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      // Make API call
      final response = await http.get(
        Uri.parse('http://$ip:$port/api/auth/media/user/$sno'),
        headers: {
          'Content-Type': 'application/json',
        },
      );

      print('📱 Gallery API Response Status: ${response.statusCode}');
      print('📱 Gallery API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        final List<dynamic> mediaList = data['media'] ?? [];

        setState(() {
          mediaFiles =
              mediaList.map((item) => MediaFile.fromJson(item)).toList();
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = 'Failed to load videos: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading videos: $e';
        isLoading = false;
      });
      print('❌ Gallery API Error: $e');
    }
  }

  Future<void> _refreshMediaFiles() async {
    if (_isRefreshing) return;

    try {
      _isRefreshing = true;
      print('🔄 Auto-refreshing media files...');

      // Get sno from SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      // Make API call
      final response = await http.get(
        Uri.parse('http://$ip:$port/api/auth/media/user/$sno'),
        headers: {
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        final List<dynamic> mediaList = data['media'] ?? [];

        // Check if the list has changed
        List<MediaFile> newMediaFiles =
            mediaList.map((item) => MediaFile.fromJson(item)).toList();

        // Only update if the list has changed
        if (_hasMediaListChanged(newMediaFiles)) {
          if (mounted) {
            setState(() {
              mediaFiles = newMediaFiles;
              errorMessage = null;
            });
            print('✅ Media files updated (${newMediaFiles.length} videos)');
          }
        } else {
          print('📱 No new videos found');
        }
      } else {
        print('❌ Auto-refresh failed with status: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Auto-refresh error: $e');
    } finally {
      _isRefreshing = false;
    }
  }

  bool _hasMediaListChanged(List<MediaFile> newMediaFiles) {
    if (mediaFiles.length != newMediaFiles.length) {
      return true;
    }

    for (int i = 0; i < mediaFiles.length; i++) {
      if (mediaFiles[i].id != newMediaFiles[i].id) {
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Text(
              "Gallery",
              style: GoogleFonts.urbanist(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(width: 8),
            if (_isRefreshing)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF01c030),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _fetchMediaFiles,
            icon: Icon(
              Icons.refresh,
              color: Colors.grey.shade700,
            ),
            tooltip: 'Refresh',
          ),
        ],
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
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF01c030),
                ),
              )
            : errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.red.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          errorMessage!,
                          style: GoogleFonts.urbanist(
                            fontSize: 16,
                            color: Colors.red.shade600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _fetchMediaFiles,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF01c030),
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            'Retry',
                            style: GoogleFonts.urbanist(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : mediaFiles.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.video_library_outlined,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No videos found',
                              style: GoogleFonts.urbanist(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Your emergency videos will appear here',
                              style: GoogleFonts.urbanist(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                          itemCount: mediaFiles.length,
                          itemBuilder: (context, index) {
                            return _buildVideoThumbnail(mediaFiles[index]);
                          },
                        ),
                      ),
      ),
    );
  }

  Widget _buildVideoThumbnail(MediaFile mediaFile) {
    return GestureDetector(
      onTap: () => _playVideo(mediaFile),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Video thumbnail placeholder
              Container(
                color: Colors.grey.shade200,
                child: const Icon(
                  Icons.play_circle_outline,
                  size: 48,
                  color: Color(0xFF01c030),
                ),
              ),
              // Play button overlay
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        mediaFile.originalName,
                        style: GoogleFonts.urbanist(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _formatFileSize(mediaFile.fileSize),
                        style: GoogleFonts.urbanist(
                          fontSize: 8,
                          color: Colors.grey.shade300,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Play icon
              const Center(
                child: Icon(
                  Icons.play_circle_filled,
                  size: 48,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _playVideo(MediaFile mediaFile) async {
    try {
      // Get IP and port from SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null || port == null) {
        print('❌ IP or Port not found in SharedPreferences');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'IP or Port not configured. Please configure in Settings.',
                style: GoogleFonts.urbanist(),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Construct full video URL
      String fullVideoUrl = 'http://$ip:$port${mediaFile.fileUrl}';
      print('📱 Playing video: $fullVideoUrl');

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VideoPlayerScreen(
              videoUrl: fullVideoUrl,
              videoTitle: mediaFile.originalName,
            ),
          ),
        );
      }
    } catch (e) {
      print('❌ Error playing video: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error opening video: $e',
              style: GoogleFonts.urbanist(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showVideoInfoDialog(MediaFile mediaFile) async {
    // Get IP and port from SharedPreferences
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? ip = prefs.getString('ipAddress');
    String? port = prefs.getString('port');

    String fullVideoUrl = 'http://$ip:$port${mediaFile.fileUrl}';

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Video Information',
            style: GoogleFonts.urbanist(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Name: ${mediaFile.originalName}',
                style: GoogleFonts.urbanist(fontSize: 14),
              ),
              const SizedBox(height: 8),
              Text(
                'Size: ${_formatFileSize(mediaFile.fileSize)}',
                style: GoogleFonts.urbanist(fontSize: 14),
              ),
              const SizedBox(height: 8),
              Text(
                'Full URL: $fullVideoUrl',
                style: GoogleFonts.urbanist(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Close',
                style: GoogleFonts.urbanist(
                  color: const Color(0xFF01c030),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class MediaFile {
  final int id;
  final int sno;
  final String fileName;
  final String originalName;
  final int fileSize;
  final String mimeType;
  final String fileUrl;
  final String createdAt;
  final String updatedAt;
  final User user;

  MediaFile({
    required this.id,
    required this.sno,
    required this.fileName,
    required this.originalName,
    required this.fileSize,
    required this.mimeType,
    required this.fileUrl,
    required this.createdAt,
    required this.updatedAt,
    required this.user,
  });

  factory MediaFile.fromJson(Map<String, dynamic> json) {
    return MediaFile(
      id: json['id'],
      sno: json['sno'],
      fileName: json['fileName'],
      originalName: json['originalName'],
      fileSize: json['fileSize'],
      mimeType: json['mimeType'],
      fileUrl: json['fileUrl'],
      createdAt: json['createdAt'],
      updatedAt: json['updatedAt'],
      user: User.fromJson(json['user']),
    );
  }
}

class User {
  final String name;
  final String email;

  User({
    required this.name,
    required this.email,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      name: json['name'],
      email: json['email'],
    );
  }
}

class VideoPlayerScreen extends StatefulWidget {
  final String videoUrl;
  final String videoTitle;

  const VideoPlayerScreen({
    super.key,
    required this.videoUrl,
    required this.videoTitle,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      print('📱 Initializing video: ${widget.videoUrl}');

      // Validate URL
      final uri = Uri.parse(widget.videoUrl);
      if (!uri.hasScheme || (!uri.scheme.startsWith('http'))) {
        throw Exception('Invalid video URL format');
      }

      _controller = VideoPlayerController.networkUrl(
        uri,
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: false,
        ),
      );

      // Add error listener before initialization
      _controller!.addListener(_videoListener);

      await _controller!.initialize();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _isInitialized = true;
        });
        await _controller!.play();
        _controller!.setLooping(false);
        print('✅ Video initialized and playing');
      }
    } on PlatformException catch (e) {
      print('❌ Platform exception: ${e.code} - ${e.message}');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = 'Video playback error: ${e.message ?? e.code}';
        });
      }
    } catch (e) {
      print('❌ Error initializing video: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = e.toString().contains('PlatformException')
              ? 'Video format not supported or network error'
              : e.toString();
        });
      }
    }
  }

  void _videoListener() {
    if (_controller != null && _controller!.value.hasError) {
      print('❌ Video player error: ${_controller!.value.errorDescription}');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage =
              _controller!.value.errorDescription ?? 'Unknown video error';
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    super.dispose();
  }

  void _openInExternalBrowser() async {
    try {
      print('📱 Opening video in external browser: ${widget.videoUrl}');
      if (await canLaunchUrl(Uri.parse(widget.videoUrl))) {
        await launchUrl(
          Uri.parse(widget.videoUrl),
          mode: LaunchMode.externalApplication,
        );
        print('✅ Video opened in external browser');
      } else {
        print('❌ Cannot open video in external browser');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Cannot open video in browser',
                style: GoogleFonts.urbanist(),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error opening video in external browser: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: $e',
              style: GoogleFonts.urbanist(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _retryVideo() {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = null;
      _isInitialized = false;
    });
    _controller?.dispose();
    _initializeVideo();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Text(
          widget.videoTitle,
          style: GoogleFonts.urbanist(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(100),
            ),
            child: const Icon(
              Icons.arrow_back,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        // Removed "Open in Browser" button - videos play in-app
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF01c030),
                ),
              )
            : _hasError
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Failed to load video',
                          style: GoogleFonts.urbanist(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            _errorMessage ?? 'Unknown error',
                            style: GoogleFonts.urbanist(
                              fontSize: 14,
                              color: Colors.grey.shade300,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _retryVideo,
                          icon: const Icon(Icons.refresh),
                          label: Text(
                            'Retry',
                            style: GoogleFonts.urbanist(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF01c030),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                        ),
                        // Removed "Open in Browser" button - videos play in-app
                      ],
                    ),
                  )
                : _isInitialized &&
                        _controller != null &&
                        _controller!.value.isInitialized
                    ? Center(
                        child: AspectRatio(
                          aspectRatio:
                              9 / 16, // Fixed 16:9 aspect ratio for mobile
                          child: VideoPlayer(_controller!),
                        ),
                      )
                    : const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF01c030),
                        ),
                      ),
      ),
    );
  }
}
