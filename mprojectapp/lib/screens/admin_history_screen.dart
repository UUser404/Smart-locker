import 'package:flutter/material.dart';

import '../models/audit_log_record.dart';
import '../models/rental_record.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../utils/csv_export.dart';
import '../utils/duration_formatter.dart';
import '../widgets/design_system_widgets.dart';

enum _RentalStatusFilter { all, active, completed }

class AdminHistoryScreen extends StatefulWidget {
  const AdminHistoryScreen({
    required this.rentals,
    this.auditLogs = const [],
    required this.onRefresh,
    super.key,
  });

  final List<RentalRecord> rentals;
  final List<AuditLogRecord> auditLogs;
  final Future<void> Function() onRefresh;

  @override
  State<AdminHistoryScreen> createState() => _AdminHistoryScreenState();
}

class _AdminHistoryScreenState extends State<AdminHistoryScreen> {
  final _searchController = TextEditingController();
  _RentalStatusFilter _statusFilter = _RentalStatusFilter.all;
  String _lockerFilter = 'Semua locker';
  bool _todayOnly = true;
  static const _pageSize = 8;
  int _page = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _lockerOptions {
    final options =
        widget.rentals.map((rental) => rental.lockerId).toSet().toList()
          ..sort();
    return ['Semua locker', ...options];
  }

  String get _effectiveLockerFilter =>
      _lockerOptions.contains(_lockerFilter) ? _lockerFilter : 'Semua locker';

  List<RentalRecord> get _filteredRentals {
    final query = _searchController.text.trim().toLowerCase();
    final now = DateTime.now();
    return widget.rentals.where((rental) {
      final matchesStatus = switch (_statusFilter) {
        _RentalStatusFilter.all => true,
        _RentalStatusFilter.active => rental.endedAt == null,
        _RentalStatusFilter.completed => rental.endedAt != null,
      };
      final matchesLocker =
          _effectiveLockerFilter == 'Semua locker' ||
          rental.lockerId == _effectiveLockerFilter;
      final matchesToday =
          !_todayOnly || _isSameDate(rental.startedAt.toLocal(), now);
      final matchesQuery =
          query.isEmpty ||
          rental.nama.toLowerCase().contains(query) ||
          rental.noHp.toLowerCase().contains(query) ||
          rental.rentalId.toLowerCase().contains(query);
      return matchesStatus && matchesLocker && matchesToday && matchesQuery;
    }).toList();
  }

  bool _isSameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  List<RentalRecord> _pageOf(List<RentalRecord> rentals, int page) {
    final start = page * _pageSize;
    if (start >= rentals.length) return const [];
    return rentals.skip(start).take(_pageSize).toList();
  }

