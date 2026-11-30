import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vernet/utils/localization.dart';

import '../helpers/test_helpers.dart';

void main() {
  testWidgets('a non-English locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('de'),
        child: Builder(
          builder: (context) => Text(context.l10n.scanHistoryEmptyPlaceholder),
        ),
      ),
    );

    expect(
      find.text(
        'Noch keine früheren Scans.\n'
        'Führe einen Scan aus, um seinen Bericht hier zu sehen.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a Hindi locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('hi'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('डिवाइस खोजें'), findsOneWidget);
  });

  testWidgets('a Spanish locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('es'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Buscar dispositivos'), findsOneWidget);
  });

  testWidgets('a Portuguese locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('pt'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Buscar dispositivos'), findsOneWidget);
  });

  testWidgets('a French locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('fr'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Trouver des appareils'), findsOneWidget);
  });

  testWidgets('an Indonesian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('id'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Temukan perangkat'), findsOneWidget);
  });

  testWidgets('a Russian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ru'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Найти устройства'), findsOneWidget);
  });

  testWidgets('a Chinese locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('zh'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('查找设备'), findsOneWidget);
  });

  testWidgets('a Japanese locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ja'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('デバイスを探す'), findsOneWidget);
  });

  testWidgets('an Arabic locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ar'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('ابحث عن الأجهزة'), findsOneWidget);
  });

  testWidgets('an Urdu locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ur'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('ڈیوائسز تلاش کریں'), findsOneWidget);
  });

  testWidgets('a Bengali locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('bn'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('ডিভাইস খুঁজুন'), findsOneWidget);
  });

  testWidgets('a Marathi locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('mr'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('डिव्हाइस शोधा'), findsOneWidget);
  });

  testWidgets('an Arabic locale lays the tree out right to left',
      (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ar'),
        child: Builder(
          builder: (context) => Text(
            'RTL',
            textDirection: Directionality.of(context),
          ),
        ),
      ),
    );

    final directionality = tester.widget<Directionality>(
      find.byType(Directionality).first,
    );
    expect(directionality.textDirection, TextDirection.rtl);
  });

  testWidgets('English is what a device with no override renders',
      (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        child:
            Builder(builder: (context) => Text(context.l10n.hostScanPageTitle)),
      ),
    );

    expect(find.text('Find devices'), findsOneWidget);
  });
}
