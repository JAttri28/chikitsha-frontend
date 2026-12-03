import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/features/home/patient_timeline.dart';

void main() {
  test('builds a newest-first timeline from dated API records only', () {
    final now = DateTime.now();
    final entries = buildPatientTimeline(
      appointments: [
        {
          'id': 'private-appointment-id',
          'reason': 'Check-up',
          'scheduled_at': now.add(const Duration(days: 3)).toIso8601String(),
          'status': 'SCHEDULED',
        },
      ],
      followUps: [
        {
          'id': 'private-follow-up-id',
          'reason': 'Review',
          'due_at': now.subtract(const Duration(days: 2)).toIso8601String(),
          'display_status': 'OVERDUE',
        },
        {'reason': 'Undated record'},
      ],
    );

    expect(entries, hasLength(2));
    expect(entries.first.title, 'Check-up');
    expect(entries.last.kind, 'Follow-up');
    expect(entries.last.status, 'OVERDUE');
    expect(entries.map((entry) => entry.description).join(),
        isNot(contains('private')));
  });

  testWidgets('separates upcoming care from history', (tester) async {
    final entries = buildPatientTimeline(
      appointments: [
        {
          'reason': 'Upcoming visit',
          'scheduled_at':
              DateTime.now().add(const Duration(days: 2)).toIso8601String(),
          'status': 'SCHEDULED',
        },
      ],
      followUps: [
        {
          'reason': 'Previous check-in',
          'due_at': DateTime.now()
              .subtract(const Duration(days: 2))
              .toIso8601String(),
          'display_status': 'COMPLETED',
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PatientTimeline(entries: entries)),
      ),
    );

    expect(find.text('Upcoming care'), findsOneWidget);
    expect(find.text('Health history'), findsOneWidget);
    expect(find.text('Upcoming visit'), findsOneWidget);
    expect(find.text('Previous check-in'), findsOneWidget);
  });
}
