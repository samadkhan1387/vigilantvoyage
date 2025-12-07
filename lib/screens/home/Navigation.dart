import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_tts/flutter_tts.dart';

const String _googleMapsApiKey = 'AIzaSyCrllZ5T4c5x2013prkiwZpIBWVpmuuMlY';

class NavigationScreen extends StatefulWidget {
  const NavigationScreen({super.key});

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  bool _locationPermissionGranted = false;
  double? _currentLat;
  double? _currentLng;
  double? _destinationLat;
  double? _destinationLng;
  String? _destinationName;
  String? _destinationAddress;
  bool _isNavigating = false;
  bool _isSearching = false;
  List<Map<String, dynamic>> _searchResults = [];
  final TextEditingController _searchController = TextEditingController();
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  final PolylinePoints _polylinePoints = PolylinePoints();
  final Set<Factory<OneSequenceGestureRecognizer>> _gestureRecognizers = {
    Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
  };
  String? _placesSessionToken;
  StreamSubscription<Position>? _positionSubscription;
  List<Map<String, String>> _routeSteps = [];
  int _currentStepIndex = 0;
  String? _routeDistanceText;
  String? _routeDurationText;
  bool _isRouteExpanded = false;
  FlutterTts? _flutterTts;
  bool _ttsInitialized = false;

  @override
  void initState() {
    super.initState();
    _getUserLocation();
    _initTts();
  }

  /// Initialize Text-to-Speech
  Future<void> _initTts() async {
    _flutterTts = FlutterTts();
    await _flutterTts?.setLanguage("en-US");
    await _flutterTts?.setSpeechRate(0.5);
    await _flutterTts?.setVolume(1.0);
    await _flutterTts?.setPitch(1.0);
    _ttsInitialized = true;
  }

  /// Speak navigation instruction
  Future<void> _speakStep(String instruction) async {
    if (!_ttsInitialized || _flutterTts == null) return;

    try {
      // Stop any ongoing speech
      await _flutterTts?.stop();

      // Clean the instruction text using existing method
      String cleanInstruction = _cleanInstruction(instruction);

      if (cleanInstruction.isNotEmpty) {
        await _flutterTts?.speak(cleanInstruction);
      }
    } catch (e) {
      print('Error speaking: $e');
    }
  }

