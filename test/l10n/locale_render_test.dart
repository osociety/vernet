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

  testWidgets('an Italian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('it'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Trova dispositivi'), findsOneWidget);
  });

  testWidgets('a Dutch locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('nl'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Apparaten zoeken'), findsOneWidget);
  });

  testWidgets('a Polish locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('pl'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Znajdź urządzenia'), findsOneWidget);
  });

  testWidgets('a Turkish locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('tr'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Cihazları bul'), findsOneWidget);
  });

  testWidgets('a Vietnamese locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('vi'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Tìm thiết bị'), findsOneWidget);
  });

  testWidgets('a Korean locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ko'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('기기 찾기'), findsOneWidget);
  });

  testWidgets('a Thai locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('th'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('ค้นหาอุปกรณ์'), findsOneWidget);
  });

  testWidgets('a Ukrainian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('uk'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Знайти пристрої'), findsOneWidget);
  });

  testWidgets('a Czech locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('cs'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Najít zařízení'), findsOneWidget);
  });

  testWidgets('a Danish locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('da'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Find enheder'), findsOneWidget);
  });

  testWidgets('a Finnish locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('fi'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Etsi laitteita'), findsOneWidget);
  });

  testWidgets('a Hebrew locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('he'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('איתור התקנים'), findsOneWidget);
  });

  testWidgets('a Hungarian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('hu'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Eszközök keresése'), findsOneWidget);
  });

  testWidgets('a Norwegian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('no'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Finn enheter'), findsOneWidget);
  });

  testWidgets('a Romanian locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('ro'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Găsește dispozitive'), findsOneWidget);
  });

  testWidgets('a Slovak locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('sk'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Nájsť zariadenia'), findsOneWidget);
  });

  testWidgets('a Swedish locale reaches the widget tree', (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('sv'),
        child: Builder(
          builder: (context) => Text(context.l10n.hostScanPageTitle),
        ),
      ),
    );

    expect(find.text('Hitta enheter'), findsOneWidget);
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

  testWidgets('a Hebrew locale lays the tree out right to left',
      (tester) async {
    await tester.pumpWidget(
      wrapWithLocalizations(
        locale: const Locale('he'),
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