  Future<void> _exportCsv() async {
    final records = _filteredRentals;
    final rows = <List<String>>[
      [
        'ID Sesi',
        'Locker',
        'Penyewa',
        'Telepon',
        'Mulai',
        'Selesai',
        'Durasi',
        'Status',
      ],
      ...records.map(
        (rental) => [
          rental.rentalId,
          rental.lockerId,
          rental.nama,
          rental.noHp,
          rental.startedAt.toIso8601String(),
          rental.endedAt?.toIso8601String() ?? '',
          rental.endedAt == null
              ? _displayDuration(rental)
              : rental.displayDuration,
          _statusLabel(rental),
        ],
      ),
    ];
    final csv = rows.map((row) => row.map(_escapeCsv).join(',')).join('\r\n');
    final downloaded = await exportCsv(
      csv,
      'riwayat-sewa-${DateTime.now().toIso8601String().substring(0, 10)}.csv',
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

  String _statusLabel(RentalRecord rental) {
    final events =
        widget.auditLogs
            .where((log) => log.rentalId == rental.rentalId)
            .toList()
          ..sort((a, b) {
            final aTime = a.occurredAt?.millisecondsSinceEpoch ?? 0;
            final bTime = b.occurredAt?.millisecondsSinceEpoch ?? 0;
            return bTime.compareTo(aTime);
          });
    final action = events.isEmpty ? null : events.first.action;
    return switch (action) {
      'emergency_open' => 'Buka darurat',
      'locker_resolved' => 'Ditangani petugas',
      _ => rental.endedAt == null ? 'Berjalan' : 'Selesai',
    };
  }

  StatusStyle _statusStyle(RentalRecord rental) =>
      switch (_statusLabel(rental)) {
        'Buka darurat' => AppStatus.danger,
        'Ditangani petugas' => AppStatus.success,
        'Berjalan' => AppStatus.info,
        _ => AppStatus.success,
      };

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRentals;
    final pageCount = (filtered.length / _pageSize).ceil();
    final page = pageCount == 0 ? 0 : _page.clamp(0, pageCount - 1).toInt();
    final visible = _pageOf(filtered, page);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Riwayat Sewa', style: AppType.title),
            Text(
              '${widget.rentals.length} sesi',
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
      body: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSize.contentMax),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isExpanded =
                    screenClassOf(MediaQuery.sizeOf(context).width) ==
                    ScreenClass.expanded;
                return ListView(
                  padding: const EdgeInsets.all(AppSpace.s4),
                  children: [
                    _buildFilters(isExpanded),
                    const SizedBox(height: AppSpace.s3),
                    if (filtered.isEmpty)
                      const SizedBox(
                        height: 360,
                        child: DesignEmptyState(
                          icon: Icons.search_off,
                          title: 'Tidak ada sesi ditemukan',
                          message:
                              'Ubah kata pencarian atau filter untuk melihat sesi lainnya.',
                        ),
                      )
                    else if (isExpanded)
                      _buildTable(visible)
                    else
                      ...visible.map(_buildRentalCard),
                    if (filtered.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.s3),
                      _buildPagination(filtered.length, pageCount, page),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters(bool isExpanded) {
    final searchField = SizedBox(
      width: 320,
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() => _page = 0),
        decoration: const InputDecoration(
          hintText: 'Cari nama, nomor, atau ID sesi',
          prefixIcon: Icon(Icons.search),
        ),
      ),
    );
    final todayChip = FilterChip(
      label: const Text('Hari ini'),
      selected: _todayOnly,
      onSelected: (value) => setState(() {
        _todayOnly = value;
        _page = 0;
      }),
    );
    final lockerDropdown = SizedBox(
      width: isExpanded ? 180 : 160,
      child: DropdownButtonFormField<String>(
        key: ValueKey(_effectiveLockerFilter),
        initialValue: _effectiveLockerFilter,
        isExpanded: true,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(
            horizontal: AppSpace.s3,
            vertical: AppSpace.s2,
          ),
        ),
        items: _lockerOptions
            .map(
              (locker) => DropdownMenuItem(
                value: locker,
                child: Text(locker, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) {
            setState(() {
              _lockerFilter = value;
              _page = 0;
            });
          }
        },
      ),
    );
    final statusDropdown = SizedBox(
      width: isExpanded ? 180 : 160,
      child: DropdownButtonFormField<_RentalStatusFilter>(
        initialValue: _statusFilter,
        isExpanded: true,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(
            horizontal: AppSpace.s3,
            vertical: AppSpace.s2,
          ),
        ),
        items: const [
          DropdownMenuItem(
            value: _RentalStatusFilter.all,
            child: Text('Semua status'),
          ),
          DropdownMenuItem(
            value: _RentalStatusFilter.active,
            child: Text('Berjalan'),
          ),
          DropdownMenuItem(
            value: _RentalStatusFilter.completed,
            child: Text('Selesai'),
          ),
        ],
        onChanged: (value) {
          if (value != null) {
            setState(() {
              _statusFilter = value;
              _page = 0;
            });
          }
        },
      ),
    );
    final copyButton = OutlinedButton.icon(
      onPressed: _exportCsv,
      icon: const Icon(Icons.download_outlined),
      label: const Text('Ekspor CSV'),
    );

    if (isExpanded) {
      return Wrap(
        spacing: AppSpace.s2,
        runSpacing: AppSpace.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          searchField,
          todayChip,
          lockerDropdown,
          statusDropdown,
          copyButton,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: double.infinity,
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() => _page = 0),
            decoration: const InputDecoration(
              hintText: 'Cari nama, nomor, atau ID sesi',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s2),
        Wrap(
          spacing: AppSpace.s2,
          runSpacing: AppSpace.s2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [todayChip, lockerDropdown, statusDropdown, copyButton],
        ),
      ],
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
            'Menampilkan $first–$last dari $total sesi',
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

  Widget _buildRentalCard(RentalRecord rental) {
    final status = _statusLabel(rental);
    final active = rental.endedAt == null;
    final style = _statusStyle(rental);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '#${rental.rentalId}',
                    style: AppType.bodyStrong.copyWith(
                      color: AppColors.brandPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DesignStatusBadge(label: status, style: style),
              ],
            ),
            const SizedBox(height: AppSpace.s2),
            Text(
              '${rental.lockerId} · ${rental.nama}',
              style: AppType.bodyStrong,
            ),
            const SizedBox(height: AppSpace.s1),
            Text(
              rental.noHp,
              style: AppType.caption.copyWith(
                color: AppColors.neutralTextMuted,
              ),
            ),
            const SizedBox(height: AppSpace.s2),
            Text(
              active
                  ? '${_formatDateTime(rental.startedAt)} · sekarang · ${_displayDuration(rental)}'
                  : '${_formatDateTime(rental.startedAt)} – ${_formatDateTime(rental.endedAt!)} · ${rental.displayDuration}',
              style: AppType.caption.copyWith(color: AppColors.neutralTextBody),
            ),
          ],
        ),
      ),
    );
  }

  String _displayDuration(RentalRecord rental) {
    final duration =
        rental.duration ?? DateTime.now().difference(rental.startedAt);
    return formatDuration(duration);
  }

  Widget _buildTable(List<RentalRecord> rentals) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: const WidgetStatePropertyAll(
            AppColors.neutralSurfaceMuted,
          ),
          columns: const [
            DataColumn(label: Text('ID Sesi')),
            DataColumn(label: Text('Locker')),
            DataColumn(label: Text('Penyewa')),
            DataColumn(label: Text('Telepon')),
            DataColumn(label: Text('Mulai')),
            DataColumn(label: Text('Selesai')),
            DataColumn(label: Text('Durasi')),
            DataColumn(label: Text('Status')),
          ],
          rows: rentals.map((rental) {
            final active = rental.endedAt == null;
            final status = _statusLabel(rental);
            final style = _statusStyle(rental);
            return DataRow(
              cells: [
                DataCell(
                  Text(
                    rental.rentalId,
                    style: const TextStyle(color: AppColors.brandPrimary),
                  ),
                ),
                DataCell(Text(rental.lockerId)),
                DataCell(Text(rental.nama)),
                DataCell(Text(rental.noHp)),
                DataCell(Text(_formatDateTime(rental.startedAt))),
                DataCell(
                  Text(
                    rental.endedAt == null
                        ? 'Sekarang'
                        : _formatDateTime(rental.endedAt!),
                  ),
                ),
                DataCell(
                  Text(
                    active ? _displayDuration(rental) : rental.displayDuration,
                  ),
                ),
                DataCell(DesignStatusBadge(label: status, style: style)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}
