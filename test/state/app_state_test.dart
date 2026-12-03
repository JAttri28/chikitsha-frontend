import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/domain/models.dart';
import 'package:swasthya_setu/state/app_state.dart';

void main() {
  group('referral attendance and documentation', () {
    late AppController controller;
    late Referral referral;

    setUp(() {
      controller = AppController();
      referral = controller.state.referrals.first;
    });

    tearDown(() => controller.dispose());

    test('patient-reported attendance does not imply facility confirmation',
        () {
      controller.reportAttendance(referral.id);

      final updated = controller.state.referrals
          .firstWhere((item) => item.id == referral.id);
      expect(updated.attendance, AttendanceStatus.patientReported);
      expect(updated.status, referral.status);
      expect(updated.clinicalSummary, isEmpty);
    });

    test('facility attendance is distinct from doctor documentation', () {
      controller.confirmFacilityAttendance(referral.id);

      final updated = controller.state.referrals
          .firstWhere((item) => item.id == referral.id);
      expect(updated.attendance, AttendanceStatus.facilityConfirmed);
      expect(updated.status, ReferralStatus.attendanceConfirmed);
      expect(updated.clinicalSummary, isEmpty);
    });

    test('doctor update is pending only after consultation is reported', () {
      controller.confirmFacilityAttendance(referral.id);
      controller.markConsultationOccurred(referral.id);

      final updated = controller.state.referrals
          .firstWhere((item) => item.id == referral.id);
      expect(updated.attendance, AttendanceStatus.facilityConfirmed);
      expect(updated.status, ReferralStatus.doctorUpdatePending);
      expect(updated.clinicalSummary, isEmpty);
    });

    test('saving consultation records clinical update and facility attendance',
        () {
      controller.saveConsultation(
        referral.id,
        summary: 'Clinician-entered consultation notes',
        diagnosis: 'Clinician-entered diagnosis',
        prescription: 'Clinician-entered prescription',
        followUpRecommendation: 'Review at next scheduled visit',
      );

      final updated = controller.state.referrals
          .firstWhere((item) => item.id == referral.id);
      expect(updated.attendance, AttendanceStatus.facilityConfirmed);
      expect(updated.status, ReferralStatus.completed);
      expect(updated.clinicalSummary, 'Clinician-entered consultation notes');
      expect(updated.consultationAt, isNotNull);
    });
  });
}
