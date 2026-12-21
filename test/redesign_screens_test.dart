import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mprojectapp/models/audit_log_record.dart';
import 'package:mprojectapp/models/controller_status.dart';
import 'package:mprojectapp/models/locker.dart';
import 'package:mprojectapp/models/rental_record.dart';
import 'package:mprojectapp/screens/admin_audit_screen.dart';
import 'package:mprojectapp/screens/admin_analytics_screen.dart';
import 'package:mprojectapp/screens/admin_history_screen.dart';
import 'package:mprojectapp/screens/petugas_locker_screens.dart';
import 'package:mprojectapp/theme/app_theme.dart';
import 'package:mprojectapp/utils/duration_formatter.dart';
import 'package:mprojectapp/widgets/design_system_widgets.dart';

void main() {
  testWidgets('desktop locker detail opens as a side panel', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminAnalyticsScreen(
          stats: RentalStats(totalRentals: 1, avgDurationSeconds: 300),
          rentals: [
            RentalRecord(
              rentalId: 'R-001',
              lockerId: 'locker_01',
              nama: 'Budi Santoso',
              noHp: '0812****7890',
              startedAt: DateTime.now(),
            ),
          ],
          lockers: [
            Locker(
              lockerId: 'locker_01',
              status: LockerStatus.occupied,
              elapsedSeconds: 300,
              currentRentalId: 'R-001',
              controllerId: 'esp32-01',
            ),
          ],
          deviceStatuses: [
            ControllerStatus(
              controllerId: 'esp32-01',
              online: true,
              lastSeenAt: DateTime.now(),
              onlineWindowSeconds: 60,
            ),
          ],
          loading: false,
          error: null,
          onRefresh: () async {},
          showLockerListOnly: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LockerSummaryCard));
    await tester.pumpAndSettle();

    expect(find.text('Detail locker'), findsOneWidget);
    expect(find.text('Penyewa aktif'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.textContaining('ID perangkat · esp32-01'), findsOneWidget);
    expect(find.text('TERHUBUNG'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile locker detail remains a bottom sheet', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminAnalyticsScreen(
          stats: RentalStats(totalRentals: 0, avgDurationSeconds: 0),
          rentals: const [],
          lockers: [
            Locker(
              lockerId: 'locker_02',
              status: LockerStatus.empty,
              controllerId: 'esp32-02',
            ),
          ],
          loading: false,
          error: null,
          onRefresh: () async {},
          showLockerListOnly: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LockerSummaryCard));
    await tester.pumpAndSettle();

    expect(find.text('Detail locker'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Siap disewa'),
      ),
      findsOneWidget,
    );
    expect(find.text('STATUS BELUM TERSEDIA'), findsOneWidget);
    expect(find.text('TIDAK TERHUBUNG'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('locker card explains that its device is not linked', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              LockerSummaryCard(
                locker: Locker(
                  lockerId: 'locker_01',
                  status: LockerStatus.occupied,
                ),
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Perangkat belum ditautkan'), findsOneWidget);
    expect(find.text('Terhubung'), findsNothing);
  });

  testWidgets('device status uses the locker name instead of a technical ID', (
    tester,
  ) async {
    var refreshed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ControllerStatusCard(
            onRefresh: () async {
              refreshed = true;
            },
            devices: [
              ControllerStatus(
                controllerId: 'esp32-01',
                online: false,
                lastSeenAt: DateTime.now(),
                onlineWindowSeconds: 15,
              ),
            ],
            loading: false,
            lockers: [
              Locker(
                lockerId: 'Locker 01',
                status: LockerStatus.empty,
                controllerId: 'esp32-01',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.textContaining('Locker 01 · terakhir aktif'), findsOneWidget);
    expect(find.text('TIDAK TERHUBUNG'), findsOneWidget);
    expect(find.textContaining('esp32-01'), findsNothing);
    await tester.tap(find.text('Periksa Locker 01'));
    await tester.pumpAndSettle();
    expect(find.text('Yang bisa dicek'), findsOneWidget);
    await tester.tap(find.text('Cek status lagi'));
    await tester.pumpAndSettle();
    expect(refreshed, isTrue);
  });

  testWidgets('admin summary counts emergency audit entries', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: AdminAnalyticsScreen(
            stats: RentalStats(totalRentals: 1, avgDurationSeconds: 0),
            rentals: [
              RentalRecord(
                rentalId: 'R-001',
                lockerId: 'locker_01',
                nama: 'Budi Santoso',
                noHp: '0812****7890',
                startedAt: DateTime.now(),
              ),
            ],
            lockers: const [],
            loading: false,
            error: null,
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sewa hari ini'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DesignMetricCard &&
            widget.label == 'Sewa hari ini' &&
            widget.value == '1',
      ),
      findsOneWidget,
    );
    expect(find.text('Buka darurat'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DesignMetricCard &&
            widget.label == 'Buka darurat' &&
            widget.value == '0',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin desktop summary includes event and usage panels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auditLog = AuditLogRecord(
      eventId: 'event-1',
      action: 'emergency_open',
      lockerId: 'locker_01',
      rentalId: 'R-001',
      actorUsername: 'petugas-a',
      actorName: 'Petugas A',
      actorRole: 'petugas',
      reason: 'Lupa kode',
      endSession: false,
      result: 'queued',
      occurredAt: DateTime.now(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAnalyticsScreen(
          stats: RentalStats(totalRentals: 1, avgDurationSeconds: 684),
          rentals: [
            RentalRecord(
              rentalId: 'R-001',
              lockerId: 'locker_01',
              nama: 'Budi Santoso',
              noHp: '0812****7890',
              startedAt: DateTime.now(),
            ),
          ],
          lockers: [
            Locker(
              lockerId: 'locker_01',
              status: LockerStatus.occupied,
              elapsedSeconds: 684,
            ),
            Locker(
              lockerId: 'locker_02',
              status: LockerStatus.needsAttention,
              unlockedSince: DateTime.now().subtract(
                const Duration(minutes: 6, seconds: 12),
              ),
            ),
          ],
          auditLogs: [auditLog],
          loading: false,
          error: null,
          onRefresh: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kejadian terbaru'), findsOneWidget);
    expect(find.text('Pemakaian per jam'), findsOneWidget);
    expect(find.text('locker_01 · Buka darurat'), findsOneWidget);
    expect(find.textContaining('Jumlah sesi dimulai per jam'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin web audit shows detail only from recorded fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Padding(
          padding: const EdgeInsets.only(left: 240),
          child: AdminAuditScreen(
            logs: [
              AuditLogRecord(
                eventId: 'event-1',
                action: 'emergency_open',
                lockerId: 'locker_01',
                rentalId: 'R-001',
                actorUsername: 'petugas-a',
                actorName: 'Petugas A',
                actorRole: 'petugas',
                reason: 'Lupa kode',
                endSession: false,
                result: 'queued',
                occurredAt: DateTime(2026, 12, 1, 10),
              ),
            ],
            loading: false,
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Waktu'), findsWidgets);
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(find.text('Ekspor CSV'), findsOneWidget);
    expect(find.text('Waktu'), findsWidgets);
    expect(
      find.text('Status fisik solenoid tidak tersedia pada data audit ini.'),
      findsOneWidget,
    );
    expect(
      find.text('Perintah diantrekan · menunggu perangkat'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('emergency open requires a continuous two-second hold', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? submittedReason;
    bool? submittedEndSession;
    await tester.pumpWidget(
      MaterialApp(
        home: LockerDetailScreen(
          locker: Locker(lockerId: 'locker_01', status: LockerStatus.occupied),
          onHandle: () async => false,
          onEmergencyOpen: (reason, endSession) async {
            submittedReason = reason;
            submittedEndSession = endSession;
          },
        ),
      ),
    );

    await tester.tap(find.text('Buka darurat locker_01'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pintu macet'));
    await tester.tap(find.text('Akhiri sesi'));
    await tester.pumpAndSettle();

    final holdLabel = find.text('Tahan 2 detik untuk membuka');
    await tester.ensureVisible(holdLabel);
    await tester.pumpAndSettle();
    final shortHold = await tester.startGesture(tester.getCenter(holdLabel));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Tahan...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(submittedReason, isNull);
    await shortHold.up();
    await tester.pump();
    expect(holdLabel, findsOneWidget);
    await tester.ensureVisible(holdLabel);
    await tester.pumpAndSettle();
    final fullHold = await tester.startGesture(tester.getCenter(holdLabel));
    await tester.pump(const Duration(milliseconds: 2100));
    await fullHold.up();
    await tester.pumpAndSettle();

    expect(submittedReason, 'Pintu macet');
    expect(submittedEndSession, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('resolve stays disabled until both physical checks are marked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var resolveCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LockerHandlingScreen(
          locker: Locker(
            lockerId: 'locker_02',
            status: LockerStatus.needsAttention,
          ),
          onResolve: () async {
            resolveCalls++;
          },
        ),
      ),
    );

    FilledButton resolveButton() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Selesaikan & kosongkan locker'),
    );

    expect(resolveButton().onPressed, isNull);
    final checks = find.byType(CheckboxListTile);
    await tester.ensureVisible(checks.first);
    await tester.tap(checks.first);
    await tester.pump();
    expect(resolveButton().onPressed, isNull);
    await tester.ensureVisible(checks.last);
    await tester.tap(checks.last);
    await tester.pump();

    expect(resolveButton().onPressed, isNotNull);
    expect(resolveCalls, 0);
  });

  testWidgets('rental history search filters visible sessions', (tester) async {
    final now = DateTime.now();
    final rentals = [
      RentalRecord(
        rentalId: 'R-001',
        lockerId: 'locker_01',
        nama: 'Budi Santoso',
        noHp: '0812****7890',
        startedAt: now,
      ),
      RentalRecord(
        rentalId: 'R-002',
        lockerId: 'locker_02',
        nama: 'Sinta Rahma',
        noHp: '0857****2201',
        startedAt: now.subtract(const Duration(minutes: 50)),
        endedAt: now.subtract(const Duration(minutes: 5)),
        totalDurationSeconds: 2700,
        status: 'completed',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: AdminHistoryScreen(
          rentals: rentals,
          auditLogs: [
            AuditLogRecord(
              eventId: 'event-2',
              action: 'emergency_open',
              lockerId: 'locker_02',
              rentalId: 'R-002',
              actorUsername: 'petugas-a',
              actorName: 'Petugas A',
              actorRole: 'petugas',
              reason: 'Pintu macet',
              endSession: true,
              result: 'queued',
              occurredAt: now.subtract(const Duration(minutes: 4)),
            ),
          ],
          onRefresh: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Budi Santoso'), findsOneWidget);
    expect(find.textContaining('Sinta Rahma'), findsOneWidget);
    expect(find.text('BUKA DARURAT'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'R-002');
    await tester.pumpAndSettle();

    expect(find.textContaining('Budi Santoso'), findsNothing);
    expect(find.textContaining('Sinta Rahma'), findsOneWidget);
  });

  testWidgets('mobile history aligns controls and reverses cards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminHistoryScreen(
          rentals: List.generate(
            2,
            (i) => RentalRecord(
              rentalId: 'R$i',
              lockerId: 'locker_01',
              nama: 'Nama',
              noHp: '123',
              startedAt: now.subtract(Duration(days: i)),
            ),
          ),
          onRefresh: () async {},
        ),
      ),
    );
    await tester.tap(find.text('Hari ini'));
    await tester.pumpAndSettle();
    for (final field in find.byType(InputDecorator).evaluate()) {
      expect(field.size!.height, 48);
    }
    expect(
      tester.getTopLeft(find.text('#R0')).dy,
      lessThan(tester.getTopLeft(find.text('#R1')).dy),
    );
    await tester.tap(find.text('Terbaru'));
    await tester.pumpAndSettle();
    expect(find.text('Terlama'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('#R1')).dy,
      lessThan(tester.getTopLeft(find.text('#R0')).dy),
    );
  });

  testWidgets('rental history paginates eight rows at a time', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final rentals = List.generate(
      9,
      (index) => RentalRecord(
        rentalId: 'R-${index.toString().padLeft(2, '0')}',
        lockerId: 'locker_01',
        nama: 'Penyewa $index',
        noHp: '0812****0000',
        startedAt: now.subtract(Duration(minutes: index)),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AdminHistoryScreen(rentals: rentals, onRefresh: () async {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Menampilkan 1–8 dari 9 sesi'), findsOneWidget);
    expect(find.text('R-08'), findsNothing);
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();

    expect(find.text('Menampilkan 9–9 dari 9 sesi'), findsOneWidget);
    expect(find.text('R-08'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('R-08'), findsOneWidget);
    expect(find.text('R-00'), findsNothing);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('R-00'), findsOneWidget);
    expect(find.text('R-08'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('last seen uses the largest complete unit', () {
    final now = DateTime.utc(2026, 1, 10);
    String label(int seconds) =>
        formatLastSeen(now.subtract(Duration(seconds: seconds)), now: now);
    expect(label(59), '59 detik lalu');
    expect(label(60), '1 menit lalu');
    expect(label(3600), '1 jam lalu');
    expect(label(86400), '1 hari lalu');
    expect(label(432000), '5 hari lalu');
  });
}
