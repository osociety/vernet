import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/database/drift/drift_database.dart';
import 'package:vernet/utils/device_util.dart';

/// Remembers the devices the user marked as not a camera.
///
/// Both the MAC key and the address key are stored for a dismissal, because a
/// later scan on a platform that cannot read ARP falls back to the address and
/// must still find the mark.
class CameraDetectionDismissalRepository {
  static const _dismissedKey = 'cameraDetection.dismissed';

  Future<Set<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_dismissedKey);
    if (encoded == null) return {};
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is! List) return {};
      return {
        for (final value in decoded)
          if (value is String) value,
      };
    } on Object {
      return {};
    }
  }

  Future<Set<String>> dismiss(DeviceData device) async {
    final dismissed = await load();
    dismissed.addAll(DeviceUtil.deviceKeys(device));
    await _save(dismissed);
    return dismissed;
  }

  Future<Set<String>> restore(DeviceData device) async {
    final dismissed = await load();
    dismissed.removeAll(DeviceUtil.deviceKeys(device));
    await _save(dismissed);
    return dismissed;
  }

  static bool isDismissed(DeviceData device, Set<String> dismissed) =>
      DeviceUtil.deviceKeys(device).any(dismissed.contains);

  Future<void> _save(Set<String> dismissed) async {
    final prefs = await SharedPreferences.getInstance();
    if (dismissed.isEmpty) {
      await prefs.remove(_dismissedKey);
      return;
    }
    await prefs.setString(
      _dismissedKey,
      jsonEncode(dismissed.toList()..sort()),
    );
  }
}
