import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/widgets.dart';

class PatientTimelineEntry {
  const PatientTimelineEntry({
    required this.occurredAt,
    required this.kind,
    required this.title,
    required this.description,
    required this.icon,
    this.status,
  });

  final DateTime occurredAt;
  final String kind;
  final String title;
  final String description;
  final IconData icon;
  final String? status;

  bool get isUpcoming {
    final normalizedStatus = status?.toUpperCase();
    if (normalizedStatus == 'COMPLETED' || normalizedStatus == 'CANCELLED') {
      return false;
    }
    return occurredAt.isAfter(DateTime.now());
  }
}

List<PatientTimelineEntry> buildPatientTimeline({
  dynamic appointments,
  dynamic followUps,
  dynamic consultations,
  dynamic prescriptions,
  dynamic reports,
  dynamic vitals,
  dynamic conditionStatements,
}) {
  final entries = <PatientTimelineEntry>[];

  void add(
    dynamic value, {
    required String kind,
    required String fallbackTitle,
    required IconData icon,
    required List<String> dateFields,
    required List<String> detailFields,
  }) {
    if (value is! Map) return;
    final date = _firstDate(value, dateFields);
    if (date == null) return;
    final status = _string(value['display_status'] ?? value['status']);
    final description = _details(value, detailFields);
    entries.add(PatientTimelineEntry(
      occurredAt: date,
      kind: kind,
      title: _string(
              value['reason'] ?? value['diagnosis'] ?? value['file_name']) ??
          fallbackTitle,
      description: description,
      icon: icon,
      status: status,
    ));
  }

  void addAll(
    dynamic values, {
    required String kind,
    required String fallbackTitle,
    required IconData icon,
    required List<String> dateFields,
    required List<String> detailFields,
  }) {
    if (values is! List) return;
    for (final value in values) {
      add(
        value,
        kind: kind,
        fallbackTitle: fallbackTitle,
        icon: icon,
        dateFields: dateFields,
        detailFields: detailFields,
      );
    }
  }

  addAll(
    appointments,
    kind: 'Appointment',
    fallbackTitle: 'Appointment',
    icon: Icons.calendar_month_outlined,
    dateFields: const ['scheduled_at'],
    detailFields: const ['status', 'doctor', 'facility_name'],
  );
  addAll(
    followUps,
    kind: 'Follow-up',
    fallbackTitle: 'Follow-up',
    icon: Icons.event_available_outlined,
    dateFields: const ['due_at'],
    detailFields: const [
      'display_status',
      'instructions',
      'coordination_status',
      'doctor_name',
    ],
  );
  addAll(
    consultations,
    kind: 'Consultation',
    fallbackTitle: 'Consultation',
    icon: Icons.medical_services_outlined,
    dateFields: const ['finalized_at', 'created_at'],
    detailFields: const ['treatment_plan', 'notes', 'doctor_name'],
  );
  addAll(
    prescriptions,
    kind: 'Prescription',
    fallbackTitle: 'Prescription',
    icon: Icons.medication_outlined,
    dateFields: const ['finalized_at', 'issued_at'],
    detailFields: const ['doctor', 'status', 'items'],
  );
  addAll(
    reports,
    kind: 'Report',
    fallbackTitle: 'Medical report',
    icon: Icons.description_outlined,
    dateFields: const ['created_at'],
    detailFields: const ['report_type', 'content_type'],
  );
  addAll(
    vitals,
    kind: 'Health record',
    fallbackTitle: 'Vitals recorded',
    icon: Icons.monitor_heart_outlined,
    dateFields: const ['recorded_at', 'created_at'],
    detailFields: const [
      'temperature_c',
      'pulse_rate',
      'systolic_bp',
      'diastolic_bp',
      'respiratory_rate',
      'blood_pressure',
      'heart_rate',
      'temperature',
      'weight',
      'height',
      'oxygen_saturation',
    ],
  );
  addAll(
    conditionStatements,
    kind: 'Patient update',
    fallbackTitle: 'Patient-described condition',
    icon: Icons.record_voice_over_outlined,
    dateFields: const ['recorded_at', 'created_at', 'updated_at'],
    detailFields: const [
      'text',
      'original_text',
      'transcript',
      'translated_text',
      'english_translation',
    ],
  );

  entries.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  return entries;
}

