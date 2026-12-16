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
        openMinute: 8 * 60,
        closeMinute: 17 * 60,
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
  testWidgets('admin web shows 24/7 and custom schedule controls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildScreen(buildSchedule()));

    expect(find.text('Jam Operasional'), findsOneWidget);
    expect(find.text('locker_01'), findsOneWidget);
    expect(find.text('Layanan aktif sepanjang hari'), findsOneWidget);

    await tester.tap(find.text('Jam khusus'));
    await tester.pump();

    expect(find.text('Minggu'), findsOneWidget);
    expect(find.text('Beroperasi melewati tengah malam'), findsNWidgets(7));
  });

  testWidgets('admin mobile opens schedule editor in a bottom sheet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(buildScreen(buildSchedule()));
    await tester.tap(find.text('locker_01'));
    await tester.pumpAndSettle();

    expect(find.text('Jam operasional locker_01'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('mobile list reflects schedule returned after saving', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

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
