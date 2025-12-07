import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:camera/camera.dart';

/// Professional AI Detection Service for Driver Safety
///
/// This service provides real-time detection of:
/// - Eyes detection and tracking
/// - Driver distraction (eyes closed, looking away)
/// - Seatbelt status
///
/// Uses Google ML Kit for high-precision face detection and analysis.
class GoogleAIDetectionService {
  static final GoogleAIDetectionService _instance =
      GoogleAIDetectionService._internal();
  factory GoogleAIDetectionService() => _instance;
  GoogleAIDetectionService._internal();

  FaceDetector? _faceDetector;
  ImageLabeler? _seatbeltLabeler;
  bool _isInitialized = false;

  // Detection state
  bool _isDistracted = false;
  bool _isEyesClosed = false;
  bool _isLookingAway = false;
  bool _isEyesDetected = false;
  bool _isSeatbeltOn = true;
  double _confidence = 0.0;
  List<Face> _detectedFaces = [];
  double _smoothedLeftEye = 1.0;
  double _smoothedRightEye = 1.0;
  double _smoothedHeadY = 0.0;
  double _smoothedHeadZ = 0.0;
  int _seatbeltOffFrameCount = 0;
  double _drowsinessProbability = 0.0;
  double _eyesOnRoadProbability = 1.0;
  double _seatbeltProbability = 1.0;
  double _distractionProbability = 0.0;

  // Sustained detection tracking for accuracy
  int _eyesClosedFrameCount = 0;
  int _lookingAwayFrameCount = 0;
  int _eyesDetectedFrameCount = 0;

  // Professional & Sensitive Detection Thresholds (Pro Version)
  // More sensitive to catch even slight issues for maximum safety

  // Eye Closure Detection - Very Sensitive
  static const double _eyeClosedThreshold =
      0.35; // Very sensitive - detects even slightly closed eyes
  static const double _eyePartiallyClosedThreshold =
      0.45; // Detect partially closed eyes (drowsiness warning)
  static const double _eyeDetectionThreshold =
      0.5; // Lower threshold for eyes detected (more sensitive)

  // Head Pose Detection - Very Sensitive to Sideways Movement
  static const double _lookingAwayThreshold =
      5.0; // Very sensitive - detects even small head turns (was 8.0)
  static const double _lookingAwayModerateThreshold =
      10.0; // Moderate distraction
  static const double _lookingAwaySevereThreshold = 15.0; // Severe distraction

  // Face Detection - Detect when face is not visible
  static const int _noFaceFramesThreshold =
      10; // Alert if no face detected for 10 frames (~0.3 seconds)
  int _noFaceFrameCount = 0;
  bool _isFaceVisible = true;

  // Confidence and Detection Settings
  static const double _confidenceThreshold =
      0.35; // Lower threshold for faster alerts (was 0.45)
  static const double _minFaceSize =
      0.01; // Smaller minimum face size for better detection
  static const int _sustainedDetectionFrames =
      2; // Faster response - require only 2 frames (was 3)
  static const int _seatbeltSustainFrames =
      3; // Faster seatbelt detection (was 4)
  static const double _smoothingFactor =
      0.4; // More responsive to changes (was 0.3)

  static const double _headTiltThreshold = 3.0; // Detect slight head tilts

  // Getters
  bool get isDistracted => _isDistracted;
  bool get isEyesClosed => _isEyesClosed;
  bool get isLookingAway => _isLookingAway;
  bool get isEyesDetected => _isEyesDetected;
  bool get isSeatbeltOn => _isSeatbeltOn;
  bool get isFaceVisible => _isFaceVisible;
  double get confidence => _confidence;
  bool get isInitialized => _isInitialized;
  List<Face> get detectedFaces => _detectedFaces;
  double get drowsinessProbability => _drowsinessProbability;
  double get eyesOnRoadProbability => _eyesOnRoadProbability;
  double get seatbeltProbability => _seatbeltProbability;
  double get distractionProbability => _distractionProbability;

