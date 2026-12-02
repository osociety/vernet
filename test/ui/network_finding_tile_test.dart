import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/models/network_finding.dart';
import 'package:vernet/ui/network_finding_tile.dart';

import '../helpers/test_helpers.dart';

void main() {
  const finding = NetworkFinding(
    code: NetworkFindingCode.telnet,
    severity: NetworkFindingSeverity.critical,
    port: 23,
    service: 'Telnet',
    title: 'Telnet is enabled',
    description: 'Telnet sends everything in plain text.',
    remediation: ['1. Disable Telnet.', '2. Use SSH instead.'],
  );

  Widget wrap(Widget child) => wrapWithDarkThemeProvider(
        child: wrapWithLocalizations(child: Scaffold(body: child)),
      );

  testWidgets('keeps the row compact until it is tapped', (tester) async {
    await tester.pumpWidget(wrap(const NetworkFindingTile(finding: finding)));

    expect(find.text('Telnet is enabled'), findsOneWidget);
    expect(find.text('Telnet sends everything in plain text.'), findsOneWidget);
    expect(find.text('Critical'), findsOneWidget);
    expect(find.text('How to fix'), findsNothing);

    await tester.tap(find.text('Telnet is enabled'));
    await tester.pumpAndSettle();

    expect(find.text('How to fix'), findsOneWidget);
    expect(find.text('1. Disable Telnet.'), findsOneWidget);
    expect(find.text('2. Use SSH instead.'), findsOneWidget);
  });

  testWidgets('reports a done toggle and the router shortcut', (tester) async {
    bool? doneValue;
    await tester.pumpWidget(
      wrap(
        NetworkFindingTile(
          finding: finding,
          gatewayIp: '192.168.0.1',
          onDoneChanged: (done) => doneValue = done,
        ),
      ),
    );

    await tester.tap(find.text('Telnet is enabled'));
    await tester.pumpAndSettle();

    expect(find.text('Open router admin'), findsOneWidget);
    await tester.tap(find.text('Mark as done'));
    expect(doneValue, isTrue);
  });

  testWidgets('renders the done state and reopens it', (tester) async {
    bool? doneValue;
    await tester.pumpWidget(
      wrap(
        NetworkFindingTile(
          finding: finding,
          done: true,
          onDoneChanged: (done) => doneValue = done,
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(find.text('Telnet is enabled'));
    await tester.pumpAndSettle();

    expect(find.text('Mark as not done'), findsOneWidget);
    await tester.tap(find.text('Mark as not done'));
    expect(doneValue, isFalse);
  });

  testWidgets('hides the toggle when no repository is available',
      (tester) async {
    await tester.pumpWidget(wrap(const NetworkFindingTile(finding: finding)));

    await tester.tap(find.text('Telnet is enabled'));
    await tester.pumpAndSettle();

    expect(find.text('How to fix'), findsOneWidget);
    expect(find.text('Mark as done'), findsNothing);
    expect(find.text('Open router admin'), findsNothing);
  });
}
