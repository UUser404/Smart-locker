import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/locker.dart';
import '../models/session.dart';
import '../models/rental_record.dart';
import '../models/audit_log_record.dart';
import '../models/controller_status.dart';
import '../models/operating_hours_schedule.dart';

// === KONFIGURASI BACKEND ===
// Ganti sesuai domain backend kamu. Jangan pakai trailing slash.
const String kApiBaseUrl = 'https://smart-locker-backend-a2ck.onrender.com/api';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  final http.Client _client;
  String? _token; // diset setelah login

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('$kApiBaseUrl$path');

  /// Set token setelah login berhasil.
  void setToken(String? token) => _token = token;

  /// Header default + Authorization kalau ada token.
  Map<String, String> _headers({bool json = true}) {
    final h = <String, String>{};
    if (json) h['Content-Type'] = 'application/json';
    if (_token != null && _token!.isNotEmpty) {
      h['Authorization'] = 'Bearer $_token';
    }
    return h;
  }

  // ==================== AUTH ====================

  /// POST /api/auth/login
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final res = await _client
        .post(
          _uri('/auth/login'),
          headers: _headers(),
          body: jsonEncode({'username': username, 'password': password}),
        )
        .timeout(const Duration(seconds: 60)); // Render free tier cold start

    if (res.statusCode == 401) {
      throw ApiException('Username atau password salah', statusCode: 401);
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal login (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final session = AuthSession.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );

    // Simpan token untuk request berikutnya
    setToken(session.token);
    return session;
  }

  // ==================== ADMIN: LOCKERS ====================

  /// GET /api/admin/lockers  (butuh JWT)
  Future<List<Locker>> fetchLockers() async {
    final res = await _client
        .get(_uri('/admin/lockers'), headers: _headers(json: false))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal memuat locker (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (body['lockers'] as List<dynamic>? ?? []);
    return list.map((e) => Locker.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// GET /api/admin/devices/status (admin dan petugas)
  Future<List<ControllerStatus>> fetchControllerStatuses() async {
    final res = await _client
        .get(_uri('/admin/devices/status'), headers: _headers(json: false))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode == 403) {
      throw ApiException('Akses status perangkat ditolak', statusCode: 403);
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal memuat status ESP32 (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final devices = body['devices'] as List<dynamic>? ?? [];
    return devices
        .map((item) => ControllerStatus.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/admin/audit (admin melihat semua, petugas melihat tindakannya)
  Future<List<AuditLogRecord>> fetchAuditLogs() async {
    final res = await _client
        .get(_uri('/admin/audit'), headers: _headers(json: false))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }

    if (res.statusCode == 403) {
      throw ApiException('Akses log audit ditolak', statusCode: 403);
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal memuat log audit (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final logs = body['audit_logs'] as List<dynamic>? ?? [];
    return logs
        .map((item) => AuditLogRecord.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/admin/operating-hours (admin only)
  Future<List<OperatingHoursSchedule>> fetchOperatingHours() async {
    final res = await _client
        .get(_uri('/admin/operating-hours'), headers: _headers(json: false))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode == 403) {
      throw ApiException(
        'Hanya admin yang dapat mengubah jam operasional',
        statusCode: 403,
      );
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal memuat jam operasional (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final schedules = body['schedules'] as List<dynamic>? ?? [];
    return schedules
        .map(
          (item) =>
              OperatingHoursSchedule.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  /// PUT /api/admin/operating-hours/{lockerId} (admin only)
  Future<OperatingHoursSchedule> updateOperatingHours(
    OperatingHoursSchedule schedule,
  ) async {
    final res = await _client
        .put(
          _uri(
            '/admin/operating-hours/${Uri.encodeComponent(schedule.lockerId)}',
          ),
          headers: _headers(),
          body: jsonEncode(schedule.toJson()),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode == 403) {
      throw ApiException(
        'Hanya admin yang dapat mengubah jam operasional',
        statusCode: 403,
      );
    }
    if (res.statusCode == 400) {
      throw ApiException(
        'Rentang waktu tidak valid. Periksa setiap hari.',
        statusCode: 400,
      );
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal menyimpan jam operasional (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return OperatingHoursSchedule.fromJson(
      body['schedule'] as Map<String, dynamic>,
    );
  }

  /// POST /api/admin/lockers/{id}/resolve  (butuh JWT)
  Future<String> resolveLocker(String lockerId) async {
    final res = await _client
        .post(
          _uri('/admin/lockers/$lockerId/resolve'),
          headers: _headers(json: false),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 404) {
      throw ApiException('Locker tidak ditemukan', statusCode: 404);
    }
    if (res.statusCode == 409) {
      throw ApiException(
        'Locker tidak memerlukan penanganan lagi.',
        statusCode: 409,
      );
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Penanganan locker gagal disimpan (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return body['new_status'] as String? ?? 'empty';
  }

  /// POST /api/admin/lockers/{id}/emergency-open (butuh JWT)
  Future<void> emergencyOpenLocker({
    required String lockerId,
    required String reason,
    required bool endSession,
  }) async {
    final res = await _client
        .post(
          _uri(
            '/admin/lockers/${Uri.encodeComponent(lockerId)}/emergency-open',
          ),
          headers: _headers(),
          body: jsonEncode({'reason': reason, 'end_session': endSession}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode == 403) {
      throw ApiException('Akses buka darurat ditolak', statusCode: 403);
    }
    if (res.statusCode == 400) {
      throw ApiException('Alasan buka darurat tidak valid', statusCode: 400);
    }
    if (res.statusCode == 404) {
      throw ApiException(
        'Locker atau sesi sewa tidak ditemukan',
        statusCode: 404,
      );
    }
    if (res.statusCode == 409) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final message = switch (body['message']) {
        'LOCKER_NOT_OCCUPIED' => 'Locker tidak sedang disewa',
        'NO_ACTIVE_RENTAL' => 'Sesi sewa aktif tidak ditemukan',
        'EMERGENCY_ACTION_PENDING' =>
          'Perintah buka darurat sebelumnya masih diproses',
        _ => 'Locker tidak dapat dibuka darurat saat ini',
      };
      throw ApiException(message, statusCode: 409);
    }
    if (res.statusCode != 202) {
      throw ApiException(
        'Gagal mengirim perintah buka darurat (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }
  }

  // ==================== ADMIN: REPORTS ====================

  /// GET /api/admin/reports/rentals  (butuh JWT, role admin)
  Future<(RentalStats, List<RentalRecord>)> fetchRentalReports() async {
    final res = await _client
        .get(_uri('/admin/reports/rentals'), headers: _headers(json: false))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 403) {
      throw ApiException('Akses ditolak (bukan admin)', statusCode: 403);
    }
    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal memuat laporan (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final stats = RentalStats.fromJson(body['stats'] as Map<String, dynamic>);
    final rentals = (body['rentals'] as List<dynamic>)
        .map((e) => RentalRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    return (stats, rentals);
  }

  // ==================== DEVICE (FCM) ====================

  /// POST /api/admin/register-device  (butuh JWT petugas)
  Future<void> registerDevice({
    required String fcmToken,
    required String petugasId,
  }) async {
    final res = await _client
        .post(
          _uri('/admin/register-device'),
          headers: _headers(),
          body: jsonEncode({'fcm_token': fcmToken, 'petugas_id': petugasId}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir, silakan login ulang', statusCode: 401);
    }
    if (res.statusCode == 403) {
      throw ApiException(
        'Hanya petugas yang dapat mendaftarkan device',
        statusCode: 403,
      );
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal mendaftarkan device (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }
  }

  /// POST /api/admin/unregister-device  (butuh JWT)
  /// Dipanggil saat logout — hapus token dari backend.
  Future<void> unregisterDevice({required String fcmToken}) async {
    final res = await _client
        .post(
          _uri('/admin/unregister-device'),
          headers: _headers(),
          body: jsonEncode({'fcm_token': fcmToken}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 401) {
      throw ApiException('Sesi berakhir', statusCode: 401);
    }
    if (res.statusCode != 200) {
      throw ApiException(
        'Gagal unregister device (${res.statusCode})',
        statusCode: res.statusCode,
      );
    }
  }
}
