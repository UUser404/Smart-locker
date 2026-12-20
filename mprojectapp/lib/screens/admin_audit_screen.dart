import 'package:flutter/material.dart';

import '../models/audit_log_record.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../utils/csv_export.dart';
import '../widgets/audit_log_feed.dart';
import '../widgets/design_system_widgets.dart';

enum _AuditFilter { all, emergency, resolve }

class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({
    required this.logs,
    required this.loading,
    required this.onRefresh,
    this.error,
    super.key,
  });

  final List<AuditLogRecord> logs;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  static const _pageSize = 8;
  _AuditFilter _filter = _AuditFilter.all;
  int _page = 0;
  AuditLogRecord? _selectedLog;

  List<AuditLogRecord> get _filteredLogs => widget.logs.where((log) {
    return switch (_filter) {
      _AuditFilter.all => true,
      _AuditFilter.emergency => log.action == 'emergency_open',
      _AuditFilter.resolve => log.action == 'locker_resolved',
    };
  }).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Log Audit', style: AppType.title),
            Text(
              'Tindakan sistem dan pengguna',
              style: AppType.caption.copyWith(
                color: AppColors.neutralTextMuted,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: widget.onRefresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (screenClassOf(MediaQuery.sizeOf(context).width) ==
              ScreenClass.expanded) {
            return _buildWebPage();
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSize.contentMax),
              child: AuditLogFeed(
                logs: widget.logs,
                loading: widget.loading,
                error: widget.error,
                onRefresh: widget.onRefresh,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWebPage() {
    final filtered = _filteredLogs;
    final pageCount = (filtered.length / _pageSize).ceil();
    final page = pageCount == 0 ? 0 : _page.clamp(0, pageCount - 1).toInt();
    final visible = filtered.skip(page * _pageSize).take(_pageSize).toList();
    final selected = _selectedLog != null && filtered.contains(_selectedLog)
        ? _selectedLog
        : filtered.isEmpty
        ? null
        : filtered.first;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(AppSpace.s6),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSize.contentMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: AppSpace.s2,
                          runSpacing: AppSpace.s2,
                          children: [
                            _filterChip('Semua', _AuditFilter.all),
                            _filterChip('Buka darurat', _AuditFilter.emergency),
                            _filterChip('Ditangani', _AuditFilter.resolve),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.s3),
                      OutlinedButton.icon(
                        onPressed: filtered.isEmpty ? null : _exportCsv,
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Ekspor CSV'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, AppSize.buttonMd),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s3),
                  if (widget.error != null)
                    DesignEmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Log audit tidak dapat dimuat',
                      message: widget.error!,
                    )
                  else if (widget.loading && widget.logs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpace.s8),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (filtered.isEmpty)
                    const DesignEmptyState(
                      icon: Icons.event_note_outlined,
                      title: 'Belum ada log audit',
                      message:
                          'Tindakan yang tercatat akan muncul di halaman ini.',
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildLogTable(visible, selected)),
                        const SizedBox(width: AppSpace.s3),
                        SizedBox(
                          width: MediaQuery.sizeOf(context).width >= 1366
                              ? 416
                              : 320,
                          child: _AuditDetailPanel(log: selected),
                        ),
                      ],
                    ),
                  if (filtered.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.s3),
                    _buildPagination(filtered.length, pageCount, page),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, _AuditFilter filter) {
    final selected = _filter == filter;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.neutralInk,
      labelStyle: TextStyle(
        color: selected
            ? AppColors.neutralOnInverse
            : AppColors.neutralTextBody,
      ),
      onSelected: (_) {
        setState(() {
          _filter = filter;
          _page = 0;
        });
      },
    );
  }

  Widget _buildLogTable(List<AuditLogRecord> logs, AuditLogRecord? selected) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          headingRowColor: const WidgetStatePropertyAll(
            AppColors.neutralSurfaceMuted,
          ),
          columns: const [
            DataColumn(label: Text('Waktu')),
            DataColumn(label: Text('Pelaku')),
            DataColumn(label: Text('Aksi')),
            DataColumn(label: Text('Locker')),
            DataColumn(label: Text('Hasil')),
          ],
          rows: logs.map((log) {
            void selectLog() => setState(() => _selectedLog = log);
            return DataRow(
              selected: log.eventId == selected?.eventId,
              cells: [
                DataCell(Text(_formatTime(log.occurredAt)), onTap: selectLog),
                DataCell(Text(_actorLabel(log)), onTap: selectLog),
                DataCell(Text(log.title), onTap: selectLog),
                DataCell(Text(log.lockerId ?? '—'), onTap: selectLog),
                DataCell(_resultBadge(log), onTap: selectLog),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildPagination(int total, int pageCount, int page) {
    final first = page * _pageSize + 1;
    final last = (page + 1) * _pageSize > total
        ? total
        : (page + 1) * _pageSize;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Menampilkan $first–$last dari $total log terbaru',
            style: AppType.caption.copyWith(color: AppColors.neutralTextMuted),
          ),
        ),
        IconButton(
          onPressed: page > 0 ? () => setState(() => _page = page - 1) : null,
          tooltip: 'Halaman sebelumnya',
          icon: const Icon(Icons.chevron_left),
        ),
        Text('${page + 1} / $pageCount', style: AppType.caption),
        IconButton(
          onPressed: page + 1 < pageCount
              ? () => setState(() => _page = page + 1)
              : null,
          tooltip: 'Halaman berikutnya',
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Future<void> _exportCsv() async {
    final rows = <List<String>>[
      ['Waktu', 'Pelaku', 'Aksi', 'Locker', 'Sesi', 'Alasan', 'Hasil'],
      ..._filteredLogs.map(
        (log) => [
          log.occurredAt?.toIso8601String() ?? '',
          _actorLabel(log),
          log.title,
          log.lockerId ?? '',
          log.rentalId ?? '',
          log.reason ?? '',
          _resultText(log),
        ],
      ),
    ];
    final csv = rows.map((row) => row.map(_escapeCsv).join(',')).join('\r\n');
    final downloaded = await exportCsv(
      csv,
      'log-audit-${DateTime.now().toIso8601String().substring(0, 10)}.csv',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          downloaded
              ? 'File CSV berhasil diunduh'
              : 'Data CSV disalin ke clipboard',
        ),
      ),
    );
  }

  String _escapeCsv(String value) {
    final safeValue = RegExp(r'^[\t\r\n ]*[=+\-@]').hasMatch(value)
        ? "'$value"
        : value;
    return '"${safeValue.replaceAll('"', '""')}"';
  }

  String _actorLabel(AuditLogRecord log) =>
      log.actorName ?? log.actorUsername ?? 'Sistem';

  String _formatTime(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';
  }

  String _resultText(AuditLogRecord log) => switch (log.result) {
    'queued' => 'Perintah diantrekan',
    'resolved' => 'Selesai dicatat',
    'failed' => 'Gagal',
    null => 'Tercatat',
    _ => log.result!,
  };

  Widget _resultBadge(AuditLogRecord log) {
    final isFailure = log.result == 'failed';
    final isQueued = log.result == 'queued';
    return DesignStatusBadge(
      label: _resultText(log),
      style: isFailure
          ? AppStatus.danger
          : isQueued
          ? AppStatus.warning
          : AppStatus.success,
    );
  }
}

class _AuditDetailPanel extends StatelessWidget {
  const _AuditDetailPanel({required this.log});

  final AuditLogRecord? log;

  @override
  Widget build(BuildContext context) {
    final value = log;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        child: value == null
            ? const SizedBox(
                height: 360,
                child: DesignEmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'Pilih log untuk melihat detail',
                  message:
                      'Detail hanya menampilkan data yang tercatat server.',
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Detail log', style: AppType.subtitle),
                  const SizedBox(height: AppSpace.s3),
                  DesignStatusBadge(
                    label: value.title,
                    style: value.action == 'emergency_open'
                        ? AppStatus.danger
                        : AppStatus.success,
                  ),
                  const SizedBox(height: AppSpace.s4),
                  _DetailRow(label: 'Waktu', value: _formatTime(value)),
                  _DetailRow(
                    label: 'Pelaku',
                    value:
                        '${value.actorName ?? value.actorUsername ?? 'Sistem'}'
                        '${value.actorRole == null ? '' : ' · ${value.actorRole}'}',
                  ),
                  _DetailRow(label: 'Locker', value: value.lockerId ?? '—'),
                  if (value.reason != null)
                    _DetailRow(label: 'Alasan', value: value.reason!),
                  if (value.rentalId != null)
                    _DetailRow(label: 'Sesi sewa', value: value.rentalId!),
                  if (value.endSession != null)
                    _DetailRow(
                      label: 'Sesi',
                      value: value.endSession! ? 'Diakhiri' : 'Tetap berjalan',
                    ),
                  _DetailRow(
                    label: 'Hasil tercatat',
                    value: _resultText(value.result),
                  ),
                  const Divider(height: AppSpace.s6),
                  Text(
                    'Status fisik solenoid tidak tersedia pada data audit ini.',
                    style: AppType.caption.copyWith(
                      color: AppColors.neutralTextMuted,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _formatTime(AuditLogRecord log) {
    final value = log.occurredAt;
    if (value == null) return 'Waktu tidak tersedia';
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')} '
        '${_month(local.month)} ${local.year} · '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';
  }

  String _month(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ][month - 1];

  String _resultText(String? result) => switch (result) {
    'queued' => 'Perintah diantrekan · menunggu perangkat',
    'resolved' => 'Locker ditangani',
    'failed' => 'Gagal',
    null => 'Tercatat',
    _ => result,
  };
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppType.caption.copyWith(color: AppColors.neutralTextMuted),
          ),
          const SizedBox(height: AppSpace.s1),
          Text(value, style: AppType.bodyStrong),
        ],
      ),
    );
  }
}
