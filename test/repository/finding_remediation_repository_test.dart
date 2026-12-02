import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vernet/models/network_finding.dart';
import 'package:vernet/repository/finding_remediation_repository.dart';

void main() {
  const telnet = NetworkFinding(
    code: NetworkFindingCode.telnet,
    severity: NetworkFindingSeverity.critical,
    port: 23,
    service: 'Telnet',
    title: 'Telnet is enabled',
    description: 'Plain text',
    deviceAddress: '192.168.0.50',
  );

  group('FindingRemediationRepository', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('starts with nothing marked', () async {
      expect(await FindingRemediationRepository().load(), isEmpty);
    });

    test('keeps a done mark and removes it again', () async {
      final repository = FindingRemediationRepository();
      final key = FindingRemediationRepository.keyFor(telnet);
      final at = DateTime(2026, 11, 29, 10);

      await repository.markDone(key, at: at);
      expect(await repository.load(), {key: at});

      await repository.markOpen(key);
      expect(await repository.load(), isEmpty);
      expect(
        (await SharedPreferences.getInstance()).getString(
          'findingRemediation.done',
        ),
        isNull,
      );
    });

    test('keys a mark by address, finding code and port', () {
      expect(
        FindingRemediationRepository.keyFor(telnet),
        '192.168.0.50|telnet|23',
      );
      expect(
        FindingRemediationRepository.keyFor(
          const NetworkFinding(
            code: NetworkFindingCode.telnet,
            severity: NetworkFindingSeverity.critical,
            port: 23,
            service: 'Telnet',
            title: 'Telnet is enabled',
            description: 'Plain text',
          ),
        ),
        '|telnet|23',
      );
    });

    test('a mark made before the scan that saw the issue is stale', () {
      final scanStart = DateTime(2026, 11, 29, 10);

      expect(
        FindingRemediationRepository.isDone(
          scanStart.subtract(const Duration(minutes: 1)),
          scanStart,
        ),
        isFalse,
      );
      expect(
        FindingRemediationRepository.isDone(
          scanStart.add(const Duration(minutes: 1)),
          scanStart,
        ),
        isTrue,
      );
      expect(FindingRemediationRepository.isDone(null, scanStart), isFalse);
      expect(
        FindingRemediationRepository.isDone(scanStart, null),
        isTrue,
      );
    });

    test('ignores a stored payload it cannot read', () async {
      SharedPreferences.setMockInitialValues({
        'findingRemediation.done': 'not json',
      });

      expect(await FindingRemediationRepository().load(), isEmpty);
    });
  });
}
