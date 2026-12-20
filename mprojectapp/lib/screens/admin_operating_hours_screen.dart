import 'package:flutter/material.dart';

import '../models/operating_hours_schedule.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/design_system_widgets.dart';

const _dayNames = [
  'Minggu',
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
];

class AdminOperatingHoursScreen extends StatefulWidget {
  const AdminOperatingHoursScreen({
    required this.schedules,
    required this.onRefresh,
    required this.onSave,
    this.loading = false,
    this.error,
    super.key,
  });

  final List<OperatingHoursSchedule> schedules;
  final Future<List<OperatingHoursSchedule>?> Function() onRefresh;
  final Future<OperatingHoursSchedule> Function(OperatingHoursSchedule schedule)
  onSave;
  final bool loading;
  final String? error;

  @override
  State<AdminOperatingHoursScreen> createState() =>
      AdminOperatingHoursScreenState();
}

class AdminOperatingHoursScreenState extends State<AdminOperatingHoursScreen> {
  late List<OperatingHoursSchedule> _schedules;
  String? _selectedLockerId;
  final _drafts = <String, OperatingHoursSchedule>{};
  OperatingHoursSchedule? get _draft => _drafts[_selectedSchedule?.lockerId];
  bool _saving = false;
  bool _refreshing = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _schedules = widget.schedules;
  }

  @override
  void didUpdateWidget(covariant AdminOperatingHoursScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.schedules, widget.schedules)) {
      _schedules = widget.schedules;
    }
  }

  OperatingHoursSchedule? get _selectedSchedule {
    if (_schedules.isEmpty) return null;
    final selectedId = _selectedLockerId ?? _schedules.first.lockerId;
    return _schedules.firstWhere(
      (schedule) => schedule.lockerId == selectedId,
      orElse: () => _schedules.first,
    );
  }

  void _select(OperatingHoursSchedule schedule) {
    setState(() {
      _selectedLockerId = schedule.lockerId;

      _saveError = null;
    });
  }

  Future<bool> confirmLeaving() async {
    if (_saving) return false;
    if (_drafts.isEmpty) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Buang perubahan jadwal?'),
            content: Text(
              'Perubahan untuk ${_drafts.keys.join(', ')} belum disimpan. Jadwal lama akan tetap berlaku.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Lanjut edit'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Buang perubahan'),
              ),
            ],
          ),
        ) ??
        false;
  }

  String? _validation(OperatingHoursSchedule? schedule) {
    if (schedule == null || schedule.mode != OperatingHoursMode.custom) {
      return null;
    }
    for (final rule in schedule.rules.where((r) => r.enabled)) {
      final day = _dayNames[rule.dayOfWeek];
      if (rule.crossesMidnight) {
        if (rule.closeMinute >= rule.openMinute) {
          return '$day melewati tengah malam. Pilih jam tutup lebih awal dari jam buka.';
        }
        final next = (rule.dayOfWeek + 1) % 7;
        if (schedule.rules.any(
          (r) =>
              r.dayOfWeek == next &&
              r.enabled &&
              r.openMinute < rule.closeMinute,
        )) {
          return 'Jadwal $day bertumpuk dengan ${_dayNames[next]}. Sesuaikan jam tutup.';
        }
      } else if (rule.closeMinute <= rule.openMinute) {
        return '$day harus tutup setelah jam buka. Jika tutup besok, centang opsi tengah malam.';
      }
    }
    return null;
  }

  Future<void> _refresh() async {
    if (_refreshing || _saving) return;
    setState(() => _refreshing = true);
    try {
      final schedules = await widget.onRefresh();
      if (!mounted) return;
      if (schedules == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Jadwal tidak dapat diperbarui. Periksa koneksi, lalu coba lagi.',
            ),
          ),
        );
        return;
      }
      setState(() {
        _schedules = schedules;
        _saveError = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jadwal tidak dapat diperbarui. Periksa koneksi, lalu coba lagi.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _save({
    required bool closeEditorOnSave,
    required StateSetter updateEditor,
  }) async {
    final draft = _draft;
    if (draft == null || _saving) return;

    setState(() {
      _saving = true;
      _saveError = null;
    });
    updateEditor(() {});

    try {
      final updated = await widget.onSave(draft);
      if (!mounted) return;
      setState(() {
        _schedules = _schedules
            .map((item) => item.lockerId == updated.lockerId ? updated : item)
            .toList();
        _drafts.remove(updated.lockerId);
        _saving = false;
      });
      updateEditor(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jam operasional berhasil disimpan')),
      );
      if (closeEditorOnSave) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = error.statusCode == 400
            ? error.message
            : 'Jam operasional gagal disimpan. '
                  'Periksa koneksi, lalu coba lagi.';
      });
      updateEditor(() {});
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError =
            'Jam operasional gagal disimpan. Periksa koneksi, lalu coba lagi.';
      });
      updateEditor(() {});
    }
  }

  void _updateDraft(OperatingHoursSchedule Function() update) {
    setState(() {
      final updated = update();
      _drafts[updated.lockerId] = updated;
      _saveError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving && _drafts.isEmpty,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && await confirmLeaving() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jam Operasional'),
              Text(
                'Per locker · WIB',
                style: AppType.caption.copyWith(
                  color: AppColors.neutralTextMuted,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              onPressed: _refreshing || _saving ? null : _refresh,
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang',
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: (widget.loading || _refreshing) && _schedules.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : widget.error != null && _schedules.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 100),
                    DesignEmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Data tidak dapat dimuat',
                      message: widget.error!,
                    ),
                  ],
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    if (screenClassOf(MediaQuery.sizeOf(context).width) ==
                            ScreenClass.expanded &&
                        constraints.maxWidth >= 760) {
                      return _buildWideLayout();
                    }
                    return _buildCompactLayout();
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildCompactLayout() {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.s4),
      children: [
        Text(
          'Pilih locker untuk mengatur jadwal.',
          style: AppType.bodySm.copyWith(color: AppColors.neutralTextBody),
        ),
        const SizedBox(height: AppSpace.s3),
        ..._schedules.map(_buildScheduleCard),
      ],
    );
  }

  Widget _buildScheduleCard(
    OperatingHoursSchedule schedule, {
    bool wide = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s2),
      child: ListTile(
        selected: wide && schedule.lockerId == _selectedSchedule?.lockerId,
        selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
        onTap: _saving
            ? null
            : () => wide ? _select(schedule) : _openEditor(schedule),
        leading: CircleAvatar(
          backgroundColor: schedule.isOpen
              ? AppColors.successContainer
              : AppColors.warningContainer,
          foregroundColor: schedule.isOpen
              ? AppColors.successText
              : AppColors.warningText,
          child: Text(schedule.lockerId.replaceAll(RegExp(r'[^0-9]'), '')),
        ),
        title: Text(schedule.lockerId, style: AppType.bodyStrong),
        subtitle: Text(
          _drafts.containsKey(schedule.lockerId)
              ? 'Belum disimpan'
              : '${schedule.mode == OperatingHoursMode.twentyFourSeven ? '24 jam' : 'Jam khusus'}'
                    ' · ${schedule.isOpen ? 'Buka sekarang' : 'Tutup sekarang'}',
          style: AppType.caption,
        ),
        trailing: DesignStatusBadge(
          label: schedule.isOpen ? 'Buka' : 'Tutup',
          style: schedule.isOpen ? AppStatus.success : AppStatus.warning,
        ),
      ),
    );
  }

  Future<void> _openEditor(OperatingHoursSchedule schedule) async {
    _select(schedule);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          return PopScope(
            canPop: !_saving,
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: AppSpace.s4,
                  right: AppSpace.s4,
                  top: AppSpace.s4,
                  bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s4,
                ),
                child: SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.88,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Jam operasional ${schedule.lockerId}',
                        style: AppType.title,
                      ),
                      const SizedBox(height: AppSpace.s2),
                      Expanded(
                        child: SingleChildScrollView(
                          child: _buildEditor(setSheetState),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s3),
                      _actions(setSheetState, mobile: true),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWideLayout() {
    final selected = _selectedSchedule;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 320,
            child: Card(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(AppSpace.s2),
                children: _schedules
                    .map((item) => _buildScheduleCard(item, wide: true))
                    .toList(),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s4),
          Expanded(
            child: Card(
              child: selected == null
                  ? const DesignEmptyState(
                      icon: Icons.schedule_outlined,
                      title: 'Pilih locker',
                      message: 'Pilih locker untuk mengatur jam operasional.',
                    )
                  : Padding(
                      padding: const EdgeInsets.all(AppSpace.s5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Jam operasional ${selected.lockerId}',
                            style: AppType.title,
                          ),
                          const SizedBox(height: AppSpace.s2),
                          const Text(
                            'Jadwal membatasi penyewaan baru di luar jam layanan. '
                            'Penyewa yang masih memiliki barang tetap dapat '
                            'mengakhiri sewa. Perangkat membaca jadwal terbaru '
                            'saat sinkronisasi.',
                          ),
                          const SizedBox(height: AppSpace.s3),
                          Expanded(
                            child: SingleChildScrollView(
                              child: _buildEditor(setState),
                            ),
                          ),
                          const SizedBox(height: AppSpace.s3),
                          _actions(setState, mobile: false),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions(StateSetter redraw, {required bool mobile}) {
    final draft = _draft;
    final error = _validation(draft) ?? _saveError;
    final custom = draft?.mode == OperatingHoursMode.custom;
    final days = draft?.rules.where((rule) => rule.enabled).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: AppType.bodySm.copyWith(color: AppColors.dangerText),
            ),
          )
        else if (draft != null)
          Text(
            custom
                ? 'Belum disimpan · Jam khusus · $days hari aktif · WIB'
                : 'Belum disimpan · 24 jam setiap hari',
            style: AppType.caption,
          )
        else
          const Text(
            'Ubah jadwal untuk mengaktifkan Simpan.',
            style: AppType.caption,
          ),
        Row(
          children: [
            TextButton(
              onPressed: _saving || (!mobile && draft == null)
                  ? null
                  : () {
                      setState(() {
                        _drafts.remove(_selectedSchedule?.lockerId);
                        _saveError = null;
                      });
                      if (mobile) Navigator.of(context).pop();
                    },
              child: Text(draft == null && mobile ? 'Tutup' : 'Batal'),
            ),
            const SizedBox(width: AppSpace.s2),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: Size(
                    0,
                    mobile ? AppSize.buttonLg : AppSize.buttonMd,
                  ),
                ),
                onPressed:
                    _saving || draft == null || _validation(draft) != null
                    ? null
                    : () => _save(
                        closeEditorOnSave: mobile,
                        updateEditor: redraw,
                      ),
                child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEditor(StateSetter setStateCallback) {
    final schedule = _draft ?? _selectedSchedule;
    if (schedule == null) return const SizedBox.shrink();

    return AbsorbPointer(
      absorbing: _saving,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Waktu Indonesia Barat (WIB)', style: AppType.bodyStrong),
          if (screenClassOf(MediaQuery.sizeOf(context).width) !=
              ScreenClass.expanded)
            const Text(
              'Jadwal membatasi sewa baru. Penyewa tetap bisa mengakhiri sewa. Perangkat mengikuti jadwal setelah sinkronisasi.',
            ),
          const SizedBox(height: AppSpace.s2),
          SegmentedButton<OperatingHoursMode>(
            segments: const [
              ButtonSegment(
                value: OperatingHoursMode.twentyFourSeven,
                label: Text('24 jam'),
              ),
              ButtonSegment(
                value: OperatingHoursMode.custom,
                label: Text('Jam khusus'),
              ),
            ],
            selected: {schedule.mode},
            onSelectionChanged: (selection) {
              final mode = selection.first;
              // The 24/7 API uses 1440, outside the custom editor's range.
              _updateDraft(
                () => schedule.copyWith(
                  mode: mode,
                  rules: mode == OperatingHoursMode.custom
                      ? [
                          for (final rule in schedule.rules)
                            if (rule.closeMinute == 1440)
                              rule.copyWith(openMinute: 480, closeMinute: 1020)
                            else
                              rule,
                        ]
                      : schedule.rules,
                ),
              );
              setStateCallback(() {});
            },
          ),
          const SizedBox(height: AppSpace.s4),
          if (schedule.mode == OperatingHoursMode.twentyFourSeven)
            const Card(
              color: AppColors.successTint,
              child: ListTile(
                leading: Icon(
                  Icons.all_inclusive,
                  color: AppColors.successText,
                ),
                title: Text('Layanan aktif sepanjang hari'),
                subtitle: Text(
                  'Semua hari menggunakan jam operasional 24 jam.',
                ),
              ),
            )
          else
            ...schedule.rules.map(
              (rule) => _buildRuleEditor(schedule, rule, setStateCallback),
            ),
        ],
      ),
    );
  }

  Widget _buildRuleEditor(
    OperatingHoursSchedule schedule,
    OperatingHoursRule rule,
    StateSetter setStateCallback,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _dayNames[rule.dayOfWeek],
                    style: AppType.bodyStrong,
                  ),
                ),
                if (rule.enabled)
                  IconButton(
                    tooltip:
                        'Salin jam ${_dayNames[rule.dayOfWeek]} ke hari aktif lain',
                    icon: const Icon(Icons.copy_outlined),
                    onPressed: () async {
                      final targets = schedule.rules
                          .where(
                            (r) => r.enabled && r.dayOfWeek != rule.dayOfWeek,
                          )
                          .toList();
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Salin jam operasional?'),
                          content: Text(
                            targets.isEmpty
                                ? 'Aktifkan hari tujuan terlebih dahulu.'
                                : '${_formatMinute(rule.openMinute)}–${_formatMinute(rule.closeMinute)}${rule.crossesMidnight ? " (hari berikutnya)" : ""} WIB akan menggantikan jam ${targets.map((r) => _dayNames[r.dayOfWeek]).join(", ")}. Hari nonaktif tetap tutup.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Batal'),
                            ),
                            if (targets.isNotEmpty)
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Salin'),
                              ),
                          ],
                        ),
                      );
                      if (ok != true || !mounted) return;
                      _updateDraft(
                        () => schedule.copyWith(
                          rules: [
                            for (final r in schedule.rules)
                              if (r.enabled)
                                r.copyWith(
                                  openMinute: rule.openMinute,
                                  closeMinute: rule.closeMinute,
                                  crossesMidnight: rule.crossesMidnight,
                                )
                              else
                                r,
                          ],
                        ),
                      );
                      setStateCallback(() {});
                    },
                  ),
                Switch(
                  value: rule.enabled,
                  onChanged: (value) {
                    _replaceRule(
                      schedule,
                      rule.copyWith(enabled: value),
                      setStateCallback,
                    );
                  },
                ),
              ],
            ),
            if (rule.enabled) ...[
              const SizedBox(height: AppSpace.s2),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickTime(
                        schedule,
                        rule,
                        isOpen: true,
                        setStateCallback: setStateCallback,
                      ),
                      child: Text(_formatMinute(rule.openMinute)),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpace.s2),
                    child: Text('sampai'),
                  ),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickTime(
                        schedule,
                        rule,
                        isOpen: false,
                        setStateCallback: setStateCallback,
                      ),
                      child: Text(_formatMinute(rule.closeMinute)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s2),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Beroperasi melewati tengah malam'),
                value: rule.crossesMidnight,
                onChanged: (value) {
                  _replaceRule(
                    schedule,
                    rule.copyWith(crossesMidnight: value ?? false),
                    setStateCallback,
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickTime(
    OperatingHoursSchedule schedule,
    OperatingHoursRule rule, {
    required bool isOpen,
    required StateSetter setStateCallback,
  }) async {
    final initialMinute = isOpen ? rule.openMinute : rule.closeMinute;
    final picked = await showTimePicker(
      context: context,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
      initialTime: TimeOfDay(
        hour: (initialMinute ~/ 60) % 24,
        minute: initialMinute % 60,
      ),
    );
    if (!mounted || picked == null) return;

    final minute = picked.hour * 60 + picked.minute;
    _replaceRule(
      schedule,
      isOpen
          ? rule.copyWith(openMinute: minute)
          : rule.copyWith(closeMinute: minute),
      setStateCallback,
    );
  }

  void _replaceRule(
    OperatingHoursSchedule schedule,
    OperatingHoursRule rule,
    StateSetter setStateCallback,
  ) {
    final rules = schedule.rules
        .map((item) => item.dayOfWeek == rule.dayOfWeek ? rule : item)
        .toList();
    _updateDraft(() => schedule.copyWith(rules: rules));
    setStateCallback(() {});
  }

  String _formatMinute(int minute) {
    final hour = (minute ~/ 60).toString().padLeft(2, '0');
    final value = (minute % 60).toString().padLeft(2, '0');
    return '$hour:$value';
  }
}
