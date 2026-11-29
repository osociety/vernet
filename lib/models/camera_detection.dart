import 'package:vernet/database/drift/drift_database.dart';

/// How strongly a discovered device looks like an IP camera.
enum CameraConfidence { high, medium, low }

/// The evidence behind a [CameraDetection].
enum CameraSignal {
  /// The MAC OUI or resolved vendor names a camera manufacturer.
  knownCameraVendor,

  /// An RTSP port (554, 8554, 10554) is open.
  rtspPort,

  /// A port tied to camera or recorder firmware (37777, 34567, 8899) is open.
  cameraServicePort,

  /// The hostname or mDNS instance name mentions a camera or a camera brand.
  cameraName,

  /// Only a web interface is exposed on a device typed as IoT.
  genericWebPort,
}

/// A suspected camera: the device, the reason it matched, and how sure the
/// local heuristics are.
class CameraDetection {
  const CameraDetection({
    required this.device,
    required this.confidence,
    required this.signals,
    this.manufacturer,
  });

  final DeviceData device;

  final CameraConfidence confidence;
  final List<CameraSignal> signals;

  /// Camera brand from the vendor name or OUI; null when nothing matched.
  final String? manufacturer;

  bool get isHighConfidence => confidence == CameraConfidence.high;
}
