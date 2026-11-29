import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/models/camera_detection.dart';
import 'package:vernet/services/network_analysis/port_risk_analyzer.dart';
import 'package:vernet/utils/device_util.dart';

/// A manufacturer whose devices commonly include IP cameras.
///
/// The match is deliberately brand-level: several of these vendors ship
/// routers, hubs or doorbells on the same prefixes, so a match is evidence
/// rather than proof and the results always read as suspected cameras.
class CameraVendorSignature {
  const CameraVendorSignature(
    this.name, {
    this.ouiPrefixes = const [],
    this.nameKeywords = const [],
  });

  static const int _ouiLength = 6;

  /// Label shown to the user.
  final String name;

  /// First three octets, lowercase hex without separators.
  final List<String> ouiPrefixes;

  /// Lowercase fragments matched against a resolved vendor name.
  final List<String> nameKeywords;

  bool matchesVendor(String vendorName) =>
      nameKeywords.any(vendorName.toLowerCase().contains);

  bool matchesOui(String? oui) =>
      oui != null &&
      oui.length >= _ouiLength &&
      ouiPrefixes.contains(oui.substring(0, _ouiLength));
}

/// Scores discovered devices against camera-specific heuristics.
///
/// Everything here is pure and offline: the host scan already stored the MAC,
/// vendor, names and open ports, and no request leaves the device to decide
/// whether something is a camera.
class CameraDetector {
  const CameraDetector._();

  /// Prefixes are the first three octets of the MAC, lowercase hex.
  ///
  /// A missing camera is cheaper than a noisy false positive, so only prefixes
  /// tied to a manufacturer's camera lines are listed, and every match still
  /// runs through [CameraConfidence] instead of being reported as certain.
  static const List<CameraVendorSignature> cameraVendors = [
    CameraVendorSignature(
      'Hikvision',
      ouiPrefixes: [
        '4419b6',
        'c056e3',
        'bcad28',
        '2857be',
        '4cbd8f',
      ],
      nameKeywords: ['hikvision'],
    ),
    CameraVendorSignature(
      'Dahua',
      ouiPrefixes: [
        '3cef8c',
        '4c11bf',
        '9002a9',
        'e0508b',
      ],
      nameKeywords: ['dahua'],
    ),
    CameraVendorSignature(
      'Axis',
      ouiPrefixes: [
        '00408c',
        'accc8e',
      ],
      nameKeywords: ['axis communications', 'axis camera'],
    ),
    CameraVendorSignature(
      'Amcrest',
      nameKeywords: ['amcrest'],
    ),
    CameraVendorSignature(
      'Arlo',
      ouiPrefixes: [
        '9c3dcf',
        'a41162',
        'b07fb9',
      ],
      nameKeywords: ['arlo'],
    ),
    CameraVendorSignature(
      'Nest',
      ouiPrefixes: [
        '18b430',
        '641666',
      ],
      nameKeywords: ['nest labs', 'nest cam'],
    ),
    CameraVendorSignature(
      'Wyze',
      ouiPrefixes: ['2caa8e'],
      nameKeywords: ['wyze'],
    ),
    CameraVendorSignature(
      'Ring',
      ouiPrefixes: [
        '0c47c9',
        '343ea4',
        '54e019',
        '74c246',
        '888ef0',
        'ac63be',
      ],
      nameKeywords: ['ring llc'],
    ),
    CameraVendorSignature(
      'Reolink',
      ouiPrefixes: ['ec71db'],
      nameKeywords: ['reolink'],
    ),
    CameraVendorSignature(
      'Ezviz',
      nameKeywords: ['ezviz'],
    ),
    CameraVendorSignature(
      'Uniview',
      nameKeywords: ['uniview'],
    ),
    CameraVendorSignature(
      'Vivotek',
      ouiPrefixes: ['0002d1'],
      nameKeywords: ['vivotek'],
    ),
    CameraVendorSignature(
      'Hanwha',
      ouiPrefixes: ['000918'],
      nameKeywords: ['hanwha', 'samsung techwin'],
    ),
    CameraVendorSignature(
      'Bosch',
      ouiPrefixes: ['00075f'],
      nameKeywords: ['bosch security'],
    ),
    CameraVendorSignature(
      'Pelco',
      ouiPrefixes: ['00047d'],
      nameKeywords: ['pelco'],
    ),
    CameraVendorSignature(
      'Foscam',
      ouiPrefixes: ['00626e'],
      nameKeywords: ['foscam'],
    ),
    CameraVendorSignature(
      'Lorex',
      nameKeywords: ['lorex'],
    ),
    CameraVendorSignature(
      'Swann',
      nameKeywords: ['swann'],
    ),
    CameraVendorSignature(
      'Annke',
      nameKeywords: ['annke'],
    ),
    CameraVendorSignature(
      'Tapo',
      nameKeywords: ['tapo'],
    ),
    CameraVendorSignature(
      'Imou',
      nameKeywords: ['imou'],
    ),
    CameraVendorSignature(
      'Tiandy',
      nameKeywords: ['tiandy'],
    ),
    CameraVendorSignature(
      'Xiongmai',
      nameKeywords: ['xiongmai', 'xmeye'],
    ),
    CameraVendorSignature(
      'Eufy',
      nameKeywords: ['eufy'],
    ),
  ];