  String _cleanInstruction(String htmlInstruction) {
    final withoutTags = htmlInstruction.replaceAll(RegExp(r'<[^>]*>'), ' ');
    return withoutTags
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    if (_currentLat != null && _currentLng != null) {
      _mapController!.moveCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_currentLat!, _currentLng!),
          15,
        ),
      );
    }
  }

  void _updateMarkers() {
    final markers = <Marker>{};

    if (_currentLat != null && _currentLng != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current'),
          position: LatLng(_currentLat!, _currentLng!),
          infoWindow: const InfoWindow(title: 'Current Location'),
        ),
      );
    }

    if (_destinationLat != null && _destinationLng != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: LatLng(_destinationLat!, _destinationLng!),
          infoWindow: InfoWindow(
            title: _destinationName ?? 'Destination',
            snippet: _destinationAddress,
          ),
        ),
      );
    }

    setState(() {
      _markers = markers;
    });
  }

  void _clearRoute() {
    setState(() {
      _polylines = {};
      _routeSteps = [];
      _currentStepIndex = 0;
      _routeDistanceText = null;
      _routeDurationText = null;
    });
  }

  Future<void> _selectDestinationFromLatLng(
      {required double lat,
      required double lng,
      String? title,
      String? description}) async {
    setState(() {
      _destinationLat = lat;
      _destinationLng = lng;
      _destinationName = title ?? 'Pinned Location';
      _destinationAddress = description;
      _searchResults = [];
      _placesSessionToken = null;
    });

    _clearRoute();
    _updateMarkers();
    await _generateRoute();
  }

  void _drawRoute(List<List<double>> routeCoordinates) {
    if (routeCoordinates.isEmpty) return;

    final List<LatLng> points =
        routeCoordinates.map((coord) => LatLng(coord[0], coord[1])).toList();

    setState(() {
      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          color: const Color(0xFF01c030),
          width: 5,
          points: points,
        ),
      };
    });

    _fitCameraToBounds(points);
  }

  void _fitCameraToBounds(List<LatLng> points) {
    if (_mapController == null || points.isEmpty) return;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      if (point.latitude < minLat) minLat = point.latitude;
      if (point.latitude > maxLat) maxLat = point.latitude;
      if (point.longitude < minLng) minLng = point.longitude;
      if (point.longitude > maxLng) maxLng = point.longitude;
    }

    if (minLat == maxLat) {
      minLat -= 0.001;
      maxLat += 0.001;
    }
    if (minLng == maxLng) {
      minLng -= 0.001;
      maxLng += 0.001;
    }

    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );

    _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 60));
  }

  /// ✅ Fetch User Location
  Future<void> _getUserLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      setState(() {
        _currentLat = position.latitude;
        _currentLng = position.longitude;
        _locationPermissionGranted = true;
      });

      _updateMarkers();

      if (_mapController != null) {
        _mapController!.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(_currentLat!, _currentLng!),
            15,
          ),
        );
      }

      await _startPositionStream();
    }
  }

  /// ✅ Move to User Location (FAB Button Action)
  void _moveToUser() {
    if (_locationPermissionGranted &&
        _currentLat != null &&
        _currentLng != null &&
        _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_currentLat!, _currentLng!),
          16,
        ),
      );
    }
  }

  Uri _buildUri(String path, Map<String, String> queryParameters) {
    return Uri.https('maps.googleapis.com', path, queryParameters);
  }

  Map<String, String>? get _currentStep {
    if (_routeSteps.isEmpty || _currentStepIndex >= _routeSteps.length) {
      return null;
    }
    return _routeSteps[_currentStepIndex];
  }

  void _goToNextStep() {
    if (_routeSteps.isEmpty) return;
    if (_currentStepIndex < _routeSteps.length - 1) {
      setState(() {
        _currentStepIndex++;
      });
      // Speak the next step
      final nextStep = _currentStep;
      if (nextStep != null && nextStep['instruction'] != null) {
        _speakStep(nextStep['instruction']!);
      }
    } else {
      _speakStep("You have arrived at your destination");
      _stopNavigation();
    }
  }

  void _goToPreviousStep() {
    if (_routeSteps.isEmpty) return;
    setState(() {
      if (_currentStepIndex > 0) {
        _currentStepIndex--;
      }
    });
  }

  void _ensurePlacesSessionToken() {
    _placesSessionToken ??= const Uuid().v4();
  }

  Future<void> _startPositionStream() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) {
      setState(() {
        _locationPermissionGranted = false;
      });
      return;
    }

    _positionSubscription?.cancel();
    const settings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 5,
    );

    _positionSubscription =
        Geolocator.getPositionStream(locationSettings: settings).listen(
      (position) {
        setState(() {
          _currentLat = position.latitude;
          _currentLng = position.longitude;
          _locationPermissionGranted = true;
        });
        _updateMarkers();
        if (_isNavigating) {
          _handleLiveNavigation(position);
        }
      },
      onError: (error) {
        print('Location stream error: $error');
      },
    );
  }

  void _stopPositionStream() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  void _handleLiveNavigation(Position position) {
    if (_destinationLat == null || _destinationLng == null) return;

    final userLatLng = LatLng(position.latitude, position.longitude);

    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLng(userLatLng),
      );
    }

    final distanceToDestination = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      _destinationLat!,
      _destinationLng!,
    );

    if (distanceToDestination <= 25) {
      _stopNavigation(arrived: true);
      return;
    }

    final step = _currentStep;
    if (step == null) return;

    final stepLat = double.tryParse(step['end_lat'] ?? '');
    final stepLng = double.tryParse(step['end_lng'] ?? '');

    if (stepLat == null || stepLng == null) return;

    final distanceToStep = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      stepLat,
      stepLng,
    );

    if (distanceToStep <= 20) {
      _goToNextStep();
    }
  }

  /// ✅ Search for destination using Google Places Autocomplete API
  Future<void> _searchDestination(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    _ensurePlacesSessionToken();

    final params = <String, String>{
      'input': query,
      'key': _googleMapsApiKey,
      'components': 'country:pk',
      'sessiontoken': _placesSessionToken!,
    };

    if (_currentLat != null && _currentLng != null) {
      params['location'] = '${_currentLat!},${_currentLng!}';
      params['radius'] = '50000';
    }

    final uri = _buildUri('/maps/api/place/autocomplete/json', params);

    try {
      final response = await http.get(uri);
      final data = json.decode(response.body);
      final status = data['status']?.toString() ?? 'UNKNOWN_ERROR';

      if (status == 'OK' || status == 'ZERO_RESULTS') {
        final predictions = data['predictions'] as List<dynamic>? ?? [];

        setState(() {
          _searchResults = predictions.map((prediction) {
            final formatting = prediction['structured_formatting'] ?? {};
            return {
              'main_text': formatting['main_text'] ?? prediction['description'],
              'secondary_text': formatting['secondary_text'] ?? '',
              'description': prediction['description'],
              'place_id': prediction['place_id'],
            };
          }).toList();
          _isSearching = false;
        });

        if (status == 'ZERO_RESULTS' && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('No places found for that query. Try another keyword.'),
            ),
          );
        }
        return;
      }

      final errorMessage =
          data['error_message']?.toString() ?? 'Places search failed ($status)';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
          ),
        );
      }

      setState(() {
        _searchResults = [];
        _isSearching = false;
      });

      print('Google Places API error ($status): ${response.body}');
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
      print('Error searching destination: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to search right now. Check your internet.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// ✅ Select destination from search results
  void _onDestinationSelected(Map<String, dynamic> place) async {
    final placeId = place['place_id'];
    if (placeId == null) return;

    final uri = _buildUri('/maps/api/place/details/json', {
      'place_id': placeId,
      'fields': 'name,formatted_address,geometry/location',
      'key': _googleMapsApiKey,
    });

    try {
      final response = await http.get(uri);
      if (response.statusCode != 200) {
        print('Place details error: ${response.body}');
        return;
      }

      final data = json.decode(response.body);
      if (data['status'] != 'OK') {
        print('Place details status: ${data['status']}');
        return;
      }

      final result = data['result'];
      final location = result['geometry']['location'];

      await _selectDestinationFromLatLng(
        lat: (location['lat'] as num).toDouble(),
        lng: (location['lng'] as num).toDouble(),
        title: result['name'],
        description: result['formatted_address'],
      );
    } catch (e) {
      print('Error selecting destination: $e');
    }
  }

  /// ✅ Generate route using Google Directions API
  Future<void> _generateRoute() async {
    if (_currentLat == null ||
        _currentLng == null ||
        _destinationLat == null ||
        _destinationLng == null) {
      print('❌ Cannot generate route: Missing coordinates');
      return;
    }

    final uri = _buildUri('/maps/api/directions/json', {
      'origin': '${_currentLat!},${_currentLng!}',
      'destination': '${_destinationLat!},${_destinationLng!}',
      'mode': 'driving',
      'key': _googleMapsApiKey,
    });

    try {
      final response = await http.get(uri);
      if (response.statusCode != 200) {
        print('Directions API error: ${response.body}');
        _clearRoute();
        return;
      }

      final data = json.decode(response.body);
      final routes = data['routes'] as List<dynamic>? ?? [];

      if (routes.isEmpty) {
        print('❌ No routes found');
        _clearRoute();
        return;
      }

      final overviewPolyline = routes[0]['overview_polyline']?['points'];
      if (overviewPolyline == null) {
        print('❌ No polyline data in route');
        _clearRoute();
        return;
      }

      final decodedPoints =
          _polylinePoints.decodePolyline(overviewPolyline.toString());

      final routeCoordinates = decodedPoints
          .map((point) => [point.latitude, point.longitude])
          .toList();

      List<Map<String, String>> stepsData = [];
      String? distanceText;
      String? durationText;

      final legs = routes[0]['legs'] as List<dynamic>? ?? [];
      if (legs.isNotEmpty) {
        final leg = legs[0];
        distanceText = leg['distance']?['text']?.toString();
        durationText = leg['duration']?['text']?.toString();
        final steps = leg['steps'] as List<dynamic>? ?? [];
        stepsData = steps.map((step) {
          final endLocation = step['end_location'];
          final endLat = (endLocation?['lat'] as num?)?.toDouble();
          final endLng = (endLocation?['lng'] as num?)?.toDouble();
          return {
            'instruction':
                _cleanInstruction(step['html_instructions']?.toString() ?? ''),
            'distance': step['distance']?['text']?.toString() ?? '',
            'duration': step['duration']?['text']?.toString() ?? '',
            'end_lat': endLat?.toString() ?? '',
            'end_lng': endLng?.toString() ?? '',
          };
        }).toList();
      }

      setState(() {
        _routeSteps = stepsData;
        _routeDistanceText = distanceText;
        _routeDurationText = durationText;
        _currentStepIndex = 0;
      });

      _drawRoute(routeCoordinates);
      print('✅ Route updated on map with ${routeCoordinates.length} points');
    } catch (e) {
      print('❌ Error generating route: $e');
      _clearRoute();
    }
  }

  /// ✅ Start navigation
  Future<void> _startNavigation() async {
    if (_destinationLat == null ||
        _destinationLng == null ||
        _currentLat == null ||
        _currentLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Missing location data to start navigation'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    await _startPositionStream();
    await _generateRoute();

    if (_routeSteps.isEmpty) {
      setState(() {
        _isNavigating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to load navigation steps'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Navigation started to $_destinationName'),
        backgroundColor: const Color(0xFF01c030),
      ),
    );

    // Speak the first step
    if (_routeSteps.isNotEmpty && _routeSteps[0]['instruction'] != null) {
      _speakStep(_routeSteps[0]['instruction']!);
    }
  }

  /// ✅ Stop navigation
  void _stopNavigation({bool arrived = false}) {
    setState(() {
      _isNavigating = false;
      _destinationLat = null;
      _destinationLng = null;
      _destinationName = null;
      _destinationAddress = null;
    });

    _searchController.clear();

    _clearRoute();
    _updateMarkers();

    if (arrived && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have arrived at your destination'),
          backgroundColor: Color(0xFF01c030),
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController?.dispose();
    _positionSubscription?.cancel();
    _flutterTts?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            /// ✅ Google Map Widget
            SizedBox.expand(
              child: GoogleMap(
                onMapCreated: _onMapCreated,
                initialCameraPosition: CameraPosition(
                  target:
                      LatLng(_currentLat ?? 33.6844, _currentLng ?? 73.0479),
                  zoom: 14.5,
                ),
                markers: _markers,
                polylines: _polylines,
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: true,
                zoomGesturesEnabled: true,
                scrollGesturesEnabled: true,
                rotateGesturesEnabled: true,
                tiltGesturesEnabled: true,
                compassEnabled: true,
                trafficEnabled: false,
                gestureRecognizers: _gestureRecognizers,
                onLongPress: (latLng) {
                  _selectDestinationFromLatLng(
                    lat: latLng.latitude,
                    lng: latLng.longitude,
                    title: 'Pinned Location',
                    description:
                        'Lat: ${latLng.latitude.toStringAsFixed(5)}, Lng: ${latLng.longitude.toStringAsFixed(5)}',
                  );
                },
              ),
            ),

            // Minimal Search Bar
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    if (value.length > 2) {
                      _searchDestination(value);
                    } else {
                      setState(() {
                        _searchResults = [];
                      });
                    }
                  },
                  decoration: InputDecoration(
                    hintText: "Search",
                    hintStyle: GoogleFonts.urbanist(
                      color: Colors.grey.shade500,
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Colors.grey,
                      size: 20,
                    ),
                    suffixIcon: _isSearching
                        ? const Padding(
                            padding: EdgeInsets.all(10.0),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF01c030),
                              ),
                            ),
                          )
                        : _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                color: Colors.grey,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchResults = [];
                                  });
                                },
                              )
                            : null,
                  ),
                ),
              ),
            ),

            // Minimal Search Results
            if (_searchResults.isNotEmpty)
              Positioned(
                top: 108,
                left: 16,
                right: 16,
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.35,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: _searchResults.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: Colors.grey.shade200,
                    ),
                    itemBuilder: (context, index) {
                      final place = _searchResults[index];
                      final String primary = (place['main_text'] as String?) ??
                          (place['description'] as String?) ??
                          '';

                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        leading: const Icon(
                          Icons.place,
                          color: Color(0xFF01c030),
                          size: 20,
                        ),
                        title: Text(
                          primary,
                          style: GoogleFonts.urbanist(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        onTap: () {
                          _onDestinationSelected(place);
                          _searchController.clear();
                          setState(() {
                            _searchResults = [];
                          });
                        },
                      );
                    },
                  ),
                ),
              ),

            // Ultra Minimal Bottom Sheet
            if (_destinationLat != null)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Drag handle
                        Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Destination & Route - Single line
                        Row(
                          children: [
                            const Icon(
                              Icons.place,
                              color: Colors.red,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _destinationName ?? "Destination",
                                style: GoogleFonts.urbanist(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_routeDistanceText != null ||
                                _routeDurationText != null) ...[
                              if (_routeDistanceText != null) ...[
                                Text(
                                  _routeDistanceText!,
                                  style: GoogleFonts.urbanist(
                                    fontSize: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                              if (_routeDistanceText != null &&
                                  _routeDurationText != null)
                                Text(
                                  ' • ',
                                  style: GoogleFonts.urbanist(
                                    fontSize: 13,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                              if (_routeDurationText != null)
                                Text(
                                  _routeDurationText!,
                                  style: GoogleFonts.urbanist(
                                    fontSize: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                            ],
                            if (!_isNavigating) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => _stopNavigation(),
                                child: const Icon(
                                  Icons.close,
                                  size: 18,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ],
                        ),
                        // Start Button
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isNavigating
                                ? () => _stopNavigation()
                                : _startNavigation,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isNavigating
                                  ? Colors.red
                                  : const Color(0xFF01c030),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 0,
                            ),
                            child: Text(
                              _isNavigating ? "Stop" : "Start",
                              style: GoogleFonts.urbanist(
                                fontSize: 15,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        // Current step - only when navigating and expanded
                        if (_isNavigating &&
                            _currentStep != null &&
                            _isRouteExpanded) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _currentStep!['instruction'] ?? '',
                              style: GoogleFonts.urbanist(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        // Toggle steps button
                        if (_isNavigating && _routeSteps.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _isRouteExpanded = !_isRouteExpanded;
                              });
                            },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isRouteExpanded
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 18,
                                  color: Colors.grey.shade600,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _isRouteExpanded ? "Hide" : "Show steps",
                                  style: GoogleFonts.urbanist(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

            /// ✅ My Location Button - Google Maps style
            Positioned(
              bottom: _destinationLat != null ? 140 : 20,
              right: 16,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      spreadRadius: 0,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _moveToUser,
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      width: 56,
                      height: 56,
                      padding: const EdgeInsets.all(16),
                      child: const Icon(
                        Icons.my_location,
                        color: Color(0xFF01c030),
                        size: 24,
                      ),
                    ),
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
