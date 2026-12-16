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
  final Future<void> Function() onRefresh;
  final Future<OperatingHoursSchedule> Function(OperatingHoursSchedule schedule)
  onSave;
  final bool loading;
  final String? error;

  @override
  State<AdminOperatingHoursScreen> createState() =>
      _AdminOperatingHoursScreenState();
}

class _AdminOperatingHoursScreenState extends State<AdminOperatingHoursScreen> {
  String? _selectedLockerId;
  OperatingHoursSchedule? _draft;
  bool _saving = false;
  String? _saveError;

  OperatingHoursSchedule? get _selectedSchedule {
    if (widget.schedules.isEmpty) return null;
    final selectedId = _selectedLockerId ?? widget.schedules.first.lockerId;
    return widget.schedules.firstWhere(
      (schedule) => schedule.lockerId == selectedId,
      orElse: () => widget.schedules.first,
    );
  }

  void _select(OperatingHoursSchedule schedule) {
    setState(() {
      _selectedLockerId = schedule.lockerId;
      _draft = schedule.copyWith(rules: [...schedule.rules]);
      _saveError = null;
    });
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || _saving) return;

    setState(() {
      _saving = true;
      _saveError = null;
    });

    try {
      await widget.onSave(draft);
      if (!mounted) return;
      setState(() {
        _draft = null;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jam operasional berhasil disimpan')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = error.statusCode == 400
            ? error.message
            : 'Jam operasional gagal disimpan. '
                  'Periksa koneksi, lalu coba lagi.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError =
            'Jam operasional gagal disimpan. Periksa koneksi, lalu coba lagi.';
      });
    }
  }

  void _updateDraft(OperatingHoursSchedule Function() update) {
    setState(() {
      _draft = update();
      _saveError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Jam Operasional'),
            Text(
              'Pengaturan per locker',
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
        child: widget.loading && widget.schedules.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : widget.error != null && widget.schedules.isEmpty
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
                  if (constraints.maxWidth >= 900) {
                    return _buildWideLayout();
                  }
                  return _buildCompactLayout();
                },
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
        ...widget.schedules.map(_buildScheduleCard),
      ],
    );
  }

  Widget _buildScheduleCard(OperatingHoursSchedule schedule) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.s2),
      child: ListTile(
        onTap: () => _openEditor(schedule),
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
          schedule.mode == OperatingHoursMode.twentyFourSeven
              ? '24 jam'
              : 'Jam khusus',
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
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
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
                    const SizedBox(height: AppSpace.s3),
                    Expanded(
                      child: SingleChildScrollView(
                        child: _buildEditor(setSheetState),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s3),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                    ),
                  ],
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
                children: widget.schedules.map(_buildScheduleCard).toList(),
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
                          const SizedBox(height: AppSpace.s3),
                          Expanded(
                            child: SingleChildScrollView(
                              child: _buildEditor(setState),
                            ),
                          ),
                          const SizedBox(height: AppSpace.s3),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FilledButton(
                              onPressed: _saving ? null : _save,
                              child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditor(StateSetter setStateCallback) {
    final schedule = _draft ?? _selectedSchedule;
    if (schedule == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            _updateDraft(() => schedule.copyWith(mode: selection.first));
            setStateCallback(() {});
          },
        ),
        const SizedBox(height: AppSpace.s4),
        if (schedule.mode == OperatingHoursMode.twentyFourSeven)
          const Card(
            color: AppColors.successTint,
            child: ListTile(
              leading: Icon(Icons.all_inclusive, color: AppColors.successText),
              title: Text('Layanan aktif sepanjang hari'),
              subtitle: Text('Semua hari menggunakan jam operasional 24 jam.'),
            ),
          )
        else
          ...schedule.rules.map(
            (rule) => _buildRuleEditor(schedule, rule, setStateCallback),
          ),
        if (_saveError != null) ...[
          const SizedBox(height: AppSpace.s3),
          Text(
            _saveError!,
            style: AppType.bodySm.copyWith(color: AppColors.dangerText),
          ),
        ],
      ],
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
      initialTime: TimeOfDay(
        hour: initialMinute ~/ 60,
        minute: initialMinute % 60,
      ),
    );
    if (picked == null) return;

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
