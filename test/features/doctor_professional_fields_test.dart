import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/features/home/doctor_professional_fields.dart';

void main() {
  testWidgets('Other selections accept custom qualification and specialization',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const MaterialApp(home: _DoctorFieldsHarness()));

    await tester.tap(find.byType(DropdownButton<String>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other').last);
    await tester.pumpAndSettle();

    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Community health diploma',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Rural family care',
    );
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(find.text('Community health diploma|Rural family care'),
        findsOneWidget);
  });

  testWidgets('required dropdowns show validation errors', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: _DoctorFieldsHarness()));

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(find.text('Select qualification'), findsOneWidget);
    expect(find.text('Select specialization'), findsOneWidget);
  });

  testWidgets('Hindi labels and existing custom values are retained',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: _DoctorFieldsHarness(
          languageCode: 'hi',
          qualificationValue: 'Community health diploma',
          specializationValue: 'Other',
        ),
      ),
    );

    expect(find.text('योग्यता'), findsOneWidget);
    expect(find.text('विशेषज्ञता'), findsOneWidget);
    expect(find.text('Community health diploma'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
  });
}

class _DoctorFieldsHarness extends StatefulWidget {
  const _DoctorFieldsHarness({
    this.languageCode = 'en',
    this.qualificationValue,
    this.specializationValue,
  });

  final String languageCode;
  final String? qualificationValue;
  final String? specializationValue;

  @override
  State<_DoctorFieldsHarness> createState() => _DoctorFieldsHarnessState();
}

class _DoctorFieldsHarnessState extends State<_DoctorFieldsHarness> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qualificationOtherController;
  late final TextEditingController _specializationOtherController;
  String? _qualification;
  String? _specialization;
  String? _submitted;

  @override
  void initState() {
    super.initState();
    _qualification =
        doctorInitialSelection(widget.qualificationValue, doctorQualifications);
    _specialization = doctorInitialSelection(
      widget.specializationValue,
      doctorSpecializations,
    );
    _qualificationOtherController = TextEditingController(
      text: doctorInitialCustomValue(
        widget.qualificationValue,
        doctorQualifications,
      ),
    );
    _specializationOtherController = TextEditingController(
      text: doctorInitialCustomValue(
        widget.specializationValue,
        doctorSpecializations,
      ),
    );
  }

  @override
  void dispose() {
    _qualificationOtherController.dispose();
    _specializationOtherController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              DoctorProfessionalFields(
                qualification: _qualification,
                specialization: _specialization,
                qualificationOtherController: _qualificationOtherController,
                specializationOtherController: _specializationOtherController,
                languageCode: widget.languageCode,
                onQualificationChanged: (value) =>
                    setState(() => _qualification = value),
                onSpecializationChanged: (value) =>
                    setState(() => _specialization = value),
              ),
              TextButton(
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    setState(() {
                      _submitted = '${_qualificationOtherController.text}|'
                          '${_specializationOtherController.text}';
                    });
                  }
                },
                child: const Text('Submit'),
              ),
              if (_submitted != null) Text(_submitted!),
            ],
          ),
        ),
      );
}