  /// Ports that carry a video stream from a camera or recorder.
  static const Set<int> rtspPorts = {554, 8554, 10554};

  /// Ports used by camera and recorder firmware outside the RTSP stream.
  ///
  /// 8000 is the Hikvision/Reolink service port and is the most common way a
  /// camera answers when RTSP is closed; 1935 is RTMP push on streaming
  /// cameras.
  static const Set<int> cameraServicePorts = {1935, 8000, 37777, 34567, 8899};

  /// Web ports a camera exposes for its own configuration page.
  ///
  /// 5000/5001 and 8081 are common on camera firmware and NAS-backed
  /// recorders.
  static const Set<int> webPorts = {
    80,
    443,
    5000,
    5001,
    8080,
    8081,
    8443,
  };

  /// Every port the host scan has to probe for [detect] to see a camera.
  ///
  /// The scan's own list is generic, so a camera that only answers on RTSP or
  /// its firmware port used to look like a host with no services at all.
  static const List<int> probePorts = [
    80,
    443,
    554,
    1935,
    5000,
    5001,
    8000,
    8080,
    8081,
    8443,
    8554,
    8899,
    10554,
    34567,
    37777,
  ];

  /// Fragments that only appear in camera or recorder names.
  static const List<String> cameraNameKeywords = [
    'camera',
    'ipcam',
    'ipcamera',
    'ip-cam',
    'ip_cam',
    'netcam',
    'webcam',
    'mjpg',
    'hikvision',
    'dahua',
    'reolink',
    'ezviz',
    'imou',
    'amcrest',
    'foscam',
    'uniview',
    'vivotek',
    'hanwha',
    'lorex',
    'annke',
    'onvif',
    'rtsp',
    'tapo',
    'cctv',
    'surveillance',
    'netsurveillance',
    'doorbell',
    'doorcam',
    'ptz',
    // P2P modules and apps cheap cameras ship with.
    'v380',
    'yoosee',
    'tutk',
    'kalay',
  ];

  /// Short brand or device words, matched as whole tokens so that a hostname
  /// such as `carlos` does not read as an Arlo camera.
  static const Set<String> cameraNameTokens = {
    'cam',
    'ipc',
    'nvr',
    'dvr',
    'xvr',
    'arlo',
    'ring',
    'nest',
    // Chip and cloud modules cameras are frequently named after.
    'esp',
    'tuya',
  };

  static final RegExp _nameSeparators = RegExp('[^a-z0-9]+');
  static final RegExp _numberedCamera = RegExp(r'^cam\d+$');

  static const Map<CameraSignal, int> _weights = {
    CameraSignal.knownCameraVendor: 4,
    CameraSignal.rtspPort: 3,
    CameraSignal.cameraServicePort: 2,
    CameraSignal.cameraName: 2,
    CameraSignal.genericWebPort: 1,
  };

