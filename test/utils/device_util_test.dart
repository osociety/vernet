import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/utils/device_util.dart';

import '../helpers/test_helpers.dart';

DeviceData _device({
  String internetAddress = '192.168.0.2',
  String currentIp = '192.168.0.10',
  String gatewayIp = '192.168.0.1',
  String? mdnsDomainName,
  String hostMake = 'Some Device',
  String? deviceType,
}) {
  return DeviceData(
    id: 1,
    internetAddress: internetAddress,
    macAddress: '00:11:22:33:44:55',
    hostMake: hostMake,
    gatewayIp: gatewayIp,
    currentDeviceIp: currentIp,
    scanId: 1,
    mdnsDomainName: mdnsDomainName,
    deviceType: deviceType,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceUtil.getDeviceMake', () {
    test('returns actual hostMake for current device (UI adds chip separately)',
        () {
      final device = _device(
        internetAddress: '192.168.0.10',
      );

      expect(DeviceUtil.getDeviceMake(device), 'Some Device');
      expect(DeviceUtil.isCurrentDevice(device), true);
    });

    test(
        'returns "Router/Gateway" when gateway IP matches and device is not a DHCP/DNS service',
        () {
      final device = _device(
        internetAddress: '192.168.0.1',
      );

      expect(DeviceUtil.getDeviceMake(device), 'Router/Gateway');
    });

    test('does not label DHCP server as router when it matches the gateway IP',
        () {
      final device = _device(
        internetAddress: '192.168.0.1',
        hostMake: 'isc-dhcp-server',
      );

      expect(DeviceUtil.getDeviceMake(device), 'isc-dhcp-server');
    });

    test('does not label DNS service as router when it matches the gateway IP',
        () {
      final device = _device(
        internetAddress: '192.168.0.1',
        hostMake: 'dnsmasq',
      );

      expect(DeviceUtil.getDeviceMake(device), 'dnsmasq');
    });

    test('returns mDNS domain name when present', () {
      final device = _device(
        mdnsDomainName: 'test.local',
      );

      expect(DeviceUtil.getDeviceMake(device), 'test.local');
    });

    test('falls back to hostMake', () {
      final device = _device(
        hostMake: 'My Host',
      );

      expect(DeviceUtil.getDeviceMake(device), 'My Host');
    });

    test('shows the inferred type when the network reported no name', () {
      final camera = _device(
        hostMake: 'Generic Device',
        deviceType: 'Camera',
      );

      expect(DeviceUtil.getDeviceMake(camera), 'Camera');
      expect(
        DeviceUtil.makeLabel(l10nDe(), DeviceUtil.getDeviceMake(camera)),
        l10nDe().deviceTypeCamera,
      );
    });

    test('shows the type even without a placeholder name', () {
      final camera = _device(hostMake: '', deviceType: 'Camera');

      expect(DeviceUtil.getDeviceMake(camera), 'Camera');
    });

    test('keeps the placeholder when the type adds nothing', () {
      expect(
        DeviceUtil.getDeviceMake(
          _device(hostMake: 'Generic Device', deviceType: 'Unknown Device'),
        ),
        'Generic Device',
      );
      expect(
        DeviceUtil.getDeviceMake(_device(hostMake: 'Generic Device')),
        'Generic Device',
      );
    });
  });

  group('DeviceUtil.getIconData', () {
    test('returns desktop icon for current device on desktop platforms', () {
      final device = _device(
        internetAddress: '192.168.0.10',
      );

      // On CI / dev machine this will typically be true.
      if (Platform.isLinux || Platform.isMacOS || Platform.isWindows) {
        expect(DeviceUtil.getIconData(device), Icons.computer);
      }
    });

    test('returns router icon when internetAddress equals gatewayIp', () {
      final device = _device(
        internetAddress: '192.168.0.1',
      );

      expect(DeviceUtil.getIconData(device), Icons.router);
    });

    test('returns generic devices icon otherwise', () {
      final device = _device();

      expect(DeviceUtil.getIconData(device), Icons.devices);
    });
  });

  // The stored vocabulary stays English so the icon lookup and old scan rows
  // keep matching; only what the screen shows is translated.
  group('DeviceUtil.typeLabel', () {
    test('translates the device types the app invents', () {
      expect(DeviceUtil.typeLabel(l10nDe(), 'Printer'),
          l10nDe().deviceTypePrinter);
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Printer'),
        isNot(l10nEn().deviceTypePrinter),
      );
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Windows PC'),
        l10nDe().deviceTypeWindowsPc,
      );
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Linux/Unix Device'),
        l10nDe().deviceTypeLinuxUnixDevice,
      );
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Camera'),
        l10nDe().deviceTypeCamera,
      );
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Camera'),
        isNot(l10nEn().deviceTypeCamera),
      );
    });

    test('maps both spellings of the unknown-device token', () {
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Unknown Device'),
        l10nDe().deviceTypeUnknownDevice,
      );
      expect(
        DeviceUtil.typeLabel(l10nDe(), 'Unknown device'),
        l10nDe().unknownDevice,
      );
    });

    test('passes a name the network reported straight through', () {
      expect(
          DeviceUtil.typeLabel(l10nDe(), 'Kitchen Speaker'), 'Kitchen Speaker');
      expect(DeviceUtil.typeLabel(l10nEn(), 'NAS'), 'NAS');
    });
  });

  group('DeviceUtil.makeLabel', () {
    test('routes the invented make through the bundle', () {
      expect(
        DeviceUtil.makeLabel(l10nDe(), 'Router/Gateway'),
        l10nDe().deviceMakeRouterGateway,
      );
      expect(
          DeviceUtil.makeLabel(l10nDe(), 'Server'), l10nDe().deviceTypeServer);
    });

    test('keeps a missing make missing', () {
      expect(DeviceUtil.makeLabel(l10nDe(), null), isNull);
    });
  });
}
