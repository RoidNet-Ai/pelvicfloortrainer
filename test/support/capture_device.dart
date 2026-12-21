// Geometry for the store capture sets. The default is the phone set the App
// Store and Play listings use. Run with --dart-define=CAPTURE_DEVICE=ipad to
// shoot the iPad set instead: same screens, iPad canvas, its own raw folder.
import 'dart:ui';

const String captureDevice =
    String.fromEnvironment('CAPTURE_DEVICE', defaultValue: 'iphone');

bool get capturingIpad => captureDevice == 'ipad';

/// Physical pixels of the canvas the app is laid out on.
Size get capturePhysicalSize =>
    capturingIpad ? const Size(2048, 2732) : const Size(1080, 2290);

/// Pixels per logical pixel. The PNG comes out at [capturePhysicalSize] (or the
/// capture's own height, when a long screen is shot taller).
double get capturePixelRatio => capturingIpad ? 2.0 : 3.0;

String captureRawPath(String locale, String name) => capturingIpad
    ? 'fastlane/screenshots/$locale/ipad13-raw/$name.png'
    : 'fastlane/screenshots/$locale/raw/$name.png';
