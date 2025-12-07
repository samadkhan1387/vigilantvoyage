import 'dart:async';
import 'dart:convert';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'dart:io';
import 'package:vigilantvoyage/screens/home/EntryPoint.dart';
import 'package:vigilantvoyage/services/google_ai_detection_service.dart';
import 'package:vigilantvoyage/services/audio_service.dart';
import 'package:vigilantvoyage/widgets/detector_painter.dart';

class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key});

  @override
  _DriveScreenState createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription>? cameras;
  GoogleAIDetectionService? _googleAIDetectionService;
  AudioService? _audioService;
  bool _isDetectionActive = false;
  List<Face> _detectedFaces = [];

  // Video recording variables
  bool _isRecording = false;
  String? _currentVideoPath;
  Timer? _recordingTimer;

  // Detection states
  bool _isEyesClosed = false;
  bool _isLookingAway = false;
  bool _isEyesDetected = false;
  bool _isSeatbeltOn = true;
  double _drowsinessProbability = 0.0;
  double _distractionProbability = 0.0;
  double _seatbeltProbability = 1.0;
  double _eyesOnRoadProbability = 1.0;
  bool _waitingForShareRestore = false;
  bool _shouldResumeDetectionAfterRecording = false;
  static const Duration _alertHoldDuration = Duration(seconds: 1);
  static const Duration _perAlertCooldown = Duration(seconds: 10);
  final Map<String, DateTime?> _alertStartTimes = {
    'seatbelt': null,
    'drowsiness': null,
    'eyes_on_road': null,
  };
  final Map<String, DateTime?> _lastAlertTimes = {
    'seatbelt': null,
    'drowsiness': null,
    'eyes_on_road': null,
  };

  // Alert management
  bool _isDialogShowing = false;
  String? _currentAlertType; // Track which type of alert is currently showing
  DateTime? _lastDialogDismissedTime; // Track when last dialog was dismissed
  bool _isFirstCheck =
      true; // Track if this is the first check after detection starts
  static const Duration _dialogCooldownPeriod =
      Duration(seconds: 3); // shorter delay between dialogs

  // Location tracking for emergency contacts
  Position? _lastKnownPosition;
  Timer? _locationUpdateTimer;
  Timer? _cameraHealthCheckTimer;

  // Dialog timer from settings
  int _dialogTimerSeconds = 20;

  // Performance optimization for reduced lag
  int _frameCounter = 0;
  static const int _frameSkipCount =
      3; // Process more frequently for faster alerts
  DateTime _lastProcessTime = DateTime.now();
  static const Duration _minProcessInterval = Duration(
      milliseconds: 100); // Increase processing rate for responsiveness

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDialogTimer();
    _initializeServices();
  }

  /// Load dialog timer from SharedPreferences
  Future<void> _loadDialogTimer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final timerValue = prefs.getInt('dialogTimerSeconds') ?? 20;
      if (mounted) {
        setState(() {
          _dialogTimerSeconds = timerValue;
        });
      }
      print('⏱️ Dialog timer loaded: $_dialogTimerSeconds seconds');
    } catch (e) {
      print('❌ Error loading dialog timer: $e');
      // Use default value
      _dialogTimerSeconds = 20;
    }
  }

  /// Reload dialog timer (call this when returning from Settings)
  Future<void> _reloadDialogTimer() async {
    await _loadDialogTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        print('📱 App resumed - ensuring camera is active');
        _ensureCameraActive();
        if (_waitingForShareRestore) {
          _restoreCameraAfterExternalShare();
        }
        // Restart detection if it was stopped (e.g., when SMS app was opened)
        if (!_isDetectionActive &&
            _cameraController != null &&
            _cameraController!.value.isInitialized &&
            !_cameraController!.value.isRecordingVideo &&
            !_isDialogShowing) {
          print('🔄 Restarting detection after app resumed');
          _startDetection();
        }
        // Reload dialog timer in case it was changed in Settings
        _reloadDialogTimer();
        break;
      case AppLifecycleState.paused:
        print('📱 App paused - keeping camera active');
        // Don't stop camera when app is paused
        break;
      case AppLifecycleState.detached:
        print('📱 App detached - stopping camera');
        _stopCameraAndDetection();
        break;
      default:
        break;
    }
  }

  /// Initialize all services using Google ML Kit (best approach)
  Future<void> _initializeServices() async {
    try {
      print('🚀 Initializing services...');

      // Initialize Google ML Kit detection service (primary)
      print('📱 Initializing Google ML Kit detection service...');
      _googleAIDetectionService = GoogleAIDetectionService();
      final detectionInitialized =
          await _googleAIDetectionService!.initialize();

      if (!detectionInitialized) {
        print('❌ Failed to initialize Google ML Kit detection service');
        print('⚠️ Camera will open but detection will not work');
        // Continue to allow camera to work
      } else {
        print('✅ Google ML Kit detection service initialized successfully');
      }

      // Initialize audio service
      _audioService = AudioService();
      print('✅ Audio service initialized');

      // Initialize location tracking
      await _initializeLocationTracking();
      print('✅ Location tracking initialized');

      // Initialize camera
      await _initializeCamera();

      // Start camera health check to ensure it stays active
      _startCameraHealthCheck();
      print('✅ All services initialized');
    } catch (e) {
      print('❌ Error initializing services: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }

  /// Initialize Front Camera
  Future<void> _initializeCamera() async {
    try {
      print('📷 Initializing camera...');
      cameras = await availableCameras();

      if (cameras == null || cameras!.isEmpty) {
        print('❌ No cameras available');
        return;
      }

      print('📷 Found ${cameras!.length} camera(s)');

      // Get the front camera
      CameraDescription? frontCamera = cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () =>
            cameras!.first, // Default to first camera if front not found
      );

      print(
          '📷 Using camera: ${frontCamera.name} (${frontCamera.lensDirection})');

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset
            .medium, // Balanced quality for performance and detection
        enableAudio: false, // Disable audio for better performance
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await _cameraController!.initialize();
      print('✅ Camera initialized successfully');

      if (mounted) {
        setState(() {}); // Update UI after initialization
        // Start AI detection after camera is initialized
        _startDetection();
      }
    } catch (e) {
      print('❌ Error initializing camera: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }

  /// Start AI Detection using Google ML Kit
  void _startDetection() {
    final detectionServiceReady = _googleAIDetectionService != null &&
        _googleAIDetectionService!.isInitialized;

    if (_cameraController != null &&
        _cameraController!.value.isInitialized &&
        detectionServiceReady) {
      // If already active and streaming, don't restart
      if (_isDetectionActive && _cameraController!.value.isStreamingImages) {
        print('✅ Detection already active and streaming');
        return;
      }

      // Stop existing stream if any
      if (_cameraController!.value.isStreamingImages) {
        print('🔄 Stopping existing image stream to restart...');
        _cameraController!.stopImageStream();
        _isDetectionActive = false;
      }

      print('✅ Starting Google ML Kit detection...');
      setState(() {
        _isDetectionActive = true;
      });

      // Start image stream for detection
      _cameraController!.startImageStream(_processCameraImage).then((_) {
        print('✅ Image stream started successfully');
      }).catchError((error) {
        print('❌ Error starting image stream: $error');
        setState(() {
          _isDetectionActive = false;
        });
      });
    } else {
      print('⚠️ Cannot start detection - checking requirements:');
      print('   Camera controller: ${_cameraController != null}');
      print(
          '   Camera initialized: ${_cameraController?.value.isInitialized ?? false}');
      print('   Detection service ready: $detectionServiceReady');
      print('   Detection active: $_isDetectionActive');

      // Still try to show camera preview even if detection isn't ready
      if (_cameraController != null && _cameraController!.value.isInitialized) {
        print(
            '📷 Camera preview available (detection will start when service is ready)');
      }
    }
  }

  void _resumeDetectionIfIdle() {
    if (_isDialogShowing) {
      return;
    }
    if (_cameraController == null ||
        !_cameraController!.value.isInitialized ||
        _googleAIDetectionService == null ||
        !_googleAIDetectionService!.isInitialized) {
      return;
    }
    if (_isDetectionActive && _cameraController!.value.isStreamingImages) {
      return;
    }
    print('🔄 Resuming detection stream after interruption');
    _startDetection();
  }

  /// Process camera image for detection (Optimized for performance)
  void _processCameraImage(CameraImage cameraImage) async {
    // Only process if detection is active and no dialog is showing
    // Note: We allow processing even if dialog was just closed to resume detection quickly
    if (!_isDetectionActive) {
      // If detection is not active but camera is working, try to restart
      if (_cameraController != null && _cameraController!.value.isInitialized) {
        print('⚠️ Detection not active but camera is - attempting restart...');
        _startDetection();
      }
      return;
    }

    // Skip processing while dialog is showing (but don't stop detection)
    if (_isDialogShowing) {
      return;
    }

    // Check if detection service is available
    if (_googleAIDetectionService == null ||
        !_googleAIDetectionService!.isInitialized) {
      return; // Skip processing if no detection service
    }

    // Performance optimization: Skip frames and limit processing frequency
    _frameCounter++;
    final now = DateTime.now();

    // Skip frames for better performance
    if (_frameCounter % _frameSkipCount != 0) return;

    // Limit processing frequency to prevent lag
    if (now.difference(_lastProcessTime) < _minProcessInterval) return;

    _lastProcessTime = now;

    try {
      // Process frame with Google ML Kit detection service
      final results =
          await _googleAIDetectionService!.processFrame(cameraImage);

      // Only update UI if there are significant changes
      final newEyesClosed = results['isEyesClosed'] ?? false;
      final newLookingAway = results['isLookingAway'] ?? false;
      final newEyesDetected = results['isEyesDetected'] ?? false;
      final noFaceDetected = results['noFaceDetected'] ?? false;
      final double newDrowsinessProbability =
          (results['drowsinessProbability'] as double?) ??
              _drowsinessProbability;
      final double newDistractionProbability =
          (results['distractionProbability'] as double?) ??
              _distractionProbability;
      final double newSeatbeltProbability =
          (results['seatbeltProbability'] as double?) ?? _seatbeltProbability;
      final double newEyesOnRoadProbability =
          (results['eyesOnRoadProbability'] as double?) ??
              _eyesOnRoadProbability;
      final newSeatbeltOn =
          results['isSeatbeltOn'] ?? newSeatbeltProbability >= 0.45;
      final newDetectedFaces = _googleAIDetectionService!.getDetectedFaces();

      // Only call setState if values have changed (reduces UI rebuilds)
      // Also check for face visibility and no face alerts
      if (newEyesClosed != _isEyesClosed ||
          newLookingAway != _isLookingAway ||
          newEyesDetected != _isEyesDetected ||
          newSeatbeltOn != _isSeatbeltOn ||
          newDetectedFaces.length != _detectedFaces.length ||
          noFaceDetected ||
          (newDrowsinessProbability - _drowsinessProbability).abs() > 0.01 ||
          (newDistractionProbability - _distractionProbability).abs() > 0.01 ||
          (newSeatbeltProbability - _seatbeltProbability).abs() > 0.01 ||
          (newEyesOnRoadProbability - _eyesOnRoadProbability).abs() > 0.01) {
        setState(() {
          _isEyesClosed = newEyesClosed;
          _isLookingAway = newLookingAway;
          _isEyesDetected = newEyesDetected;
          _isSeatbeltOn = newSeatbeltOn;
          _detectedFaces = newDetectedFaces;
          _drowsinessProbability = newDrowsinessProbability.clamp(0.0, 1.0);
          _distractionProbability = newDistractionProbability.clamp(0.0, 1.0);
          _seatbeltProbability = newSeatbeltProbability.clamp(0.0, 1.0);
          _eyesOnRoadProbability = newEyesOnRoadProbability.clamp(0.0, 1.0);
        });
      }

      // Enhanced debug logging with emojis (further reduced frequency for performance)
      if ((_frameCounter % 20 == 0) &&
          (newEyesClosed ||
              newLookingAway ||
              newEyesDetected ||
              !newSeatbeltOn)) {
        print(
            '🚗 Drive Detection: 😴 EyesClosed=$newEyesClosed, 👀 LookingAway=$newLookingAway, 👁️ EyesDetected=$newEyesDetected, 🔒 Seatbelt=${newSeatbeltOn ? "FASTENED" : "NOT FASTENED"} (Prob: ${newSeatbeltProbability.toStringAsFixed(2)})');
      }

      // Log seatbelt alert trigger conditions
      if ((_frameCounter % 30 == 0) && !newSeatbeltOn) {
        print(
            '🔒 Seatbelt Alert Check: isSeatbeltOn=$newSeatbeltOn, probability=${newSeatbeltProbability.toStringAsFixed(2)}, shouldAlert=${!_isSeatbeltOn || _seatbeltProbability < 0.5}');
      }

      // Handle alerts
      _handleAlerts();
    } catch (e) {
      print('Error processing camera image: $e');
    }
  }

  /// Handle detection alerts with cooldown and sustained detection requirements
  void _handleAlerts() {
    if (_isDialogShowing) {
      print('🚫 Dialog already showing - skipping new alert');
      return;
    }

    if (_lastDialogDismissedTime != null) {
      final timeSinceLastDialog =
          DateTime.now().difference(_lastDialogDismissedTime!);
      if (timeSinceLastDialog < _dialogCooldownPeriod) {
        print(
            '⏳ Still in cooldown period - ${_dialogCooldownPeriod.inSeconds - timeSinceLastDialog.inSeconds}s remaining');
        return;
      }
    }

    final String? alertType = _getAlertType();

    if (alertType == null) {
      _resetAlertTracking();
      print('✅ No alerts to show');
      return;
    }

    if (_shouldTriggerAlert(alertType)) {
      print('🚨 Showing new alert: $alertType');
      _showAlert(alertType);
    } else {
      print('⏱ Awaiting sustained detection for $alertType');
    }
  }

  /// Determine which alert type should be shown based on priority (Pro Version - Very Sensitive)
  String? _getAlertType() {
    // Priority order: Seatbelt (first check/after cycle) > No Face > Drowsiness > Distraction > Seatbelt (normal)
    // Check seatbelt first if it's the first check or after a dialog cycle
    if (_isFirstCheck) {
      if (!_isSeatbeltOn && _seatbeltProbability < 0.4) {
        return 'seatbelt';
      }
      _isFirstCheck = false; // Mark that first check is done
    }

    // Check if no face detected (most critical)
    if (_detectedFaces.isEmpty && _googleAIDetectionService != null) {
      // Check if it's been a while since face was detected
      return 'eyes_on_road'; // Treat as distraction/looking away
    }
    // Drowsiness is most critical safety issue - check first
    if (_isEyesClosed) return 'drowsiness';
    // Distraction/looking away is also critical
    if (_isLookingAway) return 'eyes_on_road';
    // Seatbelt alert - only trigger when seatbelt is clearly off (stricter check)
    if (!_isSeatbeltOn && _seatbeltProbability < 0.4) {
      return 'seatbelt';
    }
    return null;
  }

  bool _shouldTriggerAlert(String alertType) {
    final now = DateTime.now();
    final bool isConditionActive = switch (alertType) {
      'seatbelt' => !_isSeatbeltOn && _seatbeltProbability < 0.4,
      'drowsiness' => _isEyesClosed,
      'eyes_on_road' => _isLookingAway,
      _ => false,
    };

    if (!isConditionActive) {
      _alertStartTimes[alertType] = null;
      return false;
    }

    final startTime = _alertStartTimes[alertType];
    if (startTime == null) {
      _alertStartTimes[alertType] = now;
      return false;
    }

    final lastAlertTime = _lastAlertTimes[alertType];
    if (lastAlertTime != null &&
        now.difference(lastAlertTime) < _perAlertCooldown) {
      return false;
    }

    if (now.difference(startTime) >= _alertHoldDuration) {
      _alertStartTimes[alertType] = null;
      _lastAlertTimes[alertType] = now;
      return true;
    }

    return false;
  }

  void _resetAlertTracking() {
    _alertStartTimes.updateAll((key, value) => null);
  }

  /// Show the appropriate alert dialog
  void _showAlert(String alertType) {
    _isDialogShowing = true;
    _currentAlertType = alertType;

    // Start continuous audio alert every time a dialog appears
    _audioService?.startContinuousAlert();
    print('🔊 Alert sound started for $alertType dialog');

    // Show appropriate dialog based on alert type
    switch (alertType) {
      case 'seatbelt':
        _showSeatbeltDialog();
        break;
      case 'drowsiness':
        _showDrowsinessDialog();
        break;
      case 'eyes_on_road':
        _showEyesOnRoadDialog();
        break;
    }
  }

  /// Check for new alerts after dialog closes with cooldown delay
  void _checkForNewAlerts() {
    // Set the dismissal time for cooldown tracking
    _lastDialogDismissedTime = DateTime.now();
    // Reset first check flag to show seatbelt first after each cycle
    _isFirstCheck = true;

    // Stop continuous sound playback
    _audioService?.stopContinuousAlert();
    print('🔇 Alert sound stopped - dialog dismissed');

    // Reset dialog state
    _isDialogShowing = false;
    _currentAlertType = null;

    // Immediately restart detection after dialog closes
    print('🔄 Restarting detection after dialog closed...');
    _restartDetectionAfterDialog();

    // Wait for cooldown period before checking for new alerts
    Future.delayed(_dialogCooldownPeriod, () {
      if (mounted && !_isDialogShowing) {
        print('⏰ Cooldown period ended - checking for new alerts');
        _handleAlerts();
      }
    });
  }

  /// Restart detection after dialog closes
  void _restartDetectionAfterDialog() {
    try {
      print('🔄 Restarting detection...');

      // Ensure camera is still active
      if (_cameraController == null ||
          !_cameraController!.value.isInitialized) {
        print('📷 Camera not active - reinitializing...');
        _initializeCamera();
        return;
      }

      // Check if detection service is ready
      if (_googleAIDetectionService == null ||
          !_googleAIDetectionService!.isInitialized) {
        print('📱 Detection service not ready - reinitializing...');
        _googleAIDetectionService = GoogleAIDetectionService();
        _googleAIDetectionService!.initialize().then((initialized) {
          if (initialized && mounted) {
            _startDetection();
          }
        });
        return;
      }

      // Restart detection if it's not active
      if (!_isDetectionActive) {
        print('🔄 Detection not active - restarting image stream...');
        _startDetection();
      } else {
        print('✅ Detection already active - no restart needed');
      }

      // Ensure image stream is running
      if (_cameraController != null &&
          _cameraController!.value.isInitialized &&
          !_cameraController!.value.isStreamingImages) {
        print('📹 Image stream not running - restarting...');
        _startDetection();
      }
    } catch (e) {
      print('❌ Error restarting detection: $e');
      // Try to reinitialize everything
      _ensureCameraActive();
    }
  }

  /// Ensure camera and detection remain active
  Future<void> _ensureCameraActive() async {
    try {
      print('📱 Ensuring camera remains active...');

      // Check if camera is still active
      if (_cameraController == null ||
          !_cameraController!.value.isInitialized) {
        print('📱 Camera not active - reinitializing...');
        await _initializeCamera();
      }

      // Check if detection service is ready
      if (_googleAIDetectionService == null ||
          !_googleAIDetectionService!.isInitialized) {
        print('📱 Detection service not ready - reinitializing...');
        _googleAIDetectionService = GoogleAIDetectionService();
        await _googleAIDetectionService!.initialize();
      }

      // Check if detection is still active
      if (!_isDetectionActive && _googleAIDetectionService!.isInitialized) {
        print('📱 Detection not active - restarting...');
        _startDetection();
      }

      print('✅ Camera and detection ensured to be active');
    } catch (e) {
      print('❌ Error ensuring camera active: $e');
    }
  }

  /// Stop AI Detection
  void _stopDetection() {
    if (_cameraController != null && _isDetectionActive) {
      _cameraController!.stopImageStream();
      setState(() {
        _isDetectionActive = false;
      });
    }
  }

  /// Stop both camera and AI detection
  void _stopCameraAndDetection() {
    print('Stopping camera and AI detection...');

    // Stop AI detection first
    _stopDetection();

    // Stop camera
    if (_cameraController != null && _cameraController!.value.isInitialized) {
      _cameraController!.dispose();
      _cameraController = null;
      print('Camera stopped and disposed');
    }

    // Dispose services
    _googleAIDetectionService?.dispose();
    _googleAIDetectionService = null;
    _audioService?.dispose();
    _audioService = null;

    // Camera and detection stopped
  }

  Future<void> _pauseCameraForExternalIntent() async {
    if (_waitingForShareRestore) return;
    try {
      print('⏸️ Pausing camera stream for external share');
      _waitingForShareRestore = true;
      if (_cameraController != null && _isDetectionActive) {
        await _cameraController!.stopImageStream();
        _isDetectionActive = false;
      }
      if (_cameraController != null) {
        await _cameraController!.dispose();
        _cameraController = null;
        print('📷 Camera controller disposed for external share');
      }
    } catch (e) {
      print('❌ Error pausing camera before external share: $e');
    }
  }

  Future<void> _restoreCameraAfterExternalShare() async {
    if (!_waitingForShareRestore) return;
    if (!mounted) return;
    print('🔄 Restoring camera after external share');
    try {
      await _ensureCameraActive();
    } finally {
      _waitingForShareRestore = false;
    }
  }

  @override
  void dispose() {
    print('DriveScreen disposing...');
    WidgetsBinding.instance.removeObserver(this);
    _stopVideoRecording(); // Stop any ongoing video recording
    _stopCameraAndDetection();
    _locationUpdateTimer?.cancel();
    _cameraHealthCheckTimer?.cancel();
    _recordingTimer?.cancel();
    super.dispose();
  }

  /// Send warning to API
  Future<void> _sendWarningAPI(String alertType) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null || port == null) {
        print('❌ IP or Port not configured - cannot send warning API');
        return;
      }

      final url = Uri.parse("http://$ip:$port/api/auth/warnings");
      print('🚨 Sending warning API: $alertType');

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          'sno': sno,
          'alert_type': alertType,
        }),
      );

      print('📡 Warning API Response:');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');
    } catch (e) {
      print('❌ Warning API Error: $e');
    }
  }

  /// Initialize location tracking
  Future<void> _initializeLocationTracking() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('❌ Location services are disabled');
        return;
      }

      // Check location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('❌ Location permissions are denied');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print('❌ Location permissions are permanently denied');
        return;
      }

      // Get initial position
      _lastKnownPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Start periodic location updates every 30 seconds
      _locationUpdateTimer =
          Timer.periodic(const Duration(seconds: 30), (timer) {
        _updateLocation();
      });

      print('✅ Location tracking initialized');
    } catch (e) {
      print('❌ Location tracking initialization error: $e');
    }
  }

  /// Update current location
  Future<void> _updateLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _lastKnownPosition = position;
      print('📍 Location updated: ${position.latitude}, ${position.longitude}');
    } catch (e) {
      print('❌ Location update error: $e');
    }
  }

  /// Get complete address from coordinates using reverse geocoding
  Future<String> _getAddressFromCoordinates(
      double latitude, double longitude) async {
    try {
      List<Placemark> placemarks =
          await placemarkFromCoordinates(latitude, longitude);

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];

        // Build complete address
        String address = '';

        if (place.street != null && place.street!.isNotEmpty) {
          address += place.street!;
        }

        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          if (address.isNotEmpty) address += ', ';
          address += place.subLocality!;
        }

        if (place.locality != null && place.locality!.isNotEmpty) {
          if (address.isNotEmpty) address += ', ';
          address += place.locality!;
        }

        if (place.administrativeArea != null &&
            place.administrativeArea!.isNotEmpty) {
          if (address.isNotEmpty) address += ', ';
          address += place.administrativeArea!;
        }

        if (place.country != null && place.country!.isNotEmpty) {
          if (address.isNotEmpty) address += ', ';
          address += place.country!;
        }

        if (place.postalCode != null && place.postalCode!.isNotEmpty) {
          if (address.isNotEmpty) address += ' ';
          address += place.postalCode!;
        }

        return address.isNotEmpty ? address : 'Address not available';
      }

      return 'Address not available';
    } catch (e) {
      print('❌ Reverse geocoding error: $e');
      return 'Address not available';
    }
  }

  /// Send emergency location to all emergency contacts via SMS
  Future<void> _sendEmergencyLocation(String alertType) async {
    try {
      print(
          '🚨 Emergency SMS alert triggered - stopping recording and uploading video');

      // Stop alert sound
      _audioService?.stopContinuousAlert();
      print('🔇 Alert sound stopped');

      // Stop video recording and upload to API first
      if (_isRecording) {
        print('📹 Stopping video recording before sending SMS...');
        await _stopVideoRecording();
        print('✅ Video uploaded to API');
      }

      if (_lastKnownPosition == null) {
        print('❌ No location available for emergency alert');
        return;
      }

      // Get complete address from coordinates
      String address = await _getAddressFromCoordinates(
          _lastKnownPosition!.latitude, _lastKnownPosition!.longitude);

      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      if (ip == null) {
        print('❌ Emergency location API: Configuration error');
        return;
      }

      // First, get all emergency contacts
      final contactsUrl =
          Uri.parse("http://$ip:$port/api/auth/emergency-contact/user/$sno");
      final contactsResponse = await http.get(contactsUrl);

      if (contactsResponse.statusCode == 200) {
        final contactsData = jsonDecode(contactsResponse.body);
        final contacts = contactsData['contacts'] as List<dynamic>;

        if (contacts.isNotEmpty) {
          // Create SMS message with location details
          String smsMessage = _createEmergencyAlertMessage(alertType, address);

          // Collect all phone numbers for bulk SMS
          List<String> phoneNumbers = [];
          for (var contact in contacts) {
            final phoneNumber = contact['phone_number'];
            if (phoneNumber != null && phoneNumber.isNotEmpty) {
              phoneNumbers.add(phoneNumber);
            }
          }

          // Send SMS alerts to all contacts
          if (phoneNumbers.isNotEmpty) {
            await _sendSMSAlerts(phoneNumbers, smsMessage);
          }

          // Send emergency alert to API
          await _sendEmergencyAlertAPI(alertType, address);

          // Also send to API for logging for each contact
          for (var contact in contacts) {
            final contactId = contact['id'];
            final contactName = contact['savedcontactname'];
            final phoneNumber = contact['phone_number'];

            final emergencyUrl =
                Uri.parse("http://$ip:$port/api/auth/emergency-location/send");

            final emergencyResponse = await http.post(
              emergencyUrl,
              headers: {"Content-Type": "application/json"},
              body: jsonEncode({
                'sno': sno,
                'contact_id': contactId,
                'contact_name': contactName,
                'phone_number': phoneNumber,
                'alert_type': alertType,
                'latitude': _lastKnownPosition!.latitude,
                'longitude': _lastKnownPosition!.longitude,
                'address': address,
                'timestamp': DateTime.now().toIso8601String(),
              }),
            );

            print(
                '🚨 Emergency location logged for $contactName: ${emergencyResponse.statusCode}');
          }
        } else {
          print('❌ No emergency contacts found');
        }
      }
    } catch (e) {
      print('❌ Emergency location API Error: $e');
    }
  }

  /// Create emergency message with location details
  String _createEmergencyAlertMessage(String alertType, String address) {
    String message = "🚨 EMERGENCY ALERT 🚨\n\n";
    message += "Alert Type: $alertType\n";
    message += "Time: ${DateTime.now().toString()}\n\n";
    message += "📍 LOCATION DETAILS:\n";
    message += "Latitude: ${_lastKnownPosition!.latitude}\n";
    message += "Longitude: ${_lastKnownPosition!.longitude}\n";
    message += "Address: $address\n\n";
    message += "Please check on me immediately!\n";
    message += "Sent from Vigilant Voyage App";

    return message;
  }

  /// Send emergency alert to API
  Future<void> _sendEmergencyAlertAPI(String alertType, String address) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');

      final url = Uri.parse("http://$ip:$port/api/auth/emergency-alert/send");
      print('🚨 Sending emergency alert API: $alertType');

      // Create emergency message
      String emergencyMessage =
          "I need immediate medical assistance. Please help!";

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          'sno': sno,
          'alert_type': alertType,
          'message': emergencyMessage,
          'location': address,
          'latitude': _lastKnownPosition!.latitude,
          'longitude': _lastKnownPosition!.longitude,
        }),
      );

      print('📡 Emergency Alert API Response:');
      print('Status Code: ${response.statusCode}');
      print('Response Body: ${response.body}');

      if (response.statusCode == 200) {
        print('✅ Emergency alert sent successfully');
      } else {
        print(
            '❌ Emergency alert API failed with status: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Emergency Alert API Error: $e');
    }
  }

  /// Send emergency alerts to contacts via SMS
  Future<void> _sendSMSAlerts(List<String> phoneNumbers, String message) async {
    try {
      print('📱 Preparing SMS alerts for ${phoneNumbers.length} contacts');

      // Stop sound and detection before opening SMS app
      _audioService?.stopContinuousAlert();
      print('🔇 Alert sound stopped before SMS');

      // Stop detection
      if (_isDetectionActive) {
        try {
          if (_cameraController != null &&
              _cameraController!.value.isStreamingImages) {
            await _cameraController!.stopImageStream();
            _isDetectionActive = false;
            print('⏸️ Detection stopped before SMS');
          }
        } catch (e) {
          print('❌ Error stopping detection before SMS: $e');
        }
      }

      await _pauseCameraForExternalIntent();

      // Sanitize all phone numbers
      List<String> sanitizedNumbers = [];
      for (final phone in phoneNumbers) {
        final sanitized = _sanitizePhoneNumber(phone);
        if (sanitized.isNotEmpty) {
          sanitizedNumbers.add(sanitized);
        }
      }

      if (sanitizedNumbers.isEmpty) {
        print('❌ No valid phone numbers found');
        await _restoreCameraAfterExternalShare();
        return;
      }

      // Encode the message
      final encodedMessage = Uri.encodeComponent(message);

      // Create SMS URI with all phone numbers (comma-separated)
      // Format: sms:phone1,phone2,phone3?body=message
      final phoneList = sanitizedNumbers.join(',');
      final Uri smsUri = Uri.parse('sms:$phoneList?body=$encodedMessage');

      print('📱 Opening SMS app with ${sanitizedNumbers.length} recipients');

      // Launch SMS app with all contacts
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri, mode: LaunchMode.externalApplication);
        print('✅ SMS app opened for ${sanitizedNumbers.length} contacts');
      } else {
        // Fallback: try sending to first contact if bulk SMS fails
        print('⚠️ Bulk SMS not supported, trying single contact...');
        final Uri singleSmsUri =
            Uri.parse('sms:${sanitizedNumbers.first}?body=$encodedMessage');
        if (await canLaunchUrl(singleSmsUri)) {
          await launchUrl(singleSmsUri, mode: LaunchMode.externalApplication);
          print('✅ SMS app opened for first contact');

          // If there are more contacts, show a message
          if (sanitizedNumbers.length > 1) {
            print(
                '⚠️ Note: Only first contact opened. Please add other contacts manually.');
          }
        } else {
          print('❌ Unable to launch SMS app');
        }
      }

      await Future.delayed(const Duration(milliseconds: 500));
      await _restoreCameraAfterExternalShare();
    } catch (e) {
      print('❌ SMS alert error: $e');
      await _restoreCameraAfterExternalShare();
    }
  }

  String _sanitizePhoneNumber(String phoneNumber) {
    final cleaned = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    return cleaned.startsWith('+') ? cleaned.substring(1) : cleaned;
  }

  /// Start video recording when dialog appears
  Future<void> _startVideoRecording() async {
    try {
      print('📹 Attempting to start video recording...');
      print('📹 Camera controller: ${_cameraController != null}');
      print('📹 Camera initialized: ${_cameraController?.value.isInitialized}');
      print('📹 Current alert type: $_currentAlertType');

      if (_cameraController == null) {
        print('❌ Camera controller is null - cannot start recording');
        return;
      }

      if (!_cameraController!.value.isInitialized) {
        print('❌ Camera not initialized - cannot start recording');
        return;
      }

      if (_isRecording) {
        print('📹 Already recording video');
        return;
      }

      // Check if camera is ready for recording
      if (!_cameraController!.value.isInitialized) {
        print('❌ Camera is not initialized for recording');
        return;
      }

      print('📹 Camera supports video recording - proceeding...');

      // Get the directory for storing videos
      final Directory appDir = await getApplicationDocumentsDirectory();
      final String videoDir = path.join(appDir.path, 'videos');
      print('📹 Video directory: $videoDir');

      // Create videos directory if it doesn't exist
      await Directory(videoDir).create(recursive: true);
      print('📹 Video directory created/verified');

      // Generate unique filename with timestamp
      final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final String alertType = _currentAlertType ?? 'unknown';
      final String fileName = 'emergency_${alertType}_$timestamp.mp4';
      _currentVideoPath = path.join(videoDir, fileName);
      print('📹 Video file path: $_currentVideoPath');

      // Pause detection/image stream before starting video
      if (_isDetectionActive) {
        try {
          if (_cameraController!.value.isStreamingImages) {
            await _cameraController!.stopImageStream();
            print('📹 Image stream stopped to start recording');
            // Wait a bit for the stream to fully stop before starting recording
            await Future.delayed(const Duration(milliseconds: 300));
          }
        } catch (e) {
          print('❌ Error stopping image stream before recording: $e');
        }
        setState(() {
          _isDetectionActive = false;
        });
        _shouldResumeDetectionAfterRecording = true;
      } else {
        _shouldResumeDetectionAfterRecording = false;
      }

      // Check if camera is already recording
      if (_cameraController!.value.isRecordingVideo) {
        print('📹 Camera is already recording video');
        setState(() {
          _isRecording = true;
        });
        return;
      }

      // Start recording
      print('📹 Starting camera recording...');
      try {
        await _cameraController!.startVideoRecording();
        print('📹 Camera recording started successfully');
      } catch (recordingError) {
        print('❌ Error starting video recording: $recordingError');
        // If recording fails, try to restart detection
        if (_shouldResumeDetectionAfterRecording && mounted) {
          _shouldResumeDetectionAfterRecording = false;
          _startDetection();
        }
        rethrow;
      }

      setState(() {
        _isRecording = true;
      });

      print('✅ Video recording started successfully: $_currentVideoPath');
    } catch (e) {
      print('❌ Error starting video recording: $e');
      print('❌ Error details: ${e.toString()}');
      if (_shouldResumeDetectionAfterRecording && mounted) {
        _shouldResumeDetectionAfterRecording = false;
        _startDetection();
      }
    }
  }

  /// Stop video recording and save the video
  Future<void> _stopVideoRecording() async {
    try {
      print('📹 Attempting to stop video recording...');
      print('📹 Is recording: $_isRecording');
      print('📹 Camera controller: ${_cameraController != null}');

      if (!_isRecording &&
          !(_cameraController?.value.isRecordingVideo ?? false)) {
        print('❌ Not currently recording - nothing to stop');
        return;
      }

      if (_cameraController == null) {
        print('❌ Camera controller is null - cannot stop recording');
        return;
      }

      if (!_cameraController!.value.isRecordingVideo) {
        print('📹 Camera is not recording video');
        setState(() {
          _isRecording = false;
        });
        return;
      }

      print('📹 Stopping video recording...');

      // Stop recording
      final XFile videoFile = await _cameraController!.stopVideoRecording();
      print('📹 Camera recording stopped, video file: ${videoFile.path}');

      // Wait a bit for the recording to fully stop before resuming detection
      await Future.delayed(const Duration(milliseconds: 200));

      setState(() {
        _isRecording = false;
      });

      // Move the video to our desired location if needed
      if (_currentVideoPath != null && videoFile.path != _currentVideoPath) {
        print('📹 Moving video from ${videoFile.path} to $_currentVideoPath');
        await videoFile.saveTo(_currentVideoPath!);
        print('📹 Video moved successfully');
      } else {
        _currentVideoPath = videoFile.path;
        print('📹 Using original video path: $_currentVideoPath');
      }

      // Check if file exists
      final File videoFileCheck = File(_currentVideoPath!);
      if (await videoFileCheck.exists()) {
        final int fileSize = await videoFileCheck.length();
        print('✅ Video recording stopped and saved: $_currentVideoPath');
        print('📹 Video file size: $fileSize bytes');
        print('📹 Video format: MP4');
      } else {
        print('❌ Video file does not exist at: $_currentVideoPath');
        return;
      }

      // Upload video to API (when timer ends)
      if (_currentVideoPath != null) {
        print('📹 Starting video upload to API...');
        await _uploadVideoToAPI(_currentVideoPath!);
        print('✅ Video uploaded to API successfully');
      }

      // Don't restart detection here - it will restart when user comes back from SMS app
      if (_shouldResumeDetectionAfterRecording) {
        _shouldResumeDetectionAfterRecording = false;
      }
    } catch (e) {
      print('❌ Error stopping video recording: $e');
      print('❌ Error details: ${e.toString()}');
      if (_shouldResumeDetectionAfterRecording && mounted) {
        _shouldResumeDetectionAfterRecording = false;
        _startDetection();
      }
    }
  }

  /// Upload video to API
  Future<void> _uploadVideoToAPI(String videoPath) async {
    try {
      print('📤 Starting video upload to API...');
      print('📤 Video path: $videoPath');

      // Check if file exists
      final File videoFileCheck = File(videoPath);
      if (!await videoFileCheck.exists()) {
        print('❌ Video file does not exist at: $videoPath');
        return;
      }

      final int fileSize = await videoFileCheck.length();
      print('📤 Video file size: $fileSize bytes');

      // Get sno from SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      int? sno = prefs.getInt('sno');
      String? ip = prefs.getString('ipAddress');
      String? port = prefs.getString('port');
      print('📤 SNO from SharedPreferences: $sno');

      // Create multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('http://$ip:$port/api/auth/media/upload'),
      );

      // Add sno field
      request.fields['sno'] = sno.toString();
      print('📤 Added sno field: $sno');

      // Add video file
      var videoFile = await http.MultipartFile.fromPath('media', videoPath);
      request.files.add(videoFile);
      print('📤 Added video file to request');

      // Send request
      print('📤 Sending request to API...');
      var response = await request.send();
      print('📤 Response status code: ${response.statusCode}');

      if (response.statusCode == 201) {
        print('✅ Video uploaded successfully to API');

        // Read response body
        var responseBody = await response.stream.bytesToString();
        print('📤 API response video upload: $responseBody');
      } else {
        print('❌ Video upload failed with status: ${response.statusCode}');
        var errorBody = await response.stream.bytesToString();
        print('📤 Error response: $errorBody');
        print('📹 Video saved locally at: $videoPath');
      }
    } catch (e) {
      print('❌ Error uploading video to API: $e');
      print('❌ Error details: ${e.toString()}');
      print('📹 Video saved locally at: $videoPath');
    }
  }

  /// Test video recording functionality (for debugging)
  Future<void> _testVideoRecording() async {
    try {
      print('🧪 Testing video recording functionality...');

      // Set a test alert type
      _currentAlertType = 'test';

      // Start recording
      await _startVideoRecording();

      // Wait for 5 seconds
      await Future.delayed(const Duration(seconds: 5));

      // Stop recording
      await _stopVideoRecording();

      print('🧪 Video recording test completed');
    } catch (e) {
      print('❌ Video recording test failed: $e');
    }
  }

  /// Show seatbelt dialog with 20-second countdown
  void _showSeatbeltDialog() {
    print('🔒 SEATBELT ALERT TRIGGERED!');
    print('🔒 Seatbelt Status: $_isSeatbeltOn');
    print(
        '🔒 Seatbelt Probability: ${_seatbeltProbability.toStringAsFixed(2)}');
    _sendWarningAPI("Seatbelt Alert");
    _startVideoRecording(); // Start recording when dialog appears
    showSeatBeltWarningDialog(context);
  }

  /// Show drowsiness dialog with 20-second countdown
  void _showDrowsinessDialog() {
    _sendWarningAPI("Drowsiness Alert");
    _startVideoRecording(); // Start recording when dialog appears
    showDrowsinessDialog(context);
  }

  /// Show eyes on the road dialog with 20-second countdown
  void _showEyesOnRoadDialog() {
    _sendWarningAPI("Distraction Alert");
    _startVideoRecording(); // Start recording when dialog appears
    showEyesOnRoadDialog(context);
  }

  /// Start camera health check to ensure it stays active
  void _startCameraHealthCheck() {
    _cameraHealthCheckTimer =
        Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _ensureCameraActive();
      } else {
        timer.cancel();
      }
    });
  }

  /// Test detection manually (for debugging)
  void _testDetection() {
    print('Testing detection manually...');

    // Test drowsiness detection
    setState(() {
      _isEyesClosed = true;
    });
    _handleAlerts();

    // Reset after 3 seconds
    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _isEyesClosed = false;
        });
      }
    });
  }

  void showDriveSessionDialog(BuildContext context) {
    // Stop camera and AI detection before showing dialog
    _stopCameraAndDetection();

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20), // Rounded corners
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                /// Title: "Drive Session Ended"
                Text(
                  "Drive Session Ended",
                  style: GoogleFonts.urbanist(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),

                const SizedBox(height: 10),

                /// Message Text
                Text(
                  "Your trip has ended. Check your driving summary for insights and safety tips.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.urbanist(
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 20),

                /// "Got It" Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      // Navigate back to EntryPoint and dispose this screen
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                            builder: (context) => const Entrypoint()),
                        (route) => false, // Remove all previous routes
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF01c030), // Green Color
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(12), // Rounded button
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      "Got It",
                      style: GoogleFonts.urbanist(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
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
  }

  void showSeatBeltWarningDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return _SeatBeltCountdownDialog(
          countdownSeconds: _dialogTimerSeconds,
          onClose: () {
            _isDialogShowing = false;
            _currentAlertType = null;
            // Stop sound when dialog closes
            _audioService?.stopContinuousAlert();
            print('🔇 Alert sound stopped - dialog closed');
            // Stop detection when dialog closes (will restart when user comes back)
            if (_isDetectionActive) {
              try {
                if (_cameraController != null &&
                    _cameraController!.value.isStreamingImages) {
                  _cameraController!.stopImageStream();
                  _isDetectionActive = false;
                  print('⏸️ Detection stopped - dialog closed');
                }
              } catch (e) {
                print('❌ Error stopping detection: $e');
              }
            }
            // Don't stop video here - it will be stopped when timer ends
            Navigator.of(context).pop();
            _checkForNewAlerts();
            _resumeDetectionIfIdle();
          },
          onEmergency: () {
            _sendEmergencyLocation("Seatbelt Alert");
          },
        );
      },
    );
  }

  void showDrowsinessDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return _DrowsinessCountdownDialog(
          countdownSeconds: _dialogTimerSeconds,
          onClose: () {
            _isDialogShowing = false;
            _currentAlertType = null;
            // Stop sound when dialog closes
            _audioService?.stopContinuousAlert();
            print('🔇 Alert sound stopped - dialog closed');
            // Stop detection when dialog closes (will restart when user comes back)
            if (_isDetectionActive) {
              try {
                if (_cameraController != null &&
                    _cameraController!.value.isStreamingImages) {
                  _cameraController!.stopImageStream();
                  _isDetectionActive = false;
                  print('⏸️ Detection stopped - dialog closed');
                }
              } catch (e) {
                print('❌ Error stopping detection: $e');
              }
            }
            // Don't stop video here - it will be stopped when timer ends
            Navigator.of(context).pop();
            _checkForNewAlerts();
            _resumeDetectionIfIdle();
          },
          onEmergency: () {
            _sendEmergencyLocation("Drowsiness Alert");
          },
        );
      },
    );
  }

  void showEyesOnRoadDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return _EyesOnRoadCountdownDialog(
          countdownSeconds: _dialogTimerSeconds,
          onClose: () {
            _isDialogShowing = false;
            _currentAlertType = null;
            _stopVideoRecording(); // Stop recording when dialog closes
            Navigator.of(context).pop();
            _checkForNewAlerts();
            _resumeDetectionIfIdle();
          },
          onEmergency: () {
            _sendEmergencyLocation("Distraction Alert");
          },
        );
      },
    );
  }

  /// Build status row for detection overlay
  Widget _buildStatusRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.urbanist(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: color.withOpacity(0.5)),
            ),
            child: Text(
              value,
              style: GoogleFonts.urbanist(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Widget _buildProbabilityPanel() {
  //   if (_detectedFaces.isEmpty) return const SizedBox.shrink();
  //   return Container(
  //     padding: const EdgeInsets.all(14),
  //     decoration: BoxDecoration(
  //       color: Colors.black.withOpacity(0.75),
  //       borderRadius: BorderRadius.circular(16),
  //       border: Border.all(color: Colors.white24),
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         Text(
  //           'Driver Safety Scores',
  //           style: GoogleFonts.urbanist(
  //             color: Colors.white,
  //             fontSize: 13,
  //             fontWeight: FontWeight.w600,
  //           ),
  //         ),
  //         const SizedBox(height: 8),
  //         _buildStatusRow(
  //           'Distraction Risk',
  //           '${(_distractionProbability * 100).toStringAsFixed(0)}%',
  //           _riskColor(_distractionProbability),
  //         ),
  //         _buildStatusRow(
  //           'Drowsiness Risk',
  //           '${(_drowsinessProbability * 100).toStringAsFixed(0)}%',
  //           _riskColor(_drowsinessProbability),
  //         ),
  //         _buildStatusRow(
  //           'Focus Score',
  //           '${(_eyesOnRoadProbability * 100).toStringAsFixed(0)}%',
  //           _confidenceColor(_eyesOnRoadProbability),
  //         ),
  //         _buildStatusRow(
  //           'Seatbelt Confidence',
  //           '${(_seatbeltProbability * 100).toStringAsFixed(0)}%',
  //           _confidenceColor(_seatbeltProbability),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Color _riskColor(double value) {
    if (value >= 0.7) return Colors.redAccent;
    if (value >= 0.4) return Colors.orangeAccent;
    return const Color(0xFF01c030);
  }

  Color _confidenceColor(double value) {
    if (value >= 0.7) return const Color(0xFF01c030);
    if (value >= 0.5) return Colors.orangeAccent;
    return Colors.redAccent;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // Stop camera and AI detection when user presses back button
        _stopCameraAndDetection();
        return true; // Allow navigation back
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(
            children: [
              /// Full-Screen Camera Preview with Detector Painter
              Positioned.fill(
                child: _cameraController != null &&
                        _cameraController!.value.isInitialized
                    ? Stack(
                        children: [
                          // Full screen camera preview
                          Positioned.fill(
                            child: FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: MediaQuery.of(context).size.width,
                                height: MediaQuery.of(context).size.height,
                                child: CameraPreview(_cameraController!),
                              ),
                            ),
                          ),
                          // Show detector painter for face detection visualization
                          Positioned.fill(
                            child: CustomPaint(
                              painter: DetectorPainter(
                                detectedFaces: _detectedFaces,
                                isDistracted: _isEyesClosed || _isLookingAway,
                                isEyesClosed: _isEyesClosed,
                                isLookingAway: _isLookingAway,
                                isYawning: false,
                                isEyesDetected: _isEyesDetected,
                                isSeatbeltOn: _isSeatbeltOn,
                                confidence: _distractionProbability,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const Center(
                        child: CircularProgressIndicator(
                        color: Color(0xFF01c030),
                      )),
              ),

              /// Top AppBar with Back & Close Buttons
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    /// Back Button
                    GestureDetector(
                      onTap: () {
                        // Stop camera and AI detection before going back
                        _stopCameraAndDetection();
                        Navigator.pop(context);
                      },
                      child: Container(
                        margin: const EdgeInsets.all(8),
                        padding:
                            const EdgeInsets.all(8), // Adds better touch area
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          shape: BoxShape
                              .circle, // Makes it a perfect circular button
                        ),
                        child: SvgPicture.asset(
                          "assets/icons/left.svg", // Ensure correct path
                          width: 25,
                          height: 25,
                          colorFilter: const ColorFilter.mode(
                              Color(0xFF1B1E28), BlendMode.srcIn),
                        ),
                      ),
                    ),

                    GestureDetector(
                      onTap: () {
                        showDriveSessionDialog(context);
                      },
                      child: Container(
                        margin: const EdgeInsets.all(8),
                        padding:
                            const EdgeInsets.all(8), // Adds better touch area
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          shape: BoxShape
                              .circle, // Makes it a perfect circular button
                        ),
                        child: SvgPicture.asset(
                          "assets/icons/cross.svg", // Ensure correct path
                          width: 25,
                          height: 25,
                          colorFilter: const ColorFilter.mode(
                              Color(0xFF1B1E28), BlendMode.srcIn),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              /// Probability Insights
              // Positioned(
              //   bottom: 50,
              //   left: 20,
              //   right: 20,
              //   child: _buildProbabilityPanel(),
              // ),

              /// Professional Status Indicator
              Positioned(
                top: 70,
                left: 20,
                right: 20,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _isDetectionActive
                                  ? Colors.green
                                  : Colors.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isDetectionActive
                                ? 'Detection Active'
                                : 'Detection Inactive',
                            style: GoogleFonts.urbanist(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      if (_detectedFaces.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.green),
                          ),
                          child: Text(
                            '${_detectedFaces.length} Face${_detectedFaces.length > 1 ? 's' : ''} Detected',
                            style: GoogleFonts.urbanist(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.green,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ), // Stack closes
        ), // SafeArea closes
      ), // Scaffold body closes// Scaffold closes
    ); // WillPopScope closes
  }
}

/// Seatbelt Countdown Dialog Widget with configurable timer
class _SeatBeltCountdownDialog extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onEmergency;
  final int countdownSeconds;

  const _SeatBeltCountdownDialog({
    required this.onClose,
    required this.onEmergency,
    this.countdownSeconds = 20,
  });

  @override
  State<_SeatBeltCountdownDialog> createState() =>
      _SeatBeltCountdownDialogState();
}

class _SeatBeltCountdownDialogState extends State<_SeatBeltCountdownDialog> {
  late int _countdown;
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _countdown = widget.countdownSeconds;
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _countdown--;
        });

        if (_countdown <= 0) {
          timer.cancel();
          widget.onEmergency(); // Send emergency location
          widget.onClose();
        }
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            /// Timer "20s"
            Align(
              alignment: Alignment.topLeft,
              child: Text(
                "${_countdown}s",
                style: GoogleFonts.urbanist(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),

            const SizedBox(height: 10),

            /// Warning Icon (Red Circle with Seatbelt Icon)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: const BoxDecoration(
                color: Color(0xFFD9534F),
                shape: BoxShape.circle,
              ),
              child: SvgPicture.asset(
                "assets/icons/seat.svg",
                width: 30,
                height: 30,
                colorFilter:
                    const ColorFilter.mode(Color(0xFFFFFFFF), BlendMode.srcIn),
              ),
            ),

            const SizedBox(height: 10),

            /// Title: "Seat Belt Not Fastened!"
            Text(
              "Seat Belt Not Fastened!",
              textAlign: TextAlign.center,
              style: GoogleFonts.urbanist(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),

            const SizedBox(height: 8),

            /// Message Text
            Text(
              "Safety first! Please fasten your seat belt to continue driving safely.",
              textAlign: TextAlign.center,
              style: GoogleFonts.urbanist(
                fontSize: 14,
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 20),

            /// "Acknowledge and Dismiss" Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  _timer.cancel();
                  widget.onClose();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD9534F),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  "Acknowledge and dismiss",
                  style: GoogleFonts.urbanist(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Drowsiness Countdown Dialog Widget with configurable timer
class _DrowsinessCountdownDialog extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onEmergency;
  final int countdownSeconds;

  const _DrowsinessCountdownDialog({
    required this.onClose,
    required this.onEmergency,
    this.countdownSeconds = 20,
  });

  @override
  State<_DrowsinessCountdownDialog> createState() =>
      _DrowsinessCountdownDialogState();
}

class _DrowsinessCountdownDialogState
    extends State<_DrowsinessCountdownDialog> {
  late int _countdown;
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _countdown = widget.countdownSeconds;
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _countdown--;
        });

        if (_countdown <= 0) {
          timer.cancel();
          widget.onEmergency(); // Send emergency location
          widget.onClose();
        }
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            /// Timer "20s"
            Align(
              alignment: Alignment.topLeft,
              child: Text(
                "${_countdown}s",
                style: GoogleFonts.urbanist(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),

            const SizedBox(height: 10),

            /// Warning Icon (Red Circle with Exclamation Mark)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: const BoxDecoration(
                color: Color(0xFFD9534F),
                shape: BoxShape.circle,
              ),
              child: SvgPicture.asset(
                "assets/icons/error.svg",
                width: 30,
                height: 30,
                colorFilter:
                    const ColorFilter.mode(Color(0xFFFFFFFF), BlendMode.srcIn),
              ),
            ),

            const SizedBox(height: 10),

            /// Title: "Drowsiness Detected!"
            Text(
              "Drowsiness Detected!",
              textAlign: TextAlign.center,
              style: GoogleFonts.urbanist(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),

            const SizedBox(height: 8),

            /// Message Text
            Text(
              "You seem tired. Take a short break to stay alert and drive safely.",
              textAlign: TextAlign.center,
              style: GoogleFonts.urbanist(
                fontSize: 14,
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 20),

            /// Buttons Row (Find Rest & I Am Awake)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                /// "Find Rest" Button
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      _timer.cancel();
                      widget.onClose();
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFD9534F)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      "Find rest",
                      style: GoogleFonts.urbanist(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFD9534F),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                /// "I Am Awake" Button
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      _timer.cancel();
                      widget.onClose();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD9534F),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      "I am Awake",
                      style: GoogleFonts.urbanist(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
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
    );
  }
}

/// Eyes on Road Countdown Dialog Widget with configurable timer
class _EyesOnRoadCountdownDialog extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onEmergency;
  final int countdownSeconds;

  const _EyesOnRoadCountdownDialog({
    required this.onClose,
    required this.onEmergency,
    this.countdownSeconds = 20,
  });

  @override
  State<_EyesOnRoadCountdownDialog> createState() =>
      _EyesOnRoadCountdownDialogState();
}

class _EyesOnRoadCountdownDialogState
    extends State<_EyesOnRoadCountdownDialog> {
  late int _countdown;
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _countdown = widget.countdownSeconds;
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _countdown--;
        });

        if (_countdown <= 0) {
          timer.cancel();
          widget.onEmergency(); // Send emergency location
          widget.onClose();
        }
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            /// Timer "20s"
            Align(
              alignment: Alignment.topLeft,
              child: Text(
                "${_countdown}s",
                style: GoogleFonts.urbanist(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),

            const SizedBox(height: 10),

            /// Warning Icon (Red Circle with Eye Icon)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: const BoxDecoration(
                color: Color(0xFFD9534F),
                shape: BoxShape.circle,
              ),
              child: SvgPicture.asset(
                "assets/icons/eyes.svg",
                width: 25,
                height: 25,
                colorFilter:
                    const ColorFilter.mode(Color(0xFFFFFFFF), BlendMode.srcIn),
              ),
            ),

            const SizedBox(height: 10),

            /// Title: "Eyes on the Road!"
            Text(
              "Distraction!",
              textAlign: TextAlign.center,
              style: GoogleFonts.urbanist(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),

            const SizedBox(height: 8),

            /// Message Text
            Text(
              "Keep your focus on driving. Avoid distractions to prevent accidents.",
              textAlign: TextAlign.center,
              style: GoogleFonts.urbanist(
                fontSize: 14,
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 20),

            /// "Acknowledge and Dismiss" Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  _timer.cancel();
                  widget.onClose();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD9534F),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  "Acknowledge and dismiss",
                  style: GoogleFonts.urbanist(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
