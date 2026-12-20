import 'package:flutter/material.dart';

import '../models/controller_status.dart';
import '../models/locker.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

StatusStyle lockerStatusStyle(LockerStatus status) => switch (status) {
  LockerStatus.empty => AppStatus.success,
  LockerStatus.occupied => AppStatus.info,
  LockerStatus.needsAttention => AppStatus.warning,
};

String lockerStatusLabel(LockerStatus status) => switch (status) {
  LockerStatus.empty => 'Kosong',
  LockerStatus.occupied => 'Disewa',
  LockerStatus.needsAttention => 'Perhatian',
};

class DesignStatusBadge extends StatelessWidget {
  const DesignStatusBadge({
    required this.label,
    required this.style,
    super.key,
  });

  final String label;
  final StatusStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2, vertical: 5),
      decoration: BoxDecoration(
        color: style.container,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label.toUpperCase(),
        style: AppType.micro.copyWith(color: style.text, letterSpacing: 0.2),
      ),
    );
  }
}

class DesignMetricCard extends StatelessWidget {
  const DesignMetricCard({
    required this.label,
    required this.value,
    required this.style,
    this.highlighted = false,
    this.supportingText,
    this.valueColor,
    this.valueOnTop = false,
    super.key,
  });

  final String label;
  final String value;
  final StatusStyle style;
  final bool highlighted;
  final String? supportingText;
  final Color? valueColor;
  final bool valueOnTop;

