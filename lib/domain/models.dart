enum UserRole {
  admin,
  asha,
  doctor,
  patient;

  String get label => switch (this) {
        UserRole.admin => 'Administrator',
        UserRole.asha => 'ASHA Worker',
        UserRole.doctor => 'Doctor',
        UserRole.patient => 'Patient',
      };

  String get shortLabel => switch (this) {
        UserRole.admin => 'Admin',
        UserRole.asha => 'ASHA',
        UserRole.doctor => 'Doctor',
        UserRole.patient => 'Patient',
      };
}

enum ReferralStatus {
  created,
  scheduled,
  attendanceConfirmed,
  doctorUpdatePending,
  completed,
  escalated;

  String get label => switch (this) {
        ReferralStatus.created => 'Created',
        ReferralStatus.scheduled => 'Scheduled',
        ReferralStatus.attendanceConfirmed => 'Attendance Confirmed',
        ReferralStatus.doctorUpdatePending => 'Doctor Update Pending',
        ReferralStatus.completed => 'Completed',
        ReferralStatus.escalated => 'Escalated',
      };
}

enum AttendanceStatus { unconfirmed, patientReported, facilityConfirmed }

extension AttendanceStatusLabel on AttendanceStatus {
  String get label => switch (this) {
        AttendanceStatus.unconfirmed => 'Attendance Unconfirmed',
        AttendanceStatus.patientReported => 'Patient-reported attendance',
        AttendanceStatus.facilityConfirmed => 'Facility-confirmed attendance',
      };
}

enum FollowUpStatus { pending, completed }

class AppUser {
  const AppUser({
    required this.name,
    required this.phone,
    required this.role,
    this.patientId,
  });

  final String name;
  final String phone;
  final UserRole role;
  final String? patientId;
}

class Patient {
  const Patient({
    required this.id,
    required this.name,
    required this.age,
    required this.gender,
    required this.phone,
    required this.village,
    this.dateOfBirth,
    this.address = '',
    this.medicalHistory = '',
    this.conditions = const [],
    this.allergies = '',
    this.medications = '',
    this.emergencyContact = '',
    this.reports = const [],
  });

  final String id;
  final String name;
  final int? age;
  final String gender;
  final String phone;
  final String village;
  final DateTime? dateOfBirth;
  final String address;
  final String medicalHistory;
  final List<String> conditions;
  final String allergies;
  final String medications;
  final String emergencyContact;
  final List<String> reports;
}

class Referral {
  const Referral({
    required this.id,
    required this.patientId,
    required this.reason,
    required this.symptoms,
    required this.facility,
    required this.createdAt,
    required this.priority,
    this.appointmentAt,
    this.status = ReferralStatus.created,
    this.attendance = AttendanceStatus.unconfirmed,
    this.clinicalSummary = '',
    this.diagnosis = '',
    this.prescription = '',
    this.followUpRecommendation = '',
    this.consultationAt,
    this.escalationNote = '',
  });

  final String id;
  final String patientId;
  final String reason;
  final String symptoms;
  final String facility;
  final DateTime createdAt;
  final String priority;
  final DateTime? appointmentAt;
  final ReferralStatus status;
  final AttendanceStatus attendance;
  final String clinicalSummary;
  final String diagnosis;
  final String prescription;
  final String followUpRecommendation;
  final DateTime? consultationAt;
  final String escalationNote;

  Referral copyWith({
    DateTime? appointmentAt,
    ReferralStatus? status,
    AttendanceStatus? attendance,
    String? clinicalSummary,
    String? diagnosis,
    String? prescription,
    String? followUpRecommendation,
    DateTime? consultationAt,
    String? escalationNote,
  }) =>
      Referral(
        id: id,
        patientId: patientId,
        reason: reason,
        symptoms: symptoms,
        facility: facility,
        createdAt: createdAt,
        priority: priority,
        appointmentAt: appointmentAt ?? this.appointmentAt,
        status: status ?? this.status,
        attendance: attendance ?? this.attendance,
        clinicalSummary: clinicalSummary ?? this.clinicalSummary,
        diagnosis: diagnosis ?? this.diagnosis,
        prescription: prescription ?? this.prescription,
        followUpRecommendation:
            followUpRecommendation ?? this.followUpRecommendation,
        consultationAt: consultationAt ?? this.consultationAt,
        escalationNote: escalationNote ?? this.escalationNote,
      );
}

class FollowUp {
  const FollowUp({
    required this.id,
    required this.patientId,
    required this.dueAt,
    required this.reason,
    this.assignedTo = '',
    this.status = FollowUpStatus.pending,
    this.notes = '',
  });

  final String id;
  final String patientId;
  final DateTime dueAt;
  final String reason;
  final String assignedTo;
  final FollowUpStatus status;
  final String notes;

  FollowUp copyWith({FollowUpStatus? status, String? notes}) => FollowUp(
        id: id,
        patientId: patientId,
        dueAt: dueAt,
        reason: reason,
        assignedTo: assignedTo,
        status: status ?? this.status,
        notes: notes ?? this.notes,
      );
}

class ActivityEntry {
  const ActivityEntry({
    required this.title,
    required this.detail,
    required this.at,
    this.points,
  });

  final String title;
  final String detail;
  final DateTime at;
  final int? points;
}