  /// Every device that shows at least one camera signal, strongest first.
  static List<CameraDetection> detect(Iterable<DeviceData> devices) {
    final detections = <CameraDetection>[];
    for (final device in devices) {
      final detection = detectDevice(device);
      if (detection != null) detections.add(detection);
    }
    detections.sort((left, right) {
      final byConfidence =
          left.confidence.index.compareTo(right.confidence.index);
      if (byConfidence != 0) return byConfidence;
      return DeviceUtil.compareIpAddresses(
        left.device.internetAddress,
        right.device.internetAddress,
      );
    });
    return detections;
  }

  /// The camera evidence for [device], or null when nothing matched.
  ///
  /// The device running the app and the gateway are skipped: neither is the
  /// camera hiding in a rental, and both always expose a web interface.
  static CameraDetection? detectDevice(DeviceData device) {
    if (DeviceUtil.isCurrentDevice(device)) return null;
    if (device.gatewayIp == device.internetAddress) return null;

    final ports = PortRiskAnalyzer.parsePorts(device.openPorts).toSet();
    final manufacturer = manufacturerOf(device);

    final signals = <CameraSignal>[
      if (manufacturer != null) CameraSignal.knownCameraVendor,
      if (ports.any(rtspPorts.contains)) CameraSignal.rtspPort,
      if (ports.any(cameraServicePorts.contains))
        CameraSignal.cameraServicePort,
      if (matchesCameraName(device)) CameraSignal.cameraName,
      if (looksLikeGenericWebDevice(device, ports)) CameraSignal.genericWebPort,
    ];
    if (signals.isEmpty) return null;

    final score = signals.fold<int>(
      0,
      (total, signal) => total + (_weights[signal] ?? 0),
    );
    return CameraDetection(
      device: device,
      confidence: _confidenceFor(score),
      signals: signals,
      manufacturer: manufacturer,
    );
  }

  /// The camera brand named by the device's vendor or OUI, or null.
  static String? manufacturerOf(DeviceData device) {
    final vendorName = (device.vendorName ?? '').trim();
    if (vendorName.isNotEmpty) {
      for (final vendor in cameraVendors) {
        if (vendor.matchesVendor(vendorName)) return vendor.name;
      }
    }

    final oui = ouiOf(device.macAddress);
    if (oui == null) return null;
    for (final vendor in cameraVendors) {
      if (vendor.matchesOui(oui)) return vendor.name;
    }
    return null;
  }

  /// First three octets of [mac] as lowercase hex, or null for a non-MAC.
  static String? ouiOf(String? mac) {
    final normalized = DeviceUtil.normalizedMacAddress(mac);
    if (normalized == null) return null;
    return normalized.replaceAll(':', '').substring(0, 6);
  }

  /// Whether the hostname or mDNS name looks like a camera.
  static bool matchesCameraName(DeviceData device) {
    for (final raw in [device.hostMake, device.mdnsDomainName]) {
      final name = (raw ?? '').toLowerCase();
      if (name.isEmpty) continue;
      if (cameraNameKeywords.any(name.contains)) return true;
      final tokens = name.split(_nameSeparators);
      if (tokens.any(cameraNameTokens.contains)) return true;
      if (tokens.any(_numberedCamera.hasMatch)) return true;
    }
    return false;
  }

  /// Device types the scan assigns when the ports prove nothing beyond a web
  /// interface. A camera with a placeholder hostname and one admin page is
  /// indistinguishable from a smart plug until it answers on another port, so
  /// it is reported as the weakest suspect rather than dropped.
  static const Set<String> _genericDeviceTypes = {
    'unknown device',
    'iot device',
    'web device',
  };

  /// A device that exposes only a web interface and was not typed as a known
  /// class: a possible camera with no stronger evidence, which is why it never
  /// scores above low confidence.
  static bool looksLikeGenericWebDevice(DeviceData device, Set<int> ports) {
    if (ports.isEmpty || !ports.every(webPorts.contains)) return false;
    final type = (device.deviceType ?? '').trim().toLowerCase();
    return type.isEmpty || _genericDeviceTypes.contains(type);
  }

  static CameraConfidence _confidenceFor(int score) {
    if (score >= 4) return CameraConfidence.high;
    if (score >= 2) return CameraConfidence.medium;
    return CameraConfidence.low;
  }
}
