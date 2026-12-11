enum OperatingHoursMode { twentyFourSeven, custom }

class OperatingHoursRule {
  const OperatingHoursRule({
    required this.dayOfWeek,
    required this.enabled,
    required this.openMinute,
    required this.closeMinute,
    required this.crossesMidnight,
  });

  final int dayOfWeek;
  final bool enabled;
  final int openMinute;
  final int closeMinute;
  final bool crossesMidnight;

  OperatingHoursRule copyWith({
    bool? enabled,
    int? openMinute,
    int? closeMinute,
    bool? crossesMidnight,
  }) {
    return OperatingHoursRule(
      dayOfWeek: dayOfWeek,
      enabled: enabled ?? this.enabled,
      openMinute: openMinute ?? this.openMinute,
      closeMinute: closeMinute ?? this.closeMinute,
      crossesMidnight: crossesMidnight ?? this.crossesMidnight,
    );
  }

  factory OperatingHoursRule.fromJson(Map<String, dynamic> json) {
    return OperatingHoursRule(
      dayOfWeek: json['dayOfWeek'] as int,
      enabled: json['enabled'] as bool,
      openMinute: json['openMinute'] as int,
      closeMinute: json['closeMinute'] as int,
      crossesMidnight: json['crossesMidnight'] as bool,
    );
  }

  Map<String, dynamic> toJson() => {
    'dayOfWeek': dayOfWeek,
    'enabled': enabled,
    'openMinute': openMinute,
    'closeMinute': closeMinute,
    'crossesMidnight': crossesMidnight,
  };
}

class OperatingHoursSchedule {
  const OperatingHoursSchedule({
    required this.lockerId,
    required this.mode,
    required this.rules,
    required this.operatingMode,
    required this.nextOpenAt,
    this.controllerId,
    this.lockerIndex,
  });

  final String lockerId;
  final OperatingHoursMode mode;
  final List<OperatingHoursRule> rules;
  final String operatingMode;
  final DateTime? nextOpenAt;
  final String? controllerId;
  final int? lockerIndex;

  bool get isOpen => operatingMode == 'open';

  OperatingHoursSchedule copyWith({
    OperatingHoursMode? mode,
    List<OperatingHoursRule>? rules,
  }) {
    return OperatingHoursSchedule(
      lockerId: lockerId,
      mode: mode ?? this.mode,
      rules: rules ?? this.rules,
      operatingMode: operatingMode,
      nextOpenAt: nextOpenAt,
      controllerId: controllerId,
      lockerIndex: lockerIndex,
    );
  }

  factory OperatingHoursSchedule.fromJson(Map<String, dynamic> json) {
    final status = json['operating_status'] as Map<String, dynamic>? ?? {};
    final rawRules = (json['rules'] as List<dynamic>? ?? [])
        .map(
          (item) => OperatingHoursRule.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    rawRules.sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));

    return OperatingHoursSchedule(
      lockerId: json['locker_id'] as String,
      mode: json['mode'] == 'custom'
          ? OperatingHoursMode.custom
          : OperatingHoursMode.twentyFourSeven,
      rules: rawRules,
      operatingMode: status['mode'] as String? ?? 'open',
      nextOpenAt: status['next_open_at'] == null
          ? null
          : DateTime.parse(status['next_open_at'] as String),
      controllerId: json['controller_id'] as String?,
      lockerIndex: json['locker_index'] as int?,
    );
  }

  Map<String, dynamic> toJson() => {
    'mode': mode == OperatingHoursMode.custom ? 'custom' : '24_7',
    'rules': rules.map((rule) => rule.toJson()).toList(),
  };
}
