import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mprojectapp/models/operating_hours_schedule.dart';
import 'package:mprojectapp/screens/admin_operating_hours_screen.dart';
import 'package:mprojectapp/theme/app_theme.dart';

OperatingHoursSchedule buildSchedule() {
  return OperatingHoursSchedule(
    lockerId: 'locker_01',
    mode: OperatingHoursMode.twentyFourSeven,
    rules: List.generate(
      7,
      (dayOfWeek) => OperatingHoursRule(
        dayOfWeek: dayOfWeek,
        enabled: true,
        openMinute: 0,
        closeMinute: 1440,
        crossesMidnight: false,
      ),
    ),
    operatingMode: 'open',
    nextOpenAt: null,
    controllerId: 'esp32_01',
    lockerIndex: 0,
  );
}

Widget buildScreen(
  OperatingHoursSchedule schedule, {
  Future<OperatingHoursSchedule> Function(OperatingHoursSchedule schedule)?
  onSave,
}) {
  return MaterialApp(
    theme: buildAppTheme(),
    home: AdminOperatingHoursScreen(
      schedules: [schedule],
      onRefresh: () async => [schedule],
      onSave: onSave ?? (updated) async => updated,
    ),
  );
}

void main() {
  testWidgets('copy previews days and leaving protects the draft', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildScreen(buildSchedule()));
    await tester.tap(find.text('Jam khusus'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.copy_outlined).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Senin, Selasa'), findsOneWidget);
    await tester.tap(find.text('Salin'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan jadwal?'), findsOneWidget);
    await tester.tap(find.text('Lanjut edit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('7 hari aktif'), findsOneWidget);
  });

  testWidgets('overnight overlap from Saturday to Sunday blocks saving', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    final rules = buildSchedule().rules
        .map((r) => r.copyWith(openMinute: 480, closeMinute: 1020))
        .toList();
    rules[6] = rules[6].copyWith(
      openMinute: 1200,
      closeMinute: 540,
      crossesMidnight: true,
    );
    await tester.pumpWidget(
      buildScreen(
        buildSchedule().copyWith(mode: OperatingHoursMode.custom, rules: rules),
      ),
    );
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sabtu bertumpuk dengan Minggu'),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('admin web shows 24/7 and custom schedule controls', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildScreen(buildSchedule()));

    expect(find.text('Jam Operasional'), findsOneWidget);
    expect(find.text('locker_01'), findsOneWidget);
    expect(find.text('Layanan aktif sepanjang hari'), findsOneWidget);

    await tester.tap(find.text('Jam khusus'));
    await tester.pump();

    expect(find.text('08:00'), findsNWidgets(7));
    expect(find.text('17:00'), findsNWidgets(7));
    expect(find.text('Minggu'), findsOneWidget);
    expect(find.text('Beroperasi melewati tengah malam'), findsNWidgets(7));
  });

  testWidgets('desktop selects inline and cancel restores saved mode', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildScreen(buildSchedule()));
    await tester.tap(find.text('locker_01'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.text('Jam khusus'));
    await tester.pumpAndSettle();
    expect(find.textContaining('7 hari aktif'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Layanan aktif sepanjang hari'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('admin mobile opens schedule editor in a bottom sheet', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildScreen(buildSchedule()));
    await tester.tap(find.text('locker_01'));
    await tester.pumpAndSettle();

    expect(find.text('Jam operasional locker_01'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('mobile list reflects schedule returned after saving', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      buildScreen(buildSchedule(), onSave: (updated) async => updated),
    );
    await tester.tap(find.text('locker_01'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jam khusus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Jam khusus · Buka sekarang'), findsOneWidget);
    expect(find.text('24 jam · Buka sekarang'), findsNothing);
  });
}