  @override
  Widget build(BuildContext context) {
    final labelWidget = Text(
      label,
      style: AppType.caption.copyWith(
        color: highlighted ? style.text : AppColors.neutralTextMuted,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final valueWidget = Text(
      value,
      style: AppType.headline.copyWith(color: valueColor ?? style.main),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return Container(
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        color: highlighted ? style.tint : AppColors.neutralSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: highlighted ? style.border : AppColors.neutralBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (valueOnTop) valueWidget else labelWidget,
          const SizedBox(height: AppSpace.s1),
          if (valueOnTop) labelWidget else valueWidget,
          if (supportingText != null) ...[
            const SizedBox(height: AppSpace.s1),
            Text(
              supportingText!,
              style: AppType.micro.copyWith(
                color: highlighted ? style.text : AppColors.neutralTextMuted,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class DesignSectionHeader extends StatelessWidget {
  const DesignSectionHeader({required this.title, this.trailing, super.key});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppType.subtitle.copyWith(color: AppColors.neutralInk),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class LockerSummaryCard extends StatelessWidget {
  const LockerSummaryCard({
    required this.locker,
    required this.onTap,
    this.tenantName,
    this.deviceStatus,
    super.key,
  });

  final Locker locker;
  final VoidCallback onTap;
  final String? tenantName;
  final ControllerStatus? deviceStatus;

  @override
  Widget build(BuildContext context) {
    final style = lockerStatusStyle(locker.status);
    final detail = switch (locker.status) {
      LockerStatus.empty => 'Siap disewa',
      LockerStatus.occupied => tenantName ?? 'Sedang digunakan',
      LockerStatus.needsAttention =>
        'Perlu diperiksa · ${locker.needsAttentionSinceLabel}',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s2),
      decoration: BoxDecoration(
        color: locker.status == LockerStatus.needsAttention
            ? style.tint
            : AppColors.neutralSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: locker.status == LockerStatus.needsAttention
              ? style.border
              : AppColors.neutralBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s4),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: style.container,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      locker.lockerId.replaceAll(RegExp(r'[^0-9]'), ''),
                      style: AppType.bodyStrong.copyWith(color: style.main),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(locker.lockerId, style: AppType.bodyStrong),
                        const SizedBox(height: AppSpace.s1),
                        Text(
                          detail,
                          style: AppType.caption.copyWith(
                            color: AppColors.neutralTextMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  DesignStatusBadge(
                    label: lockerStatusLabel(locker.status),
                    style: style,
                  ),
                  const SizedBox(width: AppSpace.s1),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.neutralTextMuted,
                  ),
                ],
              ),
              if (locker.status == LockerStatus.occupied) ...[
                const SizedBox(height: AppSpace.s3),
                Row(
                  children: [
                    Icon(Icons.schedule, size: 16, color: style.main),
                    const SizedBox(width: AppSpace.s2),
                    Text(
                      locker.displayDuration,
                      style: AppType.bodyStrong.copyWith(color: style.main),
                    ),
                    const SizedBox(width: AppSpace.s2),
                    Text(
                      'durasi sewa',
                      style: AppType.caption.copyWith(
                        color: AppColors.neutralTextMuted,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpace.s2),
              const Divider(height: 1),
              const SizedBox(height: AppSpace.s2),
              Row(
                children: [
                  const Icon(
                    Icons.sensors_outlined,
                    size: 14,
                    color: AppColors.neutralTextMuted,
                  ),
                  const SizedBox(width: AppSpace.s2),
                  Expanded(
                    child: Text(
                      deviceStatus == null
                          ? locker.controllerId == null
                                ? 'Perangkat belum ditautkan'
                                : 'Status perangkat belum tersedia'
                          : deviceStatus!.online
                          ? 'Perangkat terhubung'
                          : 'Perangkat tidak terhubung',
                      style: AppType.caption.copyWith(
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
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ControllerStatusCard extends StatelessWidget {
  const ControllerStatusCard({
    this.onRefresh,
    required this.devices,
    required this.loading,
    required this.lockers,
    this.error,
    super.key,
  });

  final List<ControllerStatus> devices;
  final Future<void> Function()? onRefresh;

  void _showOffline(BuildContext context, ControllerStatus device) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.s5),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(_deviceLabel(device), style: AppType.title),
                  ),
                  const CloseButton(),
                ],
              ),
              Card(
                color: AppColors.dangerTint,
                child: ListTile(
                  leading: const Icon(
                    Icons.wifi_off,
                    color: AppColors.dangerText,
                  ),
                  title: const Text('Perangkat tidak terhubung'),
                  subtitle: Text(
                    '${device.controllerId} · ${device.lastSeenAt == null ? "Belum pernah tersambung" : "Terakhir aktif ${_lastSeenLabel(device.lastSeenAt)}"}',
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s4),
              const Text(
                'Status pintu saat ini tidak diketahui. Perintah buka darurat memerlukan koneksi perangkat untuk dijalankan.',
              ),
              const SizedBox(height: AppSpace.s4),
              const Text('Yang bisa dicek', style: AppType.bodyStrong),
              const ListTile(
                leading: Icon(Icons.power_outlined),
                title: Text('Periksa daya perangkat.'),
              ),
              const ListTile(
                leading: Icon(Icons.wifi),
                title: Text('Periksa Wi-Fi di sekitar locker.'),
              ),
              const ListTile(
                leading: Icon(Icons.support_agent),
                title: Text(
                  'Jika mendesak, hubungi petugas yang berwenang membuka locker secara manual.',
                ),
              ),
              if (onRefresh != null)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    onRefresh!();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Cek status lagi'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  final bool loading;
  final List<Locker> lockers;
  final String? error;

  String _deviceLabel(ControllerStatus device) {
    for (final locker in lockers) {
      if (locker.controllerId == device.controllerId) return locker.lockerId;
    }
    return 'ID perangkat: ${device.controllerId}';
  }

  String _lastSeenLabel(DateTime? lastSeenAt) {
    if (lastSeenAt == null) return 'Belum pernah tersambung';
    final seconds = DateTime.now().difference(lastSeenAt).inSeconds;
    if (seconds < 5) return 'Baru saja';
    if (seconds < 60) return '$seconds detik lalu';
    final minutes = (seconds / 60).floor();
    return '$minutes menit lalu';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Koneksi perangkat', style: AppType.bodyStrong),
            const SizedBox(height: AppSpace.s2),
            if (error != null)
              Text(
                error!,
                style: AppType.caption.copyWith(color: AppColors.dangerMain),
              )
            else if (devices.isEmpty && loading)
              const LinearProgressIndicator()
            else if (devices.isEmpty)
              Text(
                'Belum ada perangkat yang terdaftar.',
                style: AppType.caption.copyWith(
                  color: AppColors.neutralTextMuted,
                ),
              )
            else
              ...devices.map(
                (device) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.s1,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            device.online
                                ? Icons.wifi_rounded
                                : Icons.wifi_off_rounded,
                            size: 18,
                            color: device.online
                                ? AppColors.successMain
                                : AppColors.dangerMain,
                          ),
                          const SizedBox(width: AppSpace.s2),
                          Expanded(
                            child: Text(
                              '${_deviceLabel(device)} · terakhir aktif '
                              '${_lastSeenLabel(device.lastSeenAt).toLowerCase()}',
                              style: AppType.caption,
                            ),
                          ),
                          DesignStatusBadge(
                            label: device.online
                                ? 'Terhubung'
                                : 'Tidak terhubung',
                            style: device.online
                                ? AppStatus.success
                                : AppStatus.danger,
                          ),
                        ],
                      ),
                    ),
                    if (!device.online)
                      OutlinedButton.icon(
                        onPressed: () => _showOffline(context, device),
                        icon: const Icon(Icons.troubleshoot),
                        label: Text('Periksa ${_deviceLabel(device)}'),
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

class DesignEmptyState extends StatelessWidget {
  const DesignEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: AppColors.neutralTextMuted),
            const SizedBox(height: AppSpace.s3),
            Text(title, style: AppType.subtitle, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s2),
            Text(
              message,
              style: AppType.bodySm.copyWith(color: AppColors.neutralTextMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