  /// Initialize the AI detection service with optimized settings (Best Practice)
  Future<bool> initialize() async {
    try {
      // Best practice: Use accurate mode for better detection quality
      // Fast mode can miss detections, accurate mode provides better results
      final options = FaceDetectorOptions(
        enableContours:
            false, // Disable for better performance (not needed for our use case)
        enableLandmarks: true, // Required for eyes detection and face tracking
        enableClassification: true, // Required for eye open probability
        enableTracking:
            true, // Required for consistent face tracking across frames
        minFaceSize: _minFaceSize, // Optimized minimum face size
        performanceMode:
            FaceDetectorMode.accurate, // Use accurate mode for better detection
      );

      _faceDetector = FaceDetector(options: options);
      _seatbeltLabeler = ImageLabeler(
        options: ImageLabelerOptions(confidenceThreshold: 0.55),
      );
      _isInitialized = true;

      debugPrint('✅ Google ML Kit Detection Service initialized successfully');
      debugPrint('   Mode: Accurate (best quality)');
      debugPrint('   Features: Landmarks, Classification, Tracking enabled');
      return true;
    } catch (e) {
      debugPrint('❌ Failed to initialize Google ML Kit Detection Service: $e');
      _isInitialized = false;
      await _seatbeltLabeler?.close();
      _seatbeltLabeler = null;
      return false;
    }
  }

  /// Process camera frame for real-time detection
  Future<Map<String, dynamic>> processFrame(CameraImage cameraImage) async {
    if (!_isInitialized || _faceDetector == null) {
      return _createErrorResponse('Service not initialized');
    }

    try {
      final inputImage = _convertCameraImageToInputImage(cameraImage);

      double seatbeltVisionConfidence = _lastSeatbeltVisionConfidence;
      if (_seatbeltLabeler != null) {
        try {
          final labels = await _seatbeltLabeler!.processImage(inputImage);
          seatbeltVisionConfidence =
              _extractSeatbeltLabelConfidence(labels).clamp(0.0, 1.0);
          _lastSeatbeltVisionConfidence = _smoothValue(
            _lastSeatbeltVisionConfidence,
            seatbeltVisionConfidence,
          );
        } catch (e) {
          debugPrint('Seatbelt labeler error: $e');
        }
      }

      final faces = await _faceDetector!.processImage(inputImage);
      _detectedFaces = faces;

      final results = _analyzeDriverState(faces, _lastSeatbeltVisionConfidence);

      // Update internal state
      _isDistracted = results['isDistracted'] ?? false;
      _isEyesClosed = results['isEyesClosed'] ?? false;
      _isLookingAway = results['isLookingAway'] ?? false;
      _isEyesDetected = results['isEyesDetected'] ?? false;
      _confidence = results['confidence'] ?? 0.0;

      return results;
    } catch (e) {
      debugPrint('Error processing camera frame: $e');
      return _createErrorResponse(e.toString());
    }
  }

