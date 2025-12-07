import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Enhanced Detector Painter for precise face detection visualization
///
/// Shows detailed face overlays including:
/// - Face bounding boxes with enhanced precision
/// - Eyes detection with specific eye landmarks
/// - Distraction indicators with color-coded status
/// - Real-time confidence and status information
class DetectorPainter extends CustomPainter {
  final List<Face> detectedFaces;
  final bool isDistracted;
  final bool isEyesClosed;
  final bool isLookingAway;
  final bool isYawning;
  final bool isEyesDetected;
  final bool isSeatbeltOn;
  final double confidence;

  DetectorPainter({
    required this.detectedFaces,
    required this.isDistracted,
    required this.isEyesClosed,
    required this.isLookingAway,
    required this.isYawning,
    required this.isEyesDetected,
    required this.isSeatbeltOn,
    required this.confidence,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Performance optimization: Only draw if faces are detected
    if (detectedFaces.isEmpty) return;

    // Draw face rectangles and landmarks with enhanced precision (optimized)
    for (final face in detectedFaces) {
      _drawFaceBoundingBox(canvas, face);
      _drawFaceLandmarks(canvas, face);
      // Skip face info for better performance
      // _drawFaceInfo(canvas, face);
    }

    // Draw simplified status overlay for better performance (reduced frequency)
    if (detectedFaces.isNotEmpty) {
      _drawSimplifiedStatusOverlay(canvas, size);
    }
  }

  /// Draw minimal face bounding box
  void _drawFaceBoundingBox(Canvas canvas, Face face) {
    final rect = face.boundingBox;
    
    // Determine color based on detection status
    Color boxColor;
    if (isDistracted) {
      boxColor = Colors.red;
    } else if (isEyesClosed) {
      boxColor = Colors.orange;
    } else if (isLookingAway) {
      boxColor = Colors.amber;
    } else if (isEyesDetected) {
      boxColor = const Color(0xFF01c030); // Green
    } else {
      boxColor = Colors.blue;
    }

    // Minimal: Simple bounding box
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = boxColor;

    canvas.drawRect(rect, paint);

    // Minimal corner indicators
    _drawCornerIndicators(canvas, rect, boxColor);
  }

  /// Draw minimal corner indicators
  void _drawCornerIndicators(Canvas canvas, Rect rect, Color color) {
    final cornerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    const cornerLength = 15.0;

    // Top-left corner (L-shaped)
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.left + cornerLength, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.left, rect.top + cornerLength),
      cornerPaint,
    );

    // Top-right corner (L-shaped)
    canvas.drawLine(
      Offset(rect.right, rect.top),
      Offset(rect.right - cornerLength, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.top),
      Offset(rect.right, rect.top + cornerLength),
      cornerPaint,
    );

