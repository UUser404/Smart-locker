import 'package:flutter/material.dart';

import '../models/controller_status.dart';
import '../models/audit_log_record.dart';
import '../models/locker.dart';
import '../models/rental_record.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/design_system_widgets.dart';

class AdminAnalyticsScreen extends StatelessWidget {
  const AdminAnalyticsScreen({
    this.userName,
    required this.stats,
    required this.rentals,
    required this.lockers,
    this.deviceStatuses = const [],
    this.auditLogs = const [],
    this.deviceError,
    this.auditError,
    this.auditLoading = false,
    this.onViewAllAudit,
    required this.loading,
    required this.error,
    required this.onRefresh,
    this.showLockerListOnly = false,
    super.key,
  });

  final String? userName;
  final RentalStats? stats;
  final List<RentalRecord> rentals;
  final List<Locker> lockers;
  final List<ControllerStatus> deviceStatuses;
  final List<AuditLogRecord> auditLogs;
  final String? deviceError;
  final String? auditError;
  final bool auditLoading;
  final VoidCallback? onViewAllAudit;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final bool showLockerListOnly;

  int _count(LockerStatus status) =>
      lockers.where((locker) => locker.status == status).length;

  String? _tenantFor(Locker locker) {
    for (final rental in rentals) {
      if (rental.lockerId == locker.lockerId && rental.endedAt == null) {
        return '${rental.nama} · ${rental.noHp}';
      }
    }
    return null;
  }

  RentalRecord? _activeRentalFor(Locker locker) {
    for (final rental in rentals) {
      if (rental.lockerId == locker.lockerId &&
          rental.endedAt == null &&
          (locker.currentRentalId == null ||
              rental.rentalId == locker.currentRentalId)) {
        return rental;
      }
    }
    return null;
  }