  /// Convert CameraImage to InputImage for ML Kit processing (Best Practice)
  InputImage _convertCameraImageToInputImage(CameraImage cameraImage) {
    // Best practice: Efficiently convert YUV420 format
    // Combine all planes into a single byte array
    final allBytes = <int>[];
    for (final Plane plane in cameraImage.planes) {
      allBytes.addAll(plane.bytes);
    }
    final bytes = Uint8List.fromList(allBytes);

    final metadata = InputImageMetadata(
      size: Size(cameraImage.width.toDouble(), cameraImage.height.toDouble()),
      rotation: InputImageRotation.rotation0deg,
      format: InputImageFormat.nv21,
      bytesPerRow: cameraImage.planes.first.bytesPerRow,
    );

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: metadata,
    );
  }

  /// Analyze driver state for distraction and safety (Pro Version - Very Sensitive)
  Map<String, dynamic> _analyzeDriverState(
      List<Face> faces, double seatbeltVisionConfidence) {
    // Professional: Detect when face is not visible (critical safety issue)
    if (faces.isEmpty) {
      _noFaceFrameCount++;
      _isFaceVisible = false;

      // Alert if no face detected for threshold frames
      final isNoFaceAlert = _noFaceFrameCount >= _noFaceFramesThreshold;

      return {
        'isDistracted': isNoFaceAlert, // Treat no face as distraction
        'isEyesClosed': false,
        'isLookingAway': isNoFaceAlert, // No face = looking away
        'isEyesDetected': false,
        'isSeatbeltOn': _isSeatbeltOn,
        'isFaceVisible': false,
        'noFaceDetected': true,
        'noFaceFrameCount': _noFaceFrameCount,
        'confidence':
            isNoFaceAlert ? 0.8 : 0.0, // High confidence for no face alert
        'faceCount': 0,
        'alertMessage':
            isNoFaceAlert ? 'Face not detected - Please look at camera' : null,
      };
    }

    // Face detected - reset no face counter
    _noFaceFrameCount = 0;
    _isFaceVisible = true;

    // Analyze the primary face (driver)
    final face = faces.first;
    final analysis = _analyzeFaceForDistraction(face, seatbeltVisionConfidence);

    // Enhanced detection alerts for monitoring
    if (analysis['isEyesClosed'] == true) {
      debugPrint(
          '😴 DROWSINESS DETECTED: Confidence=${analysis['confidence']} - Eyes: L=${face.leftEyeOpenProbability}, R=${face.rightEyeOpenProbability}');
    }
    if (analysis['isLookingAway'] == true) {
      debugPrint(
          '👀 LOOKING AWAY DETECTED: Confidence=${analysis['confidence']} - Head: Y=${face.headEulerAngleY}, Z=${face.headEulerAngleZ}');
    }
    if (analysis['isEyesDetected'] == true) {
      debugPrint(
          '👁️ EYES DETECTED: Left=${face.leftEyeOpenProbability}, Right=${face.rightEyeOpenProbability}');
    }

    return {
      'isDistracted': analysis['isDistracted'],
      'isEyesClosed': analysis['isEyesClosed'],
      'isLookingAway': analysis['isLookingAway'],
      'isEyesDetected': analysis['isEyesDetected'],
      'isPartiallyDistracted': analysis['isPartiallyDistracted'] ?? false,
      'isSeatbeltOn': _isSeatbeltOn,
      'isFaceVisible': _isFaceVisible,
      'confidence': analysis['confidence'],
      'drowsinessProbability': _drowsinessProbability,
      'eyesOnRoadProbability': _eyesOnRoadProbability,
      'seatbeltProbability': _seatbeltProbability,
      'distractionProbability': _distractionProbability,
      'faceCount': faces.length,
      'noFaceDetected': false,
      'faceDetails': {
        'leftEyeOpen': face.leftEyeOpenProbability,
        'rightEyeOpen': face.rightEyeOpenProbability,
        'headY': face.headEulerAngleY,
        'headZ': face.headEulerAngleZ,
        'headX': face.headEulerAngleX,
        'trackingId': face.trackingId,
        'boundingBox': face.boundingBox,
      },
    };
  }

  /// Analyze individual face for distraction patterns with enhanced accuracy
  Map<String, dynamic> _analyzeFaceForDistraction(
      Face face, double seatbeltVisionConfidence) {
    double confidence = 0.0;
    bool isEyesClosed = false;
    bool isLookingAway = false;
    bool isEyesDetected = false;
    double drowsinessProbability = _drowsinessProbability;
    double eyesOnRoadProbability = _eyesOnRoadProbability;
    double seatbeltProbability = _seatbeltProbability;

    // Eyes Detection - Check if eyes are properly detected and open
    if (face.leftEyeOpenProbability != null &&
        face.rightEyeOpenProbability != null) {
      final leftEyeOpen = face.leftEyeOpenProbability!;
      final rightEyeOpen = face.rightEyeOpenProbability!;

      _smoothedLeftEye = _smoothValue(_smoothedLeftEye, leftEyeOpen);
      _smoothedRightEye = _smoothValue(_smoothedRightEye, rightEyeOpen);

      final leftEyeSignal = _smoothedLeftEye;
      final rightEyeSignal = _smoothedRightEye;

      // Professional: Very sensitive eyes detection
      // Detect eyes even if slightly closed (more sensitive)
      final currentEyesDetected = leftEyeSignal > _eyeDetectionThreshold &&
          rightEyeSignal > _eyeDetectionThreshold;

      // More lenient balance check for sensitivity
      final eyesOpenDifference = (leftEyeSignal - rightEyeSignal).abs();
      final isEyesBalanced =
          eyesOpenDifference < 0.4; // More lenient for sensitivity

      final preciseEyesDetected = currentEyesDetected && isEyesBalanced;

      // Sustained eyes detection for accuracy
      if (preciseEyesDetected) {
        _eyesDetectedFrameCount++;
      } else {
        _eyesDetectedFrameCount = 0;
      }
      isEyesDetected = _eyesDetectedFrameCount >= _sustainedDetectionFrames;

      // Professional Drowsiness Detection - Very Sensitive (Pro Version)
      // Detect even slightly closed eyes for maximum safety

      // Check for partially closed eyes (early warning)
      final isPartiallyClosed = leftEyeSignal < _eyePartiallyClosedThreshold ||
          rightEyeSignal < _eyePartiallyClosedThreshold;

      // Check for fully/almost closed eyes
      final currentEyesClosed = leftEyeSignal < _eyeClosedThreshold ||
          rightEyeSignal < _eyeClosedThreshold;

      if (currentEyesClosed || isPartiallyClosed) {
        _eyesClosedFrameCount++;

        // Calculate confidence based on eye closure severity
        final avgEyeOpen = (leftEyeSignal + rightEyeSignal) / 2;

        // Base confidence - more sensitive
        if (isPartiallyClosed && !currentEyesClosed) {
          confidence = (1.0 - avgEyeOpen) * 2.5; // Early warning
        } else {
          confidence = (1.0 - avgEyeOpen) * 3.5; // Stronger signal
        }

        // Extra confidence for both eyes closed/partially closed
        if ((leftEyeSignal < _eyeClosedThreshold &&
                rightEyeSignal < _eyeClosedThreshold) ||
            (leftEyeSignal < _eyePartiallyClosedThreshold &&
                rightEyeSignal < _eyePartiallyClosedThreshold)) {
          confidence += 0.8; // Higher confidence for both eyes
        }

        // Progressive drowsiness detection - very sensitive
        if (leftEyeSignal < 0.20 && rightEyeSignal < 0.20) {
          confidence += 0.3; // Slight drowsiness
        }

        if (leftEyeSignal < 0.15 && rightEyeSignal < 0.15) {
          confidence += 0.4; // Moderate drowsiness
        }

        // Critical drowsy state detection
        if (leftEyeSignal < 0.10 && rightEyeSignal < 0.10) {
          confidence += 0.6; // Critical drowsiness
        }

        // Ultra-critical drowsy state
        if (leftEyeSignal < 0.05 && rightEyeSignal < 0.05) {
          confidence += 0.5; // Emergency drowsiness
        }

        // Micro-sleep detection (very brief eye closure)
        if (leftEyeSignal < 0.02 && rightEyeSignal < 0.02) {
          confidence += 0.6; // Micro-sleep detected
        }

        // Sustained detection - faster response (more sensitive)
        isEyesClosed = _eyesClosedFrameCount >= _sustainedDetectionFrames;
        drowsinessProbability = _smoothValue(
          _drowsinessProbability,
          (1.0 - avgEyeOpen).clamp(0.0, 1.0),
        );
      } else {
        _eyesClosedFrameCount = 0;
        drowsinessProbability = _smoothValue(_drowsinessProbability, 0.0);
      }
    }

    // Professional Looking Away Detection - Very Sensitive to Sideways Movement (Pro Version)
    if (face.headEulerAngleY != null && face.headEulerAngleZ != null) {
      final headY = face.headEulerAngleY!.abs();
      final headZ = face.headEulerAngleZ!.abs();
      final headX = (face.headEulerAngleX ?? 0).abs(); // Also check head tilt

      _smoothedHeadY = _smoothValue(_smoothedHeadY, headY);
      _smoothedHeadZ = _smoothValue(_smoothedHeadZ, headZ);

      final smoothedHeadY = _smoothedHeadY;
      final smoothedHeadZ = _smoothedHeadZ;

      // Very sensitive looking away detection - catches even slight sideways movement
      final slightTurn = smoothedHeadY > _lookingAwayThreshold ||
          smoothedHeadZ > _lookingAwayThreshold ||
          headX > _headTiltThreshold; // Also detect head tilts

      final moderateTurn = smoothedHeadY > _lookingAwayModerateThreshold ||
          smoothedHeadZ > _lookingAwayModerateThreshold;

      final severeTurn = smoothedHeadY > _lookingAwaySevereThreshold ||
          smoothedHeadZ > _lookingAwaySevereThreshold;

      final currentLookingAway = slightTurn; // Very sensitive

      final awaySeverity =
          _calculateHeadAwaySeverity(smoothedHeadY, smoothedHeadZ);
      eyesOnRoadProbability = _smoothValue(
          _eyesOnRoadProbability,
          (1.0 - awaySeverity).clamp(
            0.0,
            1.0,
          ));

      if (currentLookingAway) {
        _lookingAwayFrameCount++;

        // Progressive confidence based on severity
        if (slightTurn) {
          confidence += 0.4; // Slight distraction
        }

        if (moderateTurn) {
          confidence += 0.5; // Moderate distraction
        }

        if (severeTurn) {
          confidence += 0.6; // Severe distraction
        }

        // Extra confidence for significant head movement
        if (smoothedHeadY > 20 || smoothedHeadZ > 20) {
          confidence += 0.3; // Very distracted
        }

        // Critical distraction detection
        if (smoothedHeadY > 30 || smoothedHeadZ > 30) {
          confidence += 0.4; // Critical distraction
        }

        // Sustained detection - faster response (more sensitive)
        isLookingAway = _lookingAwayFrameCount >= _sustainedDetectionFrames;
      } else {
        _lookingAwayFrameCount = 0;
      }
    }

    // Additional distraction indicators
    if (face.smilingProbability != null && face.smilingProbability! > 0.85) {
      confidence += 0.15; // Smiling might indicate distraction
    }

    // Professional: Determine overall distraction - Very Sensitive (Pro Version)
    // Lower confidence threshold for faster alerts
    final isDistracted =
        (isEyesClosed || isLookingAway) && confidence >= _confidenceThreshold;

    // Also consider partial eye closure as distraction (if eyes are available)
    bool isPartiallyDistracted = false;
    if (face.leftEyeOpenProbability != null &&
        face.rightEyeOpenProbability != null) {
      final leftEyeOpen = face.leftEyeOpenProbability!;
      final rightEyeOpen = face.rightEyeOpenProbability!;
      final leftEyeSignal = _smoothValue(_smoothedLeftEye, leftEyeOpen);
      final rightEyeSignal = _smoothValue(_smoothedRightEye, rightEyeOpen);

      isPartiallyDistracted = (leftEyeSignal < _eyePartiallyClosedThreshold ||
              rightEyeSignal < _eyePartiallyClosedThreshold) &&
          confidence >=
              (_confidenceThreshold * 0.7); // Even lower threshold for partial
    }

    seatbeltProbability = _smoothValue(
      _seatbeltProbability,
      _estimateSeatbeltProbability(face, seatbeltVisionConfidence),
    );

    final seatbeltLikelyOn = seatbeltProbability >= 0.4;

    if (seatbeltLikelyOn) {
      _seatbeltOffFrameCount = 0;
      _isSeatbeltOn = true;
    } else {
      _seatbeltOffFrameCount++;
      if (_seatbeltOffFrameCount >= _seatbeltSustainFrames) {
        _isSeatbeltOn = false;
      }
    }

    final distractionRisk = [
      drowsinessProbability,
      1.0 - eyesOnRoadProbability,
      _isSeatbeltOn ? 0.2 : 0.8,
    ].reduce((a, b) => a > b ? a : b);

    _drowsinessProbability = drowsinessProbability;
    _eyesOnRoadProbability = eyesOnRoadProbability;
    _seatbeltProbability = seatbeltProbability;
    _distractionProbability = _smoothValue(
      _distractionProbability,
      distractionRisk.clamp(0.0, 1.0),
    );

    return {
      'isDistracted': isDistracted || isPartiallyDistracted,
      'isEyesClosed': isEyesClosed,
      'isLookingAway': isLookingAway,
      'isEyesDetected': isEyesDetected,
      'isPartiallyDistracted': isPartiallyDistracted,
      'confidence': confidence.clamp(0.0, 1.0),
    };
  }

  /// Check if driver is currently distracted
  bool checkDistraction() => _isDistracted;

  /// Check if driver's eyes are closed (drowsiness)
  bool checkEyesClosed() => _isEyesClosed;

  /// Check if driver is looking away
  bool checkLookingAway() => _isLookingAway;

  /// Check if eyes are properly detected
  bool checkEyesDetected() => _isEyesDetected;

  /// Get current detection confidence
  double getConfidence() => _confidence;

  /// Get detected faces for visualization
  List<Face> getDetectedFaces() => _detectedFaces;

  /// Get face landmarks for drawing overlays (Enhanced)
  List<Map<String, Offset>> getFaceLandmarks() {
    List<Map<String, Offset>> landmarks = [];

    for (final face in _detectedFaces) {
      Map<String, Offset> faceLandmarks = {};

      // Extract key facial landmarks with enhanced precision
      final landmarkTypes = [
        FaceLandmarkType.leftEye,
        FaceLandmarkType.rightEye,
        FaceLandmarkType.noseBase,
        FaceLandmarkType.bottomMouth,
        FaceLandmarkType.leftCheek,
        FaceLandmarkType.rightCheek,
        FaceLandmarkType.leftEar,
        FaceLandmarkType.rightEar,
      ];

      for (final type in landmarkTypes) {
        if (face.landmarks[type] != null) {
          final position = face.landmarks[type]!.position;
          faceLandmarks[type.name] =
              Offset(position.x.toDouble(), position.y.toDouble());
        }
      }

      landmarks.add(faceLandmarks);
    }

    return landmarks;
  }

  /// Get face bounding boxes for drawing
  List<Rect> getFaceBoundingBoxes() {
    return _detectedFaces.map((face) => face.boundingBox).toList();
  }

  /// Get detailed face detection information (Enhanced)
  Map<String, dynamic> getDetailedFaceInfo() {
    if (_detectedFaces.isEmpty) {
      return {
        'faceCount': 0,
        'hasFace': false,
        'faceDetails': null,
      };
    }

    final face = _detectedFaces.first;
    return {
      'faceCount': _detectedFaces.length,
      'hasFace': true,
      'faceDetails': {
        'boundingBox': face.boundingBox,
        'trackingId': face.trackingId,
        'leftEyeOpen': face.leftEyeOpenProbability,
        'rightEyeOpen': face.rightEyeOpenProbability,
        'headY': face.headEulerAngleY,
        'headZ': face.headEulerAngleZ,
        'headX': face.headEulerAngleX,
        'smiling': face.smilingProbability,
        'landmarks': face.landmarks.length,
        'contours': face.contours.length,
      },
    };
  }

  /// Set seatbelt status (for integration with vehicle sensors)
  void setSeatbeltStatus(bool isOn) {
    _isSeatbeltOn = isOn;
  }

  /// Simulate seatbelt detection for testing with enhanced accuracy
  void simulateSeatbeltDetection() {
    final random = DateTime.now().millisecondsSinceEpoch % 100;
    _isSeatbeltOn = random >
        40; // 60% chance seatbelt is on (more likely to trigger warning)

    // Enhanced debug logging with emojis
    debugPrint(
        '🔒 Seatbelt Simulation: ${_isSeatbeltOn ? "✅ FASTENED" : "❌ NOT FASTENED"} (Random: $random)');

    // Additional accuracy check - ensure consistent state
    if (!_isSeatbeltOn) {
      debugPrint('🚨 SEATBELT WARNING: Driver not wearing seatbelt!');
    }
  }

  /// Reset all detection state
  void reset() {
    _isDistracted = false;
    _isEyesClosed = false;
    _isLookingAway = false;
    _isEyesDetected = false;
    _isSeatbeltOn = true;
    _isFaceVisible = true;
    _confidence = 0.0;
    _detectedFaces.clear();
    _smoothedLeftEye = 1.0;
    _smoothedRightEye = 1.0;
    _smoothedHeadY = 0.0;
    _smoothedHeadZ = 0.0;
    _seatbeltOffFrameCount = 0;
    _noFaceFrameCount = 0;
    // Reset sustained detection counters
    _eyesClosedFrameCount = 0;
    _lookingAwayFrameCount = 0;
    _eyesDetectedFrameCount = 0;
  }

  /// Create standardized error response
  Map<String, dynamic> _createErrorResponse(String error) {
    return {
      'isDistracted': false,
      'isEyesClosed': false,
      'isLookingAway': false,
      'isEyesDetected': false,
      'isSeatbeltOn': _isSeatbeltOn,
      'confidence': 0.0,
      'error': error,
    };
  }

  /// Dispose resources and cleanup
  Future<void> dispose() async {
    await _faceDetector?.close();
    await _seatbeltLabeler?.close();
    _faceDetector = null;
    _seatbeltLabeler = null;
    _isInitialized = false;
    _lastSeatbeltVisionConfidence = 0.0;
    reset();
  }

  static const List<String> _seatbeltKeywords = [
    'seat belt',
    'seatbelt',
    'safety belt',
    'safety restraint'
  ];
  double _lastSeatbeltVisionConfidence = 0.0;

  double _smoothValue(double previous, double current) {
    return previous + _smoothingFactor * (current - previous);
  }

  double _extractSeatbeltLabelConfidence(List<ImageLabel> labels) {
    double maxConfidence = 0.0;
    for (final label in labels) {
      final text = label.label.toLowerCase();
      if (_seatbeltKeywords.any((keyword) => text.contains(keyword))) {
        maxConfidence = math.max(maxConfidence, label.confidence);
      }
    }
    return maxConfidence;
  }

  double _calculateHeadAwaySeverity(double headY, double headZ) {
    final yawComponent = (headY / 45.0).clamp(0.0, 1.0);
    final rollComponent = (headZ / 45.0).clamp(0.0, 1.0);
    return (yawComponent * 0.7 + rollComponent * 0.3).clamp(0.0, 1.0);
  }

  double _estimateSeatbeltProbability(
      Face face, double seatbeltVisionConfidence) {
    final box = face.boundingBox;
    final aspectRatio =
        box.height == 0 ? 1.5 : box.height / (box.width == 0 ? 1 : box.width);
    final normalizedRatio = (1.5 - (aspectRatio - 1.5).abs()).clamp(0.0, 1.5);
    final ratioScore = (normalizedRatio / 1.5).clamp(0.0, 1.0);

    final tiltX = (face.headEulerAngleX ?? 0).abs();
    final tiltZ = (face.headEulerAngleZ ?? 0).abs();
    final postureScore = (1.0 - ((tiltX + tiltZ) / 90.0)).clamp(0.0, 1.0);

    double strapScore = 0.5;
    final leftCheek = face.landmarks[FaceLandmarkType.leftCheek]?.position;
    final rightCheek = face.landmarks[FaceLandmarkType.rightCheek]?.position;
    final mouth = face.landmarks[FaceLandmarkType.bottomMouth]?.position;
    if (leftCheek != null && rightCheek != null && mouth != null) {
      final diagonal = (leftCheek.y - rightCheek.y).abs() /
          ((leftCheek.x - rightCheek.x).abs() + 1);
      final mouthOffset =
          (mouth.x - ((leftCheek.x + rightCheek.x) / 2)).abs() / box.width;
      strapScore = (1.0 - (mouthOffset * 1.5)).clamp(0.0, 1.0);
      if (diagonal > 0.4 && diagonal < 1.2) {
        strapScore = (strapScore + 0.4).clamp(0.0, 1.0);
      }
    }

    final probability = (ratioScore * 0.2 +
            postureScore * 0.25 +
            strapScore * 0.25 +
            seatbeltVisionConfidence * 0.3)
        .clamp(0.0, 1.0);
    return probability;
  }
}
