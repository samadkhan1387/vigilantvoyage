# Vigilant Voyage - Drivers App

A comprehensive Flutter application designed for drivers with advanced safety features including drowsiness detection, distraction monitoring, seatbelt detection, and real-time location tracking.

## 📱 About

Vigilant Voyage is a driver safety application that leverages AI and machine learning to monitor driver behavior and ensure road safety. The app provides real-time alerts for drowsiness, distractions, and other safety concerns.

## ✨ Features

- **Driver Safety Monitoring**
  - Drowsiness detection using ML Kit
  - Distraction detection
  - Seatbelt detection
  - Real-time alerts and warnings

- **Location Services**
  - Real-time GPS tracking
  - Google Maps integration
  - Route planning and navigation
  - Location-based services

- **User Interface**
  - Modern and intuitive design
  - Weather information
  - Profile management
  - Gallery features
  - Social media integration

- **Additional Features**
  - Camera integration
  - Image processing
  - Audio alerts and notifications
  - Text-to-speech functionality
  - Video playback support

## 🖼️ Screenshots

### App Screenshots

<div align="center">

| | | | | |
|:-------------------------:|:-------------------------:|:-------------------------:|:-------------------------:|:-------------------------:|
|<img src="Screenshots/1.png" width="150"> | <img src="Screenshots/2.png" width="150"> | <img src="Screenshots/3.png" width="150"> | <img src="Screenshots/4.png" width="150"> | <img src="Screenshots/5.png" width="150"> |
| Screenshot 1 | Screenshot 2 | Screenshot 3 | Screenshot 4 | Screenshot 5 |
|<img src="Screenshots/6.png" width="150"> | <img src="Screenshots/7.png" width="150"> | <img src="Screenshots/8.png" width="150"> | <img src="Screenshots/9.png" width="150"> | <img src="Screenshots/10.png" width="150"> |
| Screenshot 6 | Screenshot 7 | Screenshot 8 | Screenshot 9 | Screenshot 10 |
|<img src="Screenshots/11.png" width="150"> | <img src="Screenshots/12.png" width="150"> | <img src="Screenshots/13.png" width="150"> | <img src="Screenshots/14.png" width="150"> | <img src="Screenshots/15.png" width="150"> |
| Screenshot 11 | Screenshot 12 | Screenshot 13 | Screenshot 14 | Screenshot 15 |
|<img src="Screenshots/16.png" width="150"> | <img src="Screenshots/17.png" width="150"> | <img src="Screenshots/18.png" width="150"> | <img src="Screenshots/19.png" width="150"> | <img src="Screenshots/20.png" width="150"> |
| Screenshot 16 | Screenshot 17 | Screenshot 18 | Screenshot 19 | Screenshot 20 |
|<img src="Screenshots/21.png" width="150"> | <img src="Screenshots/22.png" width="150"> | <img src="Screenshots/23.png" width="150"> | <img src="Screenshots/24.png" width="150"> | <img src="Screenshots/25.png" width="150"> |
| Screenshot 21 | Screenshot 22 | Screenshot 23 | Screenshot 24 | Screenshot 25 |

</div>

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (3.4.4 or higher)
- Dart SDK
- Android Studio / Xcode (for mobile development)
- Google Maps API key (for location features)
- Google ML Kit setup (for AI features)

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd vigilantvoyage
```

2. Install dependencies:
```bash
flutter pub get
```

3. Configure API keys:
   - Add your Google Maps API key to the configuration
   - Set up Google ML Kit as per the `GOOGLE_ML_KIT_SETUP.md` guide

4. Run the app:
```bash
flutter run
```

## 📦 Dependencies

### Core Dependencies
- `flutter` - Flutter SDK
- `google_fonts` - Custom fonts
- `provider` - State management
- `shared_preferences` - Local storage

### Location & Maps
- `geolocator` - GPS location services
- `geocoding` - Address geocoding
- `google_maps_flutter` - Google Maps integration
- `flutter_polyline_points` - Route planning
- `google_places_flutter` - Places API

### AI & ML
- `google_mlkit_face_detection` - Face detection
- `google_mlkit_image_labeling` - Image labeling
- `google_mlkit_commons` - ML Kit utilities

### Media
- `camera` - Camera access
- `image_picker` - Image selection
- `image` - Image processing
- `video_player` - Video playback
- `audioplayers` - Audio playback
- `flutter_tts` - Text-to-speech

### UI Components
- `flutter_svg` - SVG support
- `flutter_advanced_drawer` - Advanced drawer
- `material_floating_search_bar_2` - Search bar
- `shimmer` - Loading animations
- `simple_animations` - Animation utilities

### Utilities
- `http` - HTTP requests
- `url_launcher` - URL launching
- `webview_flutter` - WebView support
- `intl` - Internationalization
- `uuid` - UUID generation

## 📚 Documentation

- [Google ML Kit Setup Guide](GOOGLE_ML_KIT_SETUP.md)
- [Pro Detection Features](PRO_DETECTION_FEATURES.md)

## 🛠️ Development

This project uses:
- Flutter 3.4.4+
- Dart SDK
- Material Design
- Provider for state management

## 📄 License

This project is private and not published.

## 👥 Contributing

This is a private project. For contributions, please contact the project maintainers.

---

**Version:** 1.0.0+1

For more information about Flutter development, visit:
- [Flutter Documentation](https://docs.flutter.dev/)
- [Flutter Cookbook](https://docs.flutter.dev/cookbook)
- [Flutter Samples](https://docs.flutter.dev/samples)
