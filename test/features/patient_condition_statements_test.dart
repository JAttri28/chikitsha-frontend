import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/features/home/patient_condition_statements.dart';

void main() {
  testWidgets('patient section shows saved descriptions and platform guidance',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PatientConditionStatementsSection(
            patientId: 'patient-1',
            isPatient: true,
            statements: [
              {
                'id': 'statement-1',
                'text': 'I have a headache.',
                'source_language': 'en',
                'translations': {'hi': 'मुझे सिरदर्द है'},
              },
            ],
          ),
        ),
      ),
    );

    expect(find.text('Patient-described condition'), findsOneWidget);
    expect(find.text('I have a headache.'), findsOneWidget);
    expect(find.text('Hindi: मुझे सिरदर्द है'), findsOneWidget);
    expect(find.textContaining('Describe by voice'), findsOneWidget);
  });

  testWidgets('care team can open translation actions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PatientConditionStatementsSection(
            patientId: 'patient-1',
            isPatient: false,
            statements: [
              {
                'id': 'statement-1',
                'text': 'I have a headache.',
                'source_language': 'en',
                'translations': {},
              },
            ],
          ),
        ),
      ),
    );

    expect(find.text('I have a headache.'), findsOneWidget);
    expect(find.text('Translate'), findsOneWidget);

    await tester.tap(find.text('Translate'));
    await tester.pumpAndSettle();
    expect(find.text('Translate to English'), findsOneWidget);
    expect(find.text('Translate to Hindi'), findsOneWidget);
    expect(find.text('Translate to Tamil'), findsOneWidget);
  });
}
