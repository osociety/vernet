import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/repository/camera_detection_dismissal_repository.dart';

DeviceData _device({String ip = '192.168.1.50', String? mac}) {
  return DeviceData(
    id: 1,
    scanId: 1,
    internetAddress: ip,
    currentDeviceIp: '192.168.1.10',
    gatewayIp: '192.168.1.1',
    macAddress: mac,
  );
}

void main() {
  group('CameraDetectionDismissalRepository', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('starts with nothing dismissed', () async {
      expect(await CameraDetectionDismissalRepository().load(), isEmpty);
    });

    test('remembers both the MAC and the address of a dismissal', () async {
      final repository = CameraDetectionDismissalRepository();
      final device = _device(mac: '44:19:B6:01:02:03');

      await repository.dismiss(device);

      final dismissed = await repository.load();
      expect(dismissed, contains('mac:44:19:b6:01:02:03'));
      expect(dismissed, contains('ip:192.168.1.50'));
      expect(
        CameraDetectionDismissalRepository.isDismissed(device, dismissed),
        isTrue,
      );
    });

    test('a dismissal survives a DHCP change through the MAC', () async {
      final repository = CameraDetectionDismissalRepository();
      await repository.dismiss(_device(mac: '44:19:B6:01:02:03'));

      final moved = _device(ip: '192.168.1.99', mac: '44:19:B6:01:02:03');
      expect(
        CameraDetectionDismissalRepository.isDismissed(
          moved,
          await repository.load(),
        ),
        isTrue,
      );
    });

    test('restore removes the mark and clears the stored key', () async {
      final repository = CameraDetectionDismissalRepository();
      final device = _device(mac: '44:19:B6:01:02:03');

      await repository.dismiss(device);
      await repository.restore(device);

      expect(await repository.load(), isEmpty);
      expect(
        (await SharedPreferences.getInstance())
            .getString('cameraDetection.dismissed'),
        isNull,
      );
    });

    test('unreadable storage reads as no dismissals', () async {
      SharedPreferences.setMockInitialValues({
        'cameraDetection.dismissed': 'not json',
      });

      expect(await CameraDetectionDismissalRepository().load(), isEmpty);
    });
  });
}