    // Bottom-left corner (L-shaped)
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.left + cornerLength, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.left, rect.bottom - cornerLength),
      cornerPaint,
    );

    // Bottom-right corner (L-shaped)
    canvas.drawLine(
      Offset(rect.right, rect.bottom),
      Offset(rect.right - cornerLength, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.bottom),
      Offset(rect.right, rect.bottom - cornerLength),
      cornerPaint,
    );
  }

  /// Draw minimal face label (removed for minimal UI)
  void _drawFaceLabel(Canvas canvas, Face face) {
    // Minimal UI - no label overlay
  }

  /// Draw enhanced face landmarks with eyes detection focus
  void _drawFaceLandmarks(Canvas canvas, Face face) {
    // Draw eye landmarks with enhanced visualization
    _drawEyeLandmarks(canvas, face);

    // Draw other facial landmarks
    _drawOtherLandmarks(canvas, face);
  }

  /// Draw minimal eye landmarks
  void _drawEyeLandmarks(Canvas canvas, Face face) {
    // Left eye - minimal dot
    if (face.landmarks[FaceLandmarkType.leftEye] != null) {
      final position = face.landmarks[FaceLandmarkType.leftEye]!.position;
      final eyePos = Offset(position.x.toDouble(), position.y.toDouble());

      Color eyeColor = isEyesClosed ? Colors.red : Colors.blue;

      final eyePaint = Paint()
        ..color = eyeColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(eyePos, 4.0, eyePaint);
    }

    // Right eye - minimal dot
    if (face.landmarks[FaceLandmarkType.rightEye] != null) {
      final position = face.landmarks[FaceLandmarkType.rightEye]!.position;
      final eyePos = Offset(position.x.toDouble(), position.y.toDouble());

      Color eyeColor = isEyesClosed ? Colors.red : Colors.blue;

      final eyePaint = Paint()
        ..color = eyeColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(eyePos, 4.0, eyePaint);
    }
  }

  /// Draw minimal other landmarks (removed for minimal UI)
  void _drawOtherLandmarks(Canvas canvas, Face face) {
    // Minimal UI - no additional landmarks
  }

  /// Draw landmark labels for better identification
  void _drawLandmarkLabel(
      Canvas canvas, Offset position, String label, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(position.dx - textPainter.width / 2, position.dy - 15),
    );
  }

  /// Draw face information overlay
  void _drawFaceInfo(Canvas canvas, Face face) {
    if (face.leftEyeOpenProbability != null &&
        face.rightEyeOpenProbability != null) {
      final rect = face.boundingBox;
      final leftEyeProb = (face.leftEyeOpenProbability! * 100).toInt();
      final rightEyeProb = (face.rightEyeOpenProbability! * 100).toInt();

      final infoText = 'L:$leftEyeProb% R:$rightEyeProb%';

      final textPainter = TextPainter(
        text: TextSpan(
          text: infoText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
      );

      textPainter.layout();

      final infoRect = Rect.fromLTWH(
        rect.left,
        rect.bottom + 5,
        textPainter.width + 8,
        15,
      );

      // Draw background
      final backgroundPaint = Paint()
        ..color = Colors.black.withOpacity(0.7)
        ..style = PaintingStyle.fill;

      canvas.drawRect(infoRect, backgroundPaint);

      // Draw text
      textPainter.paint(
        canvas,
        Offset(rect.left + 4, rect.bottom + 7),
      );
    }
  }

  /// Draw minimal status overlay
  void _drawSimplifiedStatusOverlay(Canvas canvas, Size size) {
    const overlayHeight = 85.0; // Minimal height
    final overlayRect = Rect.fromLTWH(
      0,
      size.height - overlayHeight,
      size.width,
      overlayHeight,
    );

    // Minimal background
    final backgroundPaint = Paint()
      ..color = Colors.black.withOpacity(0.6)
      ..style = PaintingStyle.fill;

    final rrect = RRect.fromRectAndCorners(
      overlayRect,
      topLeft: const Radius.circular(15),
      topRight: const Radius.circular(15),
    );
    canvas.drawRRect(rrect, backgroundPaint);

    // Draw minimal status indicators (centered at bottom)
    _drawSimpleStatusIndicators(canvas, size, overlayHeight);
  }

  /// Draw minimal status indicators (centered at bottom)
  void _drawSimpleStatusIndicators(
      Canvas canvas, Size size, double overlayHeight) {
    const indicatorSize = 30.0; // Minimal size
    const spacing = 75.0; // Balanced spacing
    // Center the indicators properly (3 indicators)
    // Calculate total width: indicator + spacing + indicator + spacing + indicator
    const totalWidth = (indicatorSize * 3) + (spacing * 2);
    final startX = (size.width - totalWidth) / 2;
    // Position icons centered vertically in overlay
    final iconY = size.height - overlayHeight / 2;
    // Position labels below icons
    final labelY = iconY + indicatorSize / 2 + 12;
    
    // Calculate center positions for each indicator
    final center1 = startX + indicatorSize / 2;
    final center2 = startX + indicatorSize + spacing + indicatorSize / 2;
    final center3 = startX + (indicatorSize * 2) + (spacing * 2) + indicatorSize / 2;

    // Distraction indicator (centered)
    _drawModernIndicator(
      canvas,
      Offset(center1, iconY),
      indicatorSize,
      'Distracted',
      isDistracted ? Colors.red : const Color(0xFF01c030),
      isDistracted ? '⚠' : '✓',
      labelY,
    );

    // Drowsiness indicator (centered)
    _drawModernIndicator(
      canvas,
      Offset(center2, iconY),
      indicatorSize,
      'Drowsy',
      isEyesClosed ? Colors.red : const Color(0xFF01c030),
      isEyesClosed ? '⚠' : '✓',
      labelY,
    );

    // Seatbelt indicator (centered)
    _drawModernIndicator(
      canvas,
      Offset(center3, iconY),
      indicatorSize,
      'Seatbelt',
      isSeatbeltOn ? const Color(0xFF01c030) : Colors.red,
      isSeatbeltOn ? '✓' : '✗',
      labelY,
    );
  }

  /// Draw minimal indicator with status icon
  void _drawModernIndicator(
      Canvas canvas, Offset iconPosition, double size, String label, Color color, String statusIcon, double labelY) {
    // Minimal: Simple circle only
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(iconPosition, size / 2, paint);

    // Minimal border
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(iconPosition, size / 2, borderPaint);

    // Draw status icon (centered)
    final iconPainter = TextPainter(
      text: TextSpan(
        text: statusIcon,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.4,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    iconPainter.layout();
    iconPainter.paint(
      canvas,
      Offset(
        iconPosition.dx - iconPainter.width / 2,
        iconPosition.dy - iconPainter.height / 2,
      ),
    );

    // Draw label below (minimal styling)
    final labelPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    labelPainter.layout();
    labelPainter.paint(
      canvas,
      Offset(
        iconPosition.dx - labelPainter.width / 2,
        labelY,
      ),
    );
  }

  /// Draw enhanced status overlay
  void _drawStatusOverlay(Canvas canvas, Size size) {
    const overlayHeight = 140.0;
    final overlayRect = Rect.fromLTWH(
      0,
      size.height - overlayHeight,
      size.width,
      overlayHeight,
    );

    // Draw background with gradient effect
    final backgroundPaint = Paint()
      ..color = Colors.black.withOpacity(0.8)
      ..style = PaintingStyle.fill;

    canvas.drawRect(overlayRect, backgroundPaint);

    // Draw status text
    final statusText = _getStatusText();
    final statusColor = _getStatusColor();

    final textPainter = TextPainter(
      text: TextSpan(
        text: statusText,
        style: TextStyle(
          color: statusColor,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();

    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        size.height - overlayHeight + 15,
      ),
    );

    // Draw confidence text
    final confidenceText =
        'Confidence: ${(confidence * 100).toStringAsFixed(1)}%';
    final confidencePainter = TextPainter(
      text: TextSpan(
        text: confidenceText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    confidencePainter.layout();

    confidencePainter.paint(
      canvas,
      Offset(
        (size.width - confidencePainter.width) / 2,
        size.height - overlayHeight + 45,
      ),
    );

    // Draw enhanced status indicators
    _drawEnhancedStatusIndicators(canvas, size, overlayHeight);
  }

  /// Draw enhanced status indicators with eyes detection
  void _drawEnhancedStatusIndicators(
      Canvas canvas, Size size, double overlayHeight) {
    const indicatorSize = 25.0;
    const spacing = 80.0;
    final startX = (size.width - (spacing * 4)) / 2;
    final y = size.height - overlayHeight + 75;

    // Eyes Detection indicator
    _drawDetailedIndicator(
      canvas,
      Offset(startX, y),
      indicatorSize,
      'Eyes',
      isEyesDetected ? Colors.blue : Colors.grey,
      isEyesDetected ? 'DETECTED' : 'NOT DETECTED',
    );

    // Distraction indicator
    _drawDetailedIndicator(
      canvas,
      Offset(startX + spacing, y),
      indicatorSize,
      'Distracted',
      isDistracted ? Colors.red : Colors.green,
      isDistracted ? 'YES' : 'NO',
    );

    // Eyes Closed indicator
    _drawDetailedIndicator(
      canvas,
      Offset(startX + spacing * 2, y),
      indicatorSize,
      'Drowsy',
      isEyesClosed ? Colors.red : Colors.green,
      isEyesClosed ? 'YES' : 'NO',
    );

    // Looking Away indicator
    _drawDetailedIndicator(
      canvas,
      Offset(startX + spacing * 3, y),
      indicatorSize,
      'Looking',
      isLookingAway ? Colors.orange : Colors.green,
      isLookingAway ? 'AWAY' : 'FOCUSED',
    );
  }

  /// Draw enhanced indicator with status text (for detailed overlay)
  void _drawDetailedIndicator(Canvas canvas, Offset position, double size,
      String label, Color color, String status) {
    // Draw circle with border
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawCircle(position, size / 2, paint);
    canvas.drawCircle(position, size / 2, borderPaint);

    // Draw label with spacing from circle
    final labelPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    labelPainter.layout();

    labelPainter.paint(
      canvas,
      Offset(
        position.dx - labelPainter.width / 2,
        position.dy - size / 2 - 12, // More spacing from circle
      ),
    );

    // Draw status with spacing from label
    final statusPainter = TextPainter(
      text: TextSpan(
        text: status,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    statusPainter.layout();

    statusPainter.paint(
      canvas,
      Offset(
        position.dx - statusPainter.width / 2,
        position.dy + size / 2 + 8, // More spacing from circle
      ),
    );
  }

  String _getStatusText() {
    if (isDistracted) {
      if (isEyesClosed) {
        return 'DROWSINESS DETECTED!';
      } else if (isLookingAway) {
        return 'LOOKING AWAY DETECTED!';
      } else {
        return 'DISTRACTED DRIVING DETECTED!';
      }
    } else if (isEyesDetected) {
      return 'EYES DETECTED - SAFE DRIVING';
    } else {
      return 'FACE DETECTED - MONITORING';
    }
  }

  Color _getStatusColor() {
    if (isDistracted) {
      return Colors.red;
    } else if (isEyesDetected) {
      return Colors.green;
    } else {
      return Colors.orange;
    }
  }

  @override
  bool shouldRepaint(DetectorPainter oldDelegate) {
    return oldDelegate.detectedFaces != detectedFaces ||
        oldDelegate.isDistracted != isDistracted ||
        oldDelegate.isEyesClosed != isEyesClosed ||
        oldDelegate.isLookingAway != isLookingAway ||
        oldDelegate.isYawning != isYawning ||
        oldDelegate.isEyesDetected != isEyesDetected ||
        oldDelegate.isSeatbeltOn != isSeatbeltOn ||
        oldDelegate.confidence != confidence;
  }
}