  ControllerStatus? _deviceStatusFor(Locker locker) {
    for (final device in deviceStatuses) {
      if (device.controllerId == locker.controllerId) return device;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final title = showLockerListOnly ? 'Locker & Perangkat' : 'Ringkasan';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppType.title),
            Text(
              userName == null || userName!.isEmpty
                  ? 'Admin · ${lockers.length} locker'
                  : 'Admin · $userName',
              style: AppType.caption.copyWith(
                color: AppColors.neutralTextMuted,
              ),
            ),
          ],
        ),
        actions: [
          if (!showLockerListOnly && MediaQuery.sizeOf(context).width >= 768)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s2),
              child: Center(
                child: Text(
                  deviceStatuses.isEmpty
                      ? 'Belum ada perangkat terdaftar'
                      : '${deviceStatuses.where((device) => device.online).length}'
                            '/${deviceStatuses.length} perangkat terhubung',
                  style: AppType.caption.copyWith(
                    color: AppColors.neutralTextMuted,
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: error != null && lockers.isEmpty && rentals.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 100),
                  DesignEmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Data tidak dapat dimuat',
                    message: error!,
                  ),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ),
                ],
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSize.contentMax,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final useWebLayout = constraints.maxWidth >= 768;
                      return ListView(
                        padding: const EdgeInsets.all(AppSpace.s4),
                        children: showLockerListOnly
                            ? _lockerPage(context)
                            : useWebLayout
                            ? _webSummaryPage(context)
                            : _summaryPage(context),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }

  List<Widget> _summaryPage(BuildContext context) {
    final activeCount = rentals
        .where((rental) => rental.endedAt == null)
        .length;
    final attentionLockers = lockers
        .where((locker) => locker.status == LockerStatus.needsAttention)
        .toList();
    final attentionLocker = attentionLockers.isEmpty
        ? null
        : attentionLockers.first;

    return [
      ControllerStatusCard(
        onRefresh: onRefresh,
        devices: deviceStatuses,
        loading: loading,
        lockers: lockers,
        error: deviceError,
      ),
      const SizedBox(height: AppSpace.s4),
      if (attentionLocker != null) ...[
        _AttentionBanner(
          count: attentionLockers.length,
          locker: attentionLocker,
          onTap: () => _showLockerDetails(context, attentionLocker),
          expanded: false,
        ),
        const SizedBox(height: AppSpace.s4),
      ],
      _metricsGrid(context, columns: 2),
      const SizedBox(height: AppSpace.s6),
      DesignSectionHeader(
        title: 'Status locker',
        trailing: DesignStatusBadge(
          label: '$activeCount sesi aktif',
          style: AppStatus.info,
        ),
      ),
      const SizedBox(height: AppSpace.s2),
      if (lockers.isEmpty && loading)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpace.s8),
            child: CircularProgressIndicator(),
          ),
        )
      else if (lockers.isEmpty)
        const DesignEmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Belum ada locker',
          message: 'Data locker akan muncul di sini setelah tersedia.',
        )
      else
        ...lockers.map(
          (locker) => LockerSummaryCard(
            locker: locker,
            tenantName: _tenantFor(locker),
            deviceStatus: _deviceStatusFor(locker),
            onTap: () => _showLockerDetails(context, locker),
          ),
        ),
      const SizedBox(height: AppSpace.s4),
      const _DataAvailabilityCard(
        title: 'Aktivitas terbaru',
        message: 'Buka menu Log Audit untuk melihat tindakan yang tercatat.',
      ),
    ];
  }

  List<Widget> _webSummaryPage(BuildContext context) {
    final attentionLockers = lockers
        .where((locker) => locker.status == LockerStatus.needsAttention)
        .toList();
    final attentionLocker = attentionLockers.isEmpty
        ? null
        : attentionLockers.first;

    return [
      ControllerStatusCard(
        onRefresh: onRefresh,
        devices: deviceStatuses,
        loading: loading,
        lockers: lockers,
        error: deviceError,
      ),
      const SizedBox(height: AppSpace.s4),
      if (attentionLocker != null) ...[
        _AttentionBanner(
          count: attentionLockers.length,
          locker: attentionLocker,
          onTap: () => _showLockerDetails(context, attentionLocker),
          expanded: true,
        ),
        const SizedBox(height: AppSpace.s4),
      ],
      _metricsGrid(context, columns: 4),
      const SizedBox(height: AppSpace.s6),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DesignSectionHeader(
                  title: 'Status locker',
                  trailing: DesignStatusBadge(
                    label:
                        '${rentals.where((rental) => rental.endedAt == null).length} sesi aktif',
                    style: AppStatus.info,
                  ),
                ),
                const SizedBox(height: AppSpace.s2),
                if (lockers.isEmpty && loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpace.s8),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (lockers.isEmpty)
                  const DesignEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum ada locker',
                    message:
                        'Data locker akan muncul di sini setelah tersedia.',
                  )
                else
                  GridView.builder(
                    itemCount: lockers.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisExtent: 220,
                          crossAxisSpacing: AppSpace.s2,
                          mainAxisSpacing: AppSpace.s2,
                        ),
                    itemBuilder: (context, index) {
                      final locker = lockers[index];
                      return _AdminWebLockerCard(
                        locker: locker,
                        tenantName: _tenantFor(locker),
                        deviceStatus: _deviceStatusFor(locker),
                        onTap: () => _showLockerDetails(context, locker),
                      );
                    },
                  ),
                const SizedBox(height: AppSpace.s4),
                _UsageChart(rentals: rentals),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s4),
          Expanded(
            flex: 5,
            child: _RecentEventsPanel(
              logs: auditLogs,
              loading: auditLoading,
              error: auditError,
              onViewAll: onViewAllAudit,
            ),
          ),
        ],
      ),
    ];
  }

  Widget _metricsGrid(BuildContext context, {required int columns}) {
    final attentionCount = _count(LockerStatus.needsAttention);
    final now = DateTime.now();
    final todayRentalCount = rentals.where((rental) {
      final startedAt = rental.startedAt.toLocal();
      return startedAt.year == now.year &&
          startedAt.month == now.month &&
          startedAt.day == now.day;
    }).length;
    final emergencyCount = auditLogs
        .where((log) => log.action == 'emergency_open')
        .length;

    return GridView(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisExtent: 120 * MediaQuery.textScalerOf(context).scale(1),
        mainAxisSpacing: AppSpace.s2,
        crossAxisSpacing: AppSpace.s2,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        DesignMetricCard(
          label: 'Sewa hari ini',
          value: loading && rentals.isEmpty ? '—' : '$todayRentalCount',
          style: AppStatus.info,
          valueColor: AppColors.neutralInk,
          supportingText: 'Sesi dimulai hari ini',
        ),
        DesignMetricCard(
          label: 'Rata-rata durasi',
          value: stats?.displayAvgDuration ?? '-',
          style: AppStatus.success,
          valueColor: AppColors.neutralInk,
          supportingText: '${stats?.totalRentals ?? rentals.length} sesi',
        ),
        DesignMetricCard(
          label: 'Perhatian',
          value: '$attentionCount',
          style: AppStatus.warning,
          highlighted: attentionCount > 0,
          supportingText: 'Locker perlu diperiksa',
        ),
        DesignMetricCard(
          label: 'Buka darurat',
          value: auditError != null || (auditLoading && auditLogs.isEmpty)
              ? '—'
              : '$emergencyCount',
          style: AppStatus.danger,
          valueColor: AppColors.dangerMain,
          supportingText: auditError == null
              ? 'Permintaan di log terbaru'
              : 'Log audit tidak dapat dimuat',
        ),
      ],
    );
  }

  List<Widget> _lockerPage(BuildContext context) {
    return [
      ControllerStatusCard(
        onRefresh: onRefresh,
        devices: deviceStatuses,
        loading: loading,
        lockers: lockers,
        error: deviceError,
      ),
      const SizedBox(height: AppSpace.s3),
      DesignSectionHeader(title: 'Semua locker (${lockers.length})'),
      const SizedBox(height: AppSpace.s2),
      if (lockers.isEmpty && loading)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpace.s8),
            child: CircularProgressIndicator(),
          ),
        )
      else if (lockers.isEmpty)
        const DesignEmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'Belum ada data locker',
          message: 'Tarik layar ke bawah untuk memuat ulang.',
        )
      else
        ...lockers.map(
          (locker) => LockerSummaryCard(
            locker: locker,
            tenantName: _tenantFor(locker),
            deviceStatus: _deviceStatusFor(locker),
            onTap: () => _showLockerDetails(context, locker),
          ),
        ),
    ];
  }

  void _showLockerDetails(BuildContext context, Locker locker) {
    final deviceStatus = _deviceStatusFor(locker);
    final activeRental = _activeRentalFor(locker);
    if (MediaQuery.sizeOf(context).width >= 1024) {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
        barrierColor: AppColors.neutralInk.withValues(alpha: 0.32),
        transitionDuration: AppMotion.base,
        pageBuilder: (context, animation, secondaryAnimation) {
          final width = MediaQuery.sizeOf(context).width;
          return SafeArea(
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: width >= 1280 ? 416 : width * 0.42,
                margin: const EdgeInsets.all(AppSpace.s3),
                child: Material(
                  color: AppColors.neutralSurface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  clipBehavior: Clip.antiAlias,
                  child: _LockerDetailsPanel(
                    locker: locker,
                    deviceStatus: deviceStatus,
                    activeRental: activeRental,
                    onClose: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          );
        },
        transitionBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: _LockerDetailsPanel(
            locker: locker,
            deviceStatus: deviceStatus,
            activeRental: activeRental,
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}

class _LockerDetailsPanel extends StatelessWidget {
  const _LockerDetailsPanel({
    required this.locker,
    required this.deviceStatus,
    required this.activeRental,
    required this.onClose,
  });

  final Locker locker;
  final ControllerStatus? deviceStatus;
  final RentalRecord? activeRental;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final style = lockerStatusStyle(locker.status);
    final deviceLabel = locker.controllerId == null
        ? 'Belum ditautkan'
        : deviceStatus == null
        ? 'Status belum tersedia'
        : deviceStatus!.online
        ? 'Terhubung'
        : 'Tidak terhubung';
    final deviceStyle = deviceStatus == null
        ? AppStatus.warning
        : deviceStatus!.online
        ? AppStatus.success
        : AppStatus.danger;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s5,
            AppSpace.s4,
            AppSpace.s3,
            AppSpace.s3,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Detail locker',
                      style: AppType.caption.copyWith(
                        color: AppColors.neutralTextMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s1),
                    Text(locker.lockerId, style: AppType.title),
                  ],
                ),
              ),
              DesignStatusBadge(
                label: lockerStatusLabel(locker.status),
                style: style,
              ),
              const SizedBox(width: AppSpace.s2),
              IconButton(
                onPressed: onClose,
                tooltip: 'Tutup detail',
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.s5),
            children: [
              _DetailSection(
                title: 'Status locker',
                child: _DetailCard(
                  icon: locker.status == LockerStatus.needsAttention
                      ? Icons.warning_amber_rounded
                      : locker.status == LockerStatus.occupied
                      ? Icons.lock_clock_outlined
                      : Icons.check_circle_outline,
                  color: style.main,
                  title: switch (locker.status) {
                    LockerStatus.empty => 'Siap disewa',
                    LockerStatus.occupied => 'Sesi sedang berjalan',
                    LockerStatus.needsAttention => 'Perlu perhatian',
                  },
                  subtitle: switch (locker.status) {
                    LockerStatus.empty => 'Locker tidak memiliki sesi aktif.',
                    LockerStatus.occupied =>
                      'Durasi sewa · ${locker.displayDuration}',
                    LockerStatus.needsAttention =>
                      'Pintu terbuka · ${locker.displayDuration}\n'
                          'Perhatian sejak ${locker.needsAttentionSinceLabel}',
                  },
                ),
              ),
              if (activeRental != null ||
                  locker.status == LockerStatus.occupied) ...[
                const SizedBox(height: AppSpace.s4),
                _DetailSection(
                  title: 'Penyewa aktif',
                  child: _DetailCard(
                    icon: Icons.person_outline,
                    color: AppColors.infoMain,
                    title: activeRental?.nama ?? 'Data penyewa tidak tersedia',
                    subtitle: activeRental == null
                        ? locker.currentRentalId == null
                              ? 'Data sesi aktif belum tersedia.'
                              : 'Sesi ${locker.currentRentalId} · detail belum tersedia.'
                        : '${activeRental!.noHp}\n'
                              'Sesi ${activeRental!.rentalId} · mulai '
                              '${_formatDateTime(activeRental!.startedAt)}',
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.s4),
              _DetailSection(
                title: 'Koneksi perangkat',
                child: _DetailCard(
                  icon: deviceStatus?.online == true
                      ? Icons.sensors_outlined
                      : Icons.sensors_off_outlined,
                  color: deviceStyle.main,
                  title: locker.controllerId == null
                      ? 'Perangkat belum ditautkan'
                      : deviceStatus == null
                      ? 'Status perangkat belum tersedia'
                      : deviceStatus!.online
                      ? 'Perangkat terhubung'
                      : 'Perangkat tidak terhubung',
                  subtitle: locker.controllerId == null
                      ? 'Perangkat belum ditautkan ke locker ini.'
                      : deviceStatus == null
                      ? 'Data koneksi belum tersedia. Muat ulang untuk mencoba lagi.'
                      : 'Terakhir aktif · ${_formatLastSeen(deviceStatus!.lastSeenAt)}'
                            '\nID perangkat · ${locker.controllerId}',
                  trailing: locker.controllerId == null
                      ? null
                      : DesignStatusBadge(
                          label: deviceLabel,
                          style: deviceStyle,
                        ),
                ),
              ),
              const SizedBox(height: AppSpace.s4),
              Card(
                color: AppColors.neutralSurfaceMuted,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.s3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: AppColors.neutralTextMuted,
                      ),
                      const SizedBox(width: AppSpace.s2),
                      Expanded(
                        child: Text(
                          'Status koneksi menunjukkan kapan perangkat terakhir '
                          'mengirim pembaruan. Status ini tidak memastikan posisi '
                          'fisik pintu.',
                          style: AppType.caption.copyWith(
                            color: AppColors.neutralTextMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatLastSeen(DateTime? value) {
    if (value == null) return 'Belum pernah tersambung';
    final difference = DateTime.now().difference(value);
    if (difference.inSeconds < 5) return 'Baru saja';
    if (difference.inMinutes < 1) return '${difference.inSeconds} detik lalu';
    if (difference.inHours < 1) return '${difference.inMinutes} menit lalu';
    return _formatDateTime(value);
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppType.bodyStrong),
        const SizedBox(height: AppSpace.s2),
        child,
      ],
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: AppSpace.s2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppType.bodyStrong),
                  const SizedBox(height: AppSpace.s1),
                  Text(
                    subtitle,
                    style: AppType.caption.copyWith(
                      color: AppColors.neutralTextBody,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.s2),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _AttentionBanner extends StatelessWidget {
  const _AttentionBanner({
    required this.count,
    required this.locker,
    required this.onTap,
    required this.expanded,
  });

  final int count;
  final Locker locker;
  final VoidCallback onTap;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppStatus.warning.tint,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppStatus.warning.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s4),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.warningContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warningText,
                ),
              ),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${locker.lockerId} · pintu terbuka ${locker.displayDuration}',
                      style: AppType.bodyStrong,
                    ),
                    Text(
                      '$count locker perlu perhatian · status koneksi ditampilkan per locker',
                      style: AppType.caption.copyWith(
                        color: AppColors.neutralTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (expanded) ...[
                const SizedBox(width: AppSpace.s3),
                FilledButton(
                  onPressed: onTap,
                  child: const Text('Lihat detail'),
                ),
              ] else
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.neutralTextMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminWebLockerCard extends StatelessWidget {
  const _AdminWebLockerCard({
    required this.locker,
    required this.tenantName,
    required this.deviceStatus,
    required this.onTap,
  });

  final Locker locker;
  final String? tenantName;
  final ControllerStatus? deviceStatus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = lockerStatusStyle(locker.status);
    final attention = locker.status == LockerStatus.needsAttention;
    final occupied = locker.status == LockerStatus.occupied;
    final number = locker.lockerId.replaceAll(RegExp(r'[^0-9]'), '');
    final metric = occupied
        ? locker.displayDuration
        : attention
        ? locker.displayDuration
        : 'Siap';

    return Card(
      color: attention ? style.tint : AppColors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: attention ? style.border : AppColors.neutralBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: style.container,
                    child: Text(
                      number,
                      style: AppType.bodyStrong.copyWith(color: style.main),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(locker.lockerId, style: AppType.bodyStrong),
                        Text(
                          occupied
                              ? tenantName ?? 'Penyewa tidak tersedia'
                              : attention
                              ? 'Tidak ada penyewa aktif'
                              : 'Siap disewa',
                          style: AppType.caption.copyWith(
                            color: AppColors.neutralTextMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.s1),
                  DesignStatusBadge(
                    label: lockerStatusLabel(locker.status),
                    style: style,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s3),
              Text(
                metric,
                style: AppType.headline.copyWith(
                  color: attention
                      ? AppColors.dangerMain
                      : occupied
                      ? AppColors.infoMain
                      : AppColors.successMain,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                attention
                    ? 'pintu terbuka'
                    : occupied
                    ? 'durasi sewa'
                    : 'status locker',
                style: AppType.caption.copyWith(
                  color: AppColors.neutralTextMuted,
                ),
              ),
              const Spacer(),
              const Divider(height: AppSpace.s3),
              Row(
                children: [
                  Icon(
                    Icons.sensors_outlined,
                    size: 14,
                    color: deviceStatus == null
                        ? AppColors.neutralTextMuted
                        : deviceStatus!.online
                        ? AppColors.successMain
                        : AppColors.dangerMain,
                  ),
                  const SizedBox(width: AppSpace.s1),
                  Expanded(
                    child: Text(
                      deviceStatus == null
                          ? locker.controllerId == null
                                ? 'Perangkat belum ditautkan'
                                : 'Status perangkat belum tersedia'
                          : '${deviceStatus!.online ? 'Perangkat terhubung' : 'Perangkat tidak terhubung'}'
                                ' · ${_lastSeenLabel(deviceStatus!.lastSeenAt)}',
                      style: AppType.micro.copyWith(
                        color: deviceStatus == null
                            ? AppColors.neutralTextMuted
                            : deviceStatus!.online
                            ? AppColors.successText
                            : AppColors.dangerMain,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: onTap,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, AppSize.touchMin),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s2,
                      ),
                    ),
                    child: const Text('Detail'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _lastSeenLabel(DateTime? value) {
    if (value == null) return 'belum pernah tersambung';
    final seconds = DateTime.now().difference(value).inSeconds;
    if (seconds < 5) return 'baru saja';
    if (seconds < 60) return '$seconds dtk lalu';
    return '${seconds ~/ 60} mnt lalu';
  }
}

class _RecentEventsPanel extends StatelessWidget {
  const _RecentEventsPanel({
    required this.logs,
    required this.loading,
    required this.error,
    required this.onViewAll,
  });

  final List<AuditLogRecord> logs;
  final bool loading;
  final String? error;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    final recent = [...logs]
      ..sort((a, b) {
        final aTime = a.occurredAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.occurredAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DesignSectionHeader(
          title: 'Kejadian terbaru',
          trailing: TextButton(
            onPressed: onViewAll,
            child: const Text('Lihat semua'),
          ),
        ),
        const SizedBox(height: AppSpace.s2),
        Card(
          child: SizedBox(
            height: 414,
            width: double.infinity,
            child: error != null
                ? Padding(
                    padding: const EdgeInsets.all(AppSpace.s4),
                    child: DesignEmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Log audit tidak dapat dimuat',
                      message: error!,
                    ),
                  )
                : loading && recent.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : recent.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(AppSpace.s4),
                    child: DesignEmptyState(
                      icon: Icons.event_note_outlined,
                      title: 'Belum ada aktivitas tercatat',
                      message:
                          'Aktivitas perangkat yang tidak dicatat sebagai audit tidak ditampilkan di sini.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpace.s3),
                    itemCount: recent.length > 6 ? 6 : recent.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: AppSpace.s3),
                    itemBuilder: (context, index) {
                      final log = recent[index];
                      final isEmergency = log.action == 'emergency_open';
                      final time = log.occurredAt?.toLocal();
                      final timeLabel = time == null
                          ? 'Waktu tidak tersedia'
                          : '${time.hour.toString().padLeft(2, '0')}:'
                                '${time.minute.toString().padLeft(2, '0')} · '
                                '${log.actorName ?? log.actorUsername ?? 'Sistem'}'
                                '${log.result == null ? '' : ' · ${_resultLabel(log.result)}'}';
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isEmergency
                                ? Icons.lock_open_outlined
                                : Icons.check_circle_outline,
                            color: isEmergency
                                ? AppColors.dangerMain
                                : AppColors.successMain,
                            size: 18,
                          ),
                          const SizedBox(width: AppSpace.s2),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${log.lockerId ?? 'Sistem'} · ${log.title}',
                                  style: AppType.bodyStrong,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  timeLabel,
                                  style: AppType.caption.copyWith(
                                    color: AppColors.neutralTextMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  String _resultLabel(String? result) => switch (result) {
    'queued' => 'Perintah diantrekan',
    'resolved' => 'Ditangani',
    'failed' => 'Gagal',
    null => '',
    _ => result,
  };
}

class _UsageChart extends StatelessWidget {
  const _UsageChart({required this.rentals});

  final List<RentalRecord> rentals;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final startOfRange = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 6));
    final hourlyCounts = List<int>.filled(24, 0);
    for (final rental in rentals) {
      final startedAt = rental.startedAt.toLocal();
      if (!startedAt.isBefore(startOfRange) && !startedAt.isAfter(now)) {
        hourlyCounts[startedAt.hour]++;
      }
    }
    final recentCount = hourlyCounts.fold<int>(0, (sum, value) => sum + value);
    final maxCount = hourlyCounts.fold<int>(0, (max, value) {
      return value > max ? value : max;
    });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Pemakaian per jam', style: AppType.subtitle),
                ),
                Text(
                  '7 hari terakhir',
                  style: AppType.caption.copyWith(
                    color: AppColors.neutralTextMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s4),
            if (recentCount == 0)
              const SizedBox(
                height: 200,
                child: DesignEmptyState(
                  icon: Icons.bar_chart_outlined,
                  title: 'Belum ada sewa dalam 7 hari terakhir',
                  message: 'Grafik akan terisi setelah sesi sewa tercatat.',
                ),
              )
            else
              SizedBox(
                height: 200,
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(24, (hour) {
                          final count = hourlyCounts[hour];
                          final fraction = maxCount == 0
                              ? 0.0
                              : count / maxCount;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: Tooltip(
                                message: '$hour:00 · $count sesi',
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    heightFactor: maxCount == 0
                                        ? 0.025
                                        : fraction,
                                    widthFactor: 0.78,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: count == maxCount && count > 0
                                            ? AppColors.brandPrimary
                                            : AppColors.infoContainer,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(5),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Row(
                      children: List.generate(
                        24,
                        (hour) => Expanded(
                          child: Text(
                            hour % 3 == 0
                                ? hour.toString().padLeft(2, '0')
                                : '',
                            textAlign: TextAlign.center,
                            style: AppType.micro.copyWith(
                              color: AppColors.neutralTextMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s1),
                    Text(
                      'Jumlah sesi dimulai per jam · $recentCount sesi dalam rentang ini',
                      style: AppType.micro.copyWith(
                        color: AppColors.neutralTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DataAvailabilityCard extends StatelessWidget {
  const _DataAvailabilityCard({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.neutralSurfaceMuted,
      child: ListTile(
        leading: const Icon(
          Icons.info_outline,
          color: AppColors.neutralTextMuted,
        ),
        title: Text(title, style: AppType.bodyStrong),
        subtitle: Text(message, style: AppType.caption),
      ),
    );
  }
}