class PatientTimeline extends StatelessWidget {
  const PatientTimeline({
    required this.entries,
    super.key,
    this.translate,
  });

  final List<PatientTimelineEntry> entries;
  final String Function(String value)? translate;

  String _text(String value) => translate?.call(value) ?? value;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return EmptyState(
        icon: Icons.timeline_rounded,
        title: _text('No timeline events yet'),
        message: _text(
          'Appointments, follow-ups and health updates will appear here when available.',
        ),
      );
    }

    final localizations = MaterialLocalizations.of(context);
    final upcoming = entries.where((entry) => entry.isUpcoming).toList();
    final history = entries.where((entry) => !entry.isUpcoming).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (upcoming.isNotEmpty) ...[
          Text(
            _text('Upcoming care'),
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < upcoming.length; index++)
            _TimelineRow(
              entry: upcoming[index],
              dateLabel:
                  localizations.formatMediumDate(upcoming[index].occurredAt),
              timeLabel: localizations.formatTimeOfDay(
                TimeOfDay.fromDateTime(upcoming[index].occurredAt),
              ),
              isLast: index == upcoming.length - 1,
              translate: _text,
            ),
          if (history.isNotEmpty) const SizedBox(height: 10),
        ],
        if (history.isNotEmpty) ...[
          Text(
            _text('Health history'),
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < history.length; index++)
            _TimelineRow(
              entry: history[index],
              dateLabel:
                  localizations.formatMediumDate(history[index].occurredAt),
              timeLabel: localizations.formatTimeOfDay(
                TimeOfDay.fromDateTime(history[index].occurredAt),
              ),
              isLast: index == history.length - 1,
              translate: _text,
            ),
        ],
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.entry,
    required this.dateLabel,
    required this.timeLabel,
    required this.isLast,
    required this.translate,
  });

  final PatientTimelineEntry entry;
  final String dateLabel;
  final String timeLabel;
  final bool isLast;
  final String Function(String value) translate;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 42,
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child:
                        Icon(entry.icon, size: 18, color: AppColors.tealDark),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        color: AppColors.border,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            Text(
                              translate(entry.kind).toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                            StatusPill(translate(
                              entry.status?.isNotEmpty == true
                                  ? entry.status!.replaceAll('_', ' ')
                                  : entry.isUpcoming
                                      ? 'Upcoming'
                                      : 'Past',
                            )),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          entry.title,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (entry.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            entry.description,
                            style: const TextStyle(
                              color: AppColors.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          '$dateLabel · $timeLabel',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

DateTime? _firstDate(Map<dynamic, dynamic> value, List<String> fields) {
  for (final field in fields) {
    final raw = value[field]?.toString();
    if (raw == null) continue;
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed;
  }
  return null;
}

String? _string(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

String _details(Map<dynamic, dynamic> value, List<String> fields) {
  final parts = <String>[];
  for (final field in fields) {
    final raw = value[field];
    if (raw == null) continue;
    if (raw is Map) {
      final name = _string(raw['full_name']);
      if (name != null) parts.add(name);
      continue;
    }
    if (raw is List && field == 'items') {
      parts.add(raw
          .map((item) {
            if (item is! Map) return '';
            return _string(item['medicine_name']) ?? '';
          })
          .where((item) => item.isNotEmpty)
          .join(', '));
      continue;
    }
    final text = _string(raw);
    if (text == null) continue;
    parts.add('${_label(field)}: $text');
  }
  return parts.join(' · ');
}

String _label(String value) => value
    .split('_')
    .map((part) =>
        part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');
