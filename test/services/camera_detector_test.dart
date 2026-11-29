import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/models/camera_detection.dart';
import 'package:vernet/services/network_analysis/camera_detector.dart';

DeviceData _device({
  int id = 1,
  String ip = '192.168.1.50',
  String? mac,
  String? vendor,
  String? host,
  String? mdns,
  String? type,
  String? ports,
  String currentIp = '192.168.1.10',
  String gateway = '192.168.1.1',
}) {
  return DeviceData(
    id: id,
    scanId: 1,
    internetAddress: ip,
    currentDeviceIp: currentIp,
    gatewayIp: gateway,
    macAddress: mac,
    vendorName: vendor,
    hostMake: host,
    mdnsDomainName: mdns,
    deviceType: type,
    openPorts: ports,
  );
}

void main() {
  group('CameraDetector', () {
    test('a camera vendor with an open RTSP port is high confidence', () {
      final detection = CameraDetector.detectDevice(
        _device(
          vendor: 'Hangzhou Hikvision Digital Technology Co.,Ltd.',
          ports: '554,80',
        ),
      );

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.high);
      expect(detection.manufacturer, 'Hikvision');
      expect(
        detection.signals,
        containsAll([CameraSignal.knownCameraVendor, CameraSignal.rtspPort]),
      );
    });

    test('a camera OUI alone names the manufacturer', () {
      final detection = CameraDetector.detectDevice(
        _device(mac: '44-19-B6-11-22-33'),
      );

      expect(detection, isNotNull);
      expect(detection!.manufacturer, 'Hikvision');
      expect(detection.signals, [CameraSignal.knownCameraVendor]);
      expect(detection.isHighConfidence, isTrue);
    });

    test('an open RTSP port alone is medium confidence', () {
      final detection = CameraDetector.detectDevice(_device(ports: '8554'));

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.medium);
      expect(detection.signals, [CameraSignal.rtspPort]);
    });

    test('a camera-like name is medium confidence', () {
      final detection = CameraDetector.detectDevice(
        _device(host: 'Front Camera', type: 'Unknown Device'),
      );

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.medium);
      expect(detection.signals, [CameraSignal.cameraName]);
    });

    test('short brand words only match as whole tokens', () {
      expect(
        CameraDetector.detectDevice(_device(host: 'cam1', type: 'Unknown')),
        isNotNull,
      );
      expect(
          CameraDetector.detectDevice(_device(host: 'carlos-laptop')), isNull);
      expect(
        CameraDetector.detectDevice(_device(host: 'nvr-01')),
        isNotNull,
      );
    });

    test('a web-only IoT device is low confidence, never more', () {
      final detection = CameraDetector.detectDevice(
        _device(ports: '80', type: 'IoT Device'),
      );

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.low);
      expect(detection.signals, [CameraSignal.genericWebPort]);
    });

    test('a web-only device with no known type is low confidence', () {
      final detection = CameraDetector.detectDevice(
        _device(ports: '80,443', type: 'Web Device'),
      );

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.low);
      expect(detection.signals, [CameraSignal.genericWebPort]);
    });

    test('an untitled web-only device is low confidence', () {
      final detection = CameraDetector.detectDevice(_device(ports: '8080'));

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.low);
    });

    test('a known device class is not reported on a web port alone', () {
      for (final type in ['Printer', 'NAS', 'Router', 'Server']) {
        expect(
          CameraDetector.detectDevice(_device(ports: '80', type: type)),
          isNull,
          reason: '$type must not read as a camera',
        );
      }
    });

    test('a camera service port is medium confidence', () {
      final detection = CameraDetector.detectDevice(
        _device(ports: '8000', type: 'Unknown Device'),
      );

      expect(detection, isNotNull);
      expect(detection!.confidence, CameraConfidence.medium);
      expect(detection.signals, [CameraSignal.cameraServicePort]);
    });

    test('the scan probes every port detection scores', () {
      expect(
        CameraDetector.probePorts,
        containsAll(CameraDetector.rtspPorts),
      );
      expect(
        CameraDetector.probePorts,
        containsAll(CameraDetector.cameraServicePorts),
      );
      expect(CameraDetector.probePorts, containsAll(CameraDetector.webPorts));
    });

    test('short camera words match as whole tokens', () {
      expect(
        CameraDetector.detectDevice(_device(host: 'ipc-01', type: 'Unknown')),
        isNotNull,
      );
      expect(
        CameraDetector.detectDevice(_device(host: 'xvr-2')),
        isNotNull,
      );
      expect(
        CameraDetector.detectDevice(_device(host: 'front-doorbell')),
        isNotNull,
      );
    });

    test('cheap-camera names and stream ports are recognised', () {
      for (final host in ['ESP_AB12CD', 'Tuya-Gateway-01', 'v380-2f']) {
        expect(
          CameraDetector.detectDevice(_device(host: host)),
          isNotNull,
          reason: '$host should read as a camera',
        );
      }

      final rtmp = CameraDetector.detectDevice(_device(ports: '1935'));
      expect(rtmp, isNotNull);
      expect(rtmp!.confidence, CameraConfidence.medium);
      expect(rtmp.signals, [CameraSignal.cameraServicePort]);

      final webOnly = CameraDetector.detectDevice(_device(ports: '8081'));
      expect(webOnly, isNotNull);
      expect(webOnly!.confidence, CameraConfidence.low);
      expect(webOnly.signals, [CameraSignal.genericWebPort]);
    });

    test('this device and the gateway are skipped', () {
      expect(
        CameraDetector.detectDevice(
          _device(ip: '192.168.1.10', ports: '554,80'),
        ),
        isNull,
      );
      expect(
        CameraDetector.detectDevice(
          _device(ip: '192.168.1.1', ports: '554'),
        ),
        isNull,
      );
    });

    test('results are ordered by confidence, then by address', () {
      final devices = [
        _device(ports: '80', type: 'IoT Device'),
        _device(id: 2, ip: '192.168.1.11', host: 'Hall camera'),
        _device(id: 3, ip: '192.168.1.9', host: 'Porch camera'),
        _device(id: 4, ip: '192.168.1.30', vendor: 'Reolink', ports: '554'),
        _device(id: 5, ip: '192.168.1.60', type: 'Printer', ports: '631'),
      ];

      final detections = CameraDetector.detect(devices);

      expect(
        detections.map((detection) => detection.device.id),
        [4, 3, 2, 1],
      );
    });
  });

  group('CameraVendorSignature', () {
    test('ignores a value shorter than a MAC prefix', () {
      const vendor = CameraVendorSignature(
        'Hikvision',
        ouiPrefixes: ['4419b6'],
      );

      expect(vendor.matchesOui(null), isFalse);
      expect(vendor.matchesOui('44'), isFalse);
      expect(vendor.matchesOui('4419b6aa'), isTrue);
      expect(vendor.matchesOui('000000bb'), isFalse);
    });

    test('matches a resolved vendor name case-insensitively', () {
      const vendor = CameraVendorSignature(
        'Nest',
        nameKeywords: ['nest labs'],
      );

      expect(vendor.matchesVendor('Google Nest Labs'), isTrue);
      expect(vendor.matchesVendor('Nestle'), isFalse);
    });
  });

  test('ouiOf normalizes the MAC separators', () {
    expect(CameraDetector.ouiOf('AC-CC-8E-01-02-03'), 'accc8e');
    expect(CameraDetector.ouiOf('not a mac'), isNull);
    expect(CameraDetector.ouiOf(null), isNull);
  });
}
