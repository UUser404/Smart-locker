import 'dart:async';

import 'package:flutter/material.dart';

import '../models/audit_log_record.dart';
import '../models/controller_status.dart';
import '../models/locker.dart';
import '../models/operating_hours_schedule.dart';
import '../models/rental_record.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/design_system_widgets.dart';
import 'admin_analytics_screen.dart';
import 'admin_audit_screen.dart';
import 'admin_history_screen.dart';
import 'admin_operating_hours_screen.dart';
import 'login_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  final AuthSession session;

  const AdminHomeScreen({super.key, required this.session});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen>
    with WidgetsBindingObserver {
  late final ApiService _api;
  late final AuthService _authService;

  int _mobileIndex = 0;
  final _hoursKey = GlobalKey<AdminOperatingHoursScreenState>();

  Future<void> _selectWebPage(int index) async {
    if (index == _webIndex) return;
    final hours = _hoursKey.currentState;
    if (hours != null && !await hours.confirmLeaving()) return;
    if (mounted) setState(() => _webIndex = index);
  }

  int _webIndex = 0;
  RentalStats? _stats;
  List<RentalRecord> _rentals = [];
  List<Locker> _lockers = [];
  List<ControllerStatus> _deviceStatuses = [];
  List<AuditLogRecord> _auditLogs = [];
  List<OperatingHoursSchedule> _operatingHours = [];
  bool _loading = true;
  bool _auditLoading = true;
  bool _operatingHoursLoading = true;
  String? _error;
  String? _deviceError;
  String? _auditError;
  String? _operatingHoursError;
  DateTime? _lastFetch;
  bool _handlingExpiredSession = false;
  bool _loadingDeviceStatuses = false;
  Timer? _deviceStatusTimer;

  static const _webDestinations = [
    _AdminDestination(Icons.dashboard_outlined, 'Ringkasan'),
    _AdminDestination(Icons.grid_view_outlined, 'Locker & Perangkat'),
    _AdminDestination(Icons.receipt_long_outlined, 'Riwayat Sewa'),
    _AdminDestination(Icons.shield_outlined, 'Log Audit'),
    _AdminDestination(Icons.schedule_outlined, 'Jam Operasional'),
    _AdminDestination(Icons.groups_outlined, 'Petugas'),
    _AdminDestination(Icons.settings_outlined, 'Pengaturan'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _api = ApiService()..setToken(widget.session.token);
    _authService = AuthService(_api);
    _loadReports();
    _loadAudit();
    _loadOperatingHours();
    _loadDeviceStatuses();
    _deviceStatusTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _loadDeviceStatuses();
    });
  }

  @override
  void dispose() {
    _deviceStatusTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final now = DateTime.now();
      if (_lastFetch == null || now.difference(_lastFetch!).inSeconds > 30) {
        _refreshAdminData(silent: true);
      }
      _loadDeviceStatuses();
    }
  }

  Future<void> _loadReports({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final results = await Future.wait([
        _api.fetchLockers(),
        _api.fetchRentalReports(),
      ]);
      final lockers = results[0] as List<Locker>;
      final (stats, rentals) = results[1] as (RentalStats, List<RentalRecord>);
      if (!mounted) return;
      setState(() {
        _lockers = lockers;
        _stats = stats;
        _rentals = rentals;
        _loading = false;
        _error = null;
        _lastFetch = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 401) {
        await _handleExpiredSession();
        return;
      }
      setState(() {
        _loading = false;
        if (!silent) {
          _error =
              'Data admin tidak dapat dimuat. '
              'Periksa koneksi internet, lalu coba lagi.';
        }
      });
    }
  }

  Future<void> _loadDeviceStatuses() async {
    if (!mounted || _loadingDeviceStatuses) return;
    _loadingDeviceStatuses = true;

    try {
      final devices = await _api.fetchControllerStatuses();
      if (!mounted) return;
      setState(() {
        _deviceStatuses = devices;
        _deviceError = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 401) {
        await _handleExpiredSession();
        return;
      }
      setState(() {
        _deviceError =
            'Status perangkat tidak dapat dimuat. '
            'Muat ulang untuk mencoba lagi.';
      });
    } finally {
      _loadingDeviceStatuses = false;
    }
  }

  Future<void> _refreshDashboard() async {
    await Future.wait<void>([_loadReports(), _loadDeviceStatuses()]);
  }

  Future<void> _refreshAdminData({bool silent = false}) async {
    await Future.wait<void>([
      _loadReports(silent: silent),
      _loadDeviceStatuses(),
      _loadAudit(),
      _loadOperatingHours().then<void>((_) {}),
    ]);
  }

  Future<void> _loadAudit() async {
    if (mounted) {
      setState(() {
        _auditLoading = true;
        _auditError = null;
      });
    }

    try {
      final logs = await _api.fetchAuditLogs();
      if (!mounted) return;
      setState(() {
        _auditLogs = logs;
        _auditLoading = false;
        _auditError = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 401) {
        await _handleExpiredSession();
        return;
      }
      setState(() {
        _auditLoading = false;
        _auditError =
            'Log audit tidak dapat dimuat. '
            'Muat ulang untuk mencoba lagi.';
      });
    }
  }

  Future<List<OperatingHoursSchedule>?> _loadOperatingHours() async {
    if (mounted) {
      setState(() {
        _operatingHoursLoading = true;
        _operatingHoursError = null;
      });
    }

    try {
      final schedules = await _api.fetchOperatingHours();
      if (!mounted) return null;
      setState(() {
        _operatingHours = schedules;
        _operatingHoursLoading = false;
        _operatingHoursError = null;
      });
      return schedules;
    } catch (e) {
      if (!mounted) return null;
      if (e is ApiException && e.statusCode == 401) {
        await _handleExpiredSession();
        return null;
      }
      setState(() {
        _operatingHoursLoading = false;
        _operatingHoursError =
            'Jam operasional tidak dapat dimuat. '
            'Periksa koneksi internet, lalu coba lagi.';
      });
      return null;
    }
  }

  Future<OperatingHoursSchedule> _saveOperatingHours(
    OperatingHoursSchedule schedule,
  ) async {
    final updated = await _api.updateOperatingHours(schedule);
    if (!mounted) return updated;
    setState(() {
      _operatingHours = _operatingHours
          .map((item) => item.lockerId == updated.lockerId ? updated : item)
          .toList();
    });
    return updated;
  }

  Future<void> _handleExpiredSession() async {
    if (_handlingExpiredSession) return;
    _handlingExpiredSession = true;
    await _authService.logout();
    if (!mounted) return;

    final loginApi = ApiService();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          authService: AuthService(loginApi),
          fcmService: FcmService(loginApi),
          notice: 'Sesi login kedaluwarsa. Silakan masuk kembali.',
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('Yakin keluar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _authService.logout();
    if (!mounted) return;
    final loginApi = ApiService();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          authService: AuthService(loginApi),
          fcmService: FcmService(loginApi),
        ),
      ),
      (route) => false,
    );
  }

  Widget _selectedWebPage() {
    return switch (_webIndex) {
      0 => _buildSummary(web: true),
      1 => _buildLockerPage(),
      2 => _buildHistory(),
      3 => _buildAudit(),
      4 => _buildOperatingHours(),
      5 => const _UnavailableAdminPage(
        title: 'Manajemen Petugas',
        message: 'Data petugas dan pengelolaannya belum tersedia di API.',
      ),
      _ => _buildAccountPage(),
    };
  }

  Widget _selectedMobilePage() {
    return switch (_mobileIndex) {
      0 => _buildSummary(web: false),
      1 => _buildHistory(),
      2 => _buildAudit(),
      _ => _buildAccountPage(),
    };
  }

  Widget _buildSummary({required bool web}) => AdminAnalyticsScreen(
    userName: widget.session.nama,
    stats: _stats,
    rentals: _rentals,
    lockers: _lockers,
    deviceStatuses: _deviceStatuses,
    auditLogs: _auditLogs,
    loading: _loading,
    deviceError: _deviceError,
    auditError: _auditError,
    auditLoading: _auditLoading,
    error: _error,
    onRefresh: _refreshAdminData,
    onViewAllAudit: () => setState(() {
      if (web) {
        _webIndex = 3;
      } else {
        _mobileIndex = 2;
      }
    }),
  );

  Widget _buildLockerPage() => AdminAnalyticsScreen(
    userName: widget.session.nama,
    stats: _stats,
    rentals: _rentals,
    lockers: _lockers,
    deviceStatuses: _deviceStatuses,
    loading: _loading,
    deviceError: _deviceError,
    error: _error,
    onRefresh: _refreshDashboard,
    showLockerListOnly: true,
  );

  Widget _buildHistory() => AdminHistoryScreen(
    rentals: _rentals,
    auditLogs: _auditLogs,
    onRefresh: _refreshAdminData,
  );

  Widget _buildAudit() => AdminAuditScreen(
    logs: _auditLogs,
    loading: _auditLoading,
    error: _auditError,
    onRefresh: _loadAudit,
  );

  Widget _buildOperatingHours() => AdminOperatingHoursScreen(
    key: _hoursKey,
    schedules: _operatingHours,
    loading: _operatingHoursLoading,
    error: _operatingHoursError,
    onRefresh: _loadOperatingHours,
    onSave: _saveOperatingHours,
  );

  Widget _buildAccountPage() => _AdminAccountPage(
    session: widget.session,
    onLogout: _logout,
    showSettingsNotice: true,
    onOperatingHours: () {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AdminOperatingHoursScreen(
            schedules: _operatingHours,
            loading: _operatingHoursLoading,
            error: _operatingHoursError,
            onRefresh: _loadOperatingHours,
            onSave: _saveOperatingHours,
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isExpanded =
            screenClassOf(constraints.maxWidth) == ScreenClass.expanded;
        if (isExpanded) {
          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  SizedBox(
                    width: AppSize.sidebar,
                    child: _AdminSidebar(
                      selectedIndex: _webIndex,
                      destinations: _webDestinations,
                      name: widget.session.nama,
                      onSelected: _selectWebPage,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        _AdminWebTopbar(
                          name: widget.session.nama,
                          devices: _deviceStatuses,
                          deviceError: _deviceError,
                          loading: _loading,
                        ),
                        Expanded(child: _selectedWebPage()),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: _selectedMobilePage(),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _mobileIndex,
            onDestinationSelected: (index) =>
                setState(() => _mobileIndex = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Ringkasan',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Riwayat',
              ),
              NavigationDestination(
                icon: Icon(Icons.shield_outlined),
                selectedIcon: Icon(Icons.shield),
                label: 'Log',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu),
                selectedIcon: Icon(Icons.menu_open),
                label: 'Menu',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminWebTopbar extends StatelessWidget {
  const _AdminWebTopbar({
    required this.name,
    required this.devices,
    required this.deviceError,
    required this.loading,
  });

  final String name;
  final List<ControllerStatus> devices;
  final String? deviceError;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final online = devices.where((device) => device.online).length;
    final connectionLabel = deviceError != null
        ? 'Status perangkat gagal dimuat'
        : loading && devices.isEmpty
        ? 'Memuat status perangkat…'
        : devices.isEmpty
        ? 'Belum ada perangkat terdaftar'
        : '$online/${devices.length} perangkat terhubung';

    return Container(
      height: AppSize.topbar,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6),
      decoration: const BoxDecoration(
        color: AppColors.neutralSurface,
        border: Border(bottom: BorderSide(color: AppColors.neutralBorder)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Panel Admin',
              style: TextStyle(
                color: AppColors.neutralTextMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Icon(
            deviceError == null && devices.isNotEmpty
                ? Icons.sensors_outlined
                : Icons.sensors_off_outlined,
            size: 18,
            color: deviceError != null || devices.isEmpty
                ? AppColors.neutralTextMuted
                : online == devices.length
                ? AppColors.successMain
                : AppColors.warningMain,
          ),
          const SizedBox(width: AppSpace.s2),
          Text(
            connectionLabel,
            style: AppType.caption.copyWith(color: AppColors.neutralTextBody),
          ),
          const SizedBox(width: AppSpace.s4),
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.brandPrimaryContainer,
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: AppType.bodyStrong.copyWith(color: AppColors.brandPrimary),
            ),
          ),
          const SizedBox(width: AppSpace.s2),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppType.bodyStrong),
              Text(
                'Admin',
                style: AppType.micro.copyWith(
                  color: AppColors.neutralTextMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminDestination {
  const _AdminDestination(this.icon, this.label);

  final IconData icon;
  final String label;
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.selectedIndex,
    required this.destinations,
    required this.name,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<_AdminDestination> destinations;
  final String name;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.neutralInverse,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.s6,
              AppSpace.s6,
              AppSpace.s4,
              AppSpace.s8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Locker',
                  style: AppType.title.copyWith(
                    color: AppColors.neutralOnInverse,
                  ),
                ),
                SizedBox(height: AppSpace.s1),
                Text(
                  'Panel Admin',
                  style: AppType.overline.copyWith(
                    color: AppColors.neutralOnInverseMuted,
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < destinations.length; index++)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s2,
                vertical: AppSpace.s1,
              ),
              child: ListTile(
                selected: selectedIndex == index,
                selectedTileColor: AppColors.brandPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.field),
                ),
                leading: Icon(
                  destinations[index].icon,
                  color: selectedIndex == index
                      ? AppColors.neutralOnInverse
                      : AppColors.neutralOnInverseMuted,
                ),
                title: Text(
                  destinations[index].label,
                  style: TextStyle(
                    color: selectedIndex == index
                        ? AppColors.neutralOnInverse
                        : AppColors.neutralOnInverseMuted,
                    fontWeight: selectedIndex == index
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
                onTap: () => onSelected(index),
              ),
            ),
          const Spacer(),
          const Divider(color: AppColors.neutralInverseRaised),
          Padding(
            padding: const EdgeInsets.all(AppSpace.s4),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.neutralInverseRaised,
                  child: Icon(Icons.person, color: AppColors.neutralOnInverse),
                ),
                const SizedBox(width: AppSpace.s2),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      color: AppColors.neutralOnInverse,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminAccountPage extends StatelessWidget {
  const _AdminAccountPage({
    required this.session,
    required this.onLogout,
    required this.showSettingsNotice,
    required this.onOperatingHours,
  });

  final AuthSession session;
  final Future<void> Function() onLogout;
  final bool showSettingsNotice;
  final VoidCallback onOperatingHours;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.s4),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.brandPrimaryContainer,
                child: Text(
                  session.nama.isEmpty ? '?' : session.nama[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.brandPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              title: Text(session.nama),
              subtitle: const Text('Admin'),
            ),
          ),
          if (showSettingsNotice)
            const Card(
              child: ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Pengaturan'),
                subtitle: Text('Pengaturan sistem belum tersedia.'),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('Jam Operasional'),
              subtitle: const Text('Atur jadwal layanan per locker'),
              trailing: const Icon(Icons.chevron_right),
              onTap: onOperatingHours,
            ),
          ),
          const SizedBox(height: AppSpace.s3),
          OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}

class _UnavailableAdminPage extends StatelessWidget {
  const _UnavailableAdminPage({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: DesignEmptyState(
        icon: Icons.construction_outlined,
        title: 'Belum tersedia',
        message: message,
      ),
    );
  }
}
