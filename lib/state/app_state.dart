import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models.dart';

final appControllerProvider =
    StateNotifierProvider<AppController, AppState>((ref) => AppController());

class AppState {
  const AppState({
    this.user,
    required this.patients,
    required this.referrals,
    required this.followUps,
    required this.activities,
  });

  final AppUser? user;
  final List<Patient> patients;
  final List<Referral> referrals;
  final List<FollowUp> followUps;
  final List<ActivityEntry> activities;

  AppState copyWith({
    AppUser? user,
    bool clearUser = false,
    List<Patient>? patients,
    List<Referral>? referrals,
    List<FollowUp>? followUps,
    List<ActivityEntry>? activities,
  }) =>
      AppState(
        user: clearUser ? null : user ?? this.user,
        patients: patients ?? this.patients,
        referrals: referrals ?? this.referrals,
        followUps: followUps ?? this.followUps,
        activities: activities ?? this.activities,
      );
}

class AppController extends StateNotifier<AppState> {
  AppController()
      : super(AppState(
          patients: _demoPatients,
          referrals: _demoReferrals,
          followUps: _demoFollowUps,
          activities: _demoActivities,
        ));

  void signIn(
    UserRole role, {
    String? phone,
    String? name,
    String? patientId,
  }) {
    final selectedPatientId =
        role == UserRole.patient ? patientId ?? 'p-001' : null;
    state = state.copyWith(
      user: AppUser(
        name: name ?? _demoName(role),
        phone: phone ?? '9000000000',
        role: role,
        patientId: selectedPatientId,
      ),
    );
  }

  void signOut() => state = state.copyWith(clearUser: true);

  void addPatient(Patient patient) {
    state = state.copyWith(
      patients: [patient, ...state.patients],
      activities: [
        ActivityEntry(
          title: 'Patient registered',
          detail: patient.name,
          at: DateTime.now(),
          points: 2,
        ),
        ...state.activities,
      ],
    );
  }

  void addReferral(Referral referral) {
    state = state.copyWith(
      referrals: [referral, ...state.referrals],
      activities: [
        ActivityEntry(
          title: 'Referral created',
          detail: _patientName(referral.patientId),
          at: DateTime.now(),
          points: 1,
        ),
        ...state.activities,
      ],
    );
  }

  void addFollowUp(FollowUp followUp) {
    state = state.copyWith(
      followUps: [followUp, ...state.followUps],
      activities: [
        ActivityEntry(
          title: 'Follow-up scheduled',
          detail: _patientName(followUp.patientId),
          at: DateTime.now(),
          points: 1,
        ),
        ...state.activities,
      ],
    );
  }

  void completeFollowUp(String id, String notes) {
    final followUp = state.followUps.firstWhere((item) => item.id == id);
    state = state.copyWith(
      followUps: state.followUps
          .map((item) => item.id == id
              ? item.copyWith(status: FollowUpStatus.completed, notes: notes)
              : item)
          .toList(),
      activities: [
        ActivityEntry(
          title: 'Follow-up completed',
          detail: _patientName(followUp.patientId),
          at: DateTime.now(),
          points: 1,
        ),
        ...state.activities,
      ],
    );
  }

  void reportAttendance(String referralId) {
    _updateReferral(
      referralId,
      (referral) => referral.copyWith(
        attendance: AttendanceStatus.patientReported,
      ),
    );
  }

  void confirmFacilityAttendance(String referralId) {
    _updateReferral(
      referralId,
      (referral) => referral.copyWith(
        attendance: AttendanceStatus.facilityConfirmed,
        status: switch (referral.status) {
          ReferralStatus.completed ||
          ReferralStatus.escalated ||
          ReferralStatus.doctorUpdatePending =>
            referral.status,
          _ => ReferralStatus.attendanceConfirmed,
        },
      ),
    );
  }

  void markConsultationOccurred(String referralId) {
    final referral =
        state.referrals.firstWhere((item) => item.id == referralId);
    if (referral.attendance != AttendanceStatus.facilityConfirmed ||
        referral.status != ReferralStatus.attendanceConfirmed) {
      throw StateError(
        'Facility attendance must be confirmed before marking a consultation pending.',
      );
    }
    _updateReferral(
      referralId,
      (referral) => referral.copyWith(
        status: ReferralStatus.doctorUpdatePending,
      ),
    );
  }

  void saveConsultation(
    String referralId, {
    required String summary,
    required String diagnosis,
    required String prescription,
    required String followUpRecommendation,
  }) {
    if (summary.trim().isEmpty) {
      throw ArgumentError.value(summary, 'summary', 'Must not be empty.');
    }
    _updateReferral(
      referralId,
      (referral) => referral.copyWith(
        clinicalSummary: summary,
        diagnosis: diagnosis,
        prescription: prescription,
        followUpRecommendation: followUpRecommendation,
        consultationAt: DateTime.now(),
        attendance: AttendanceStatus.facilityConfirmed,
        status: ReferralStatus.completed,
      ),
    );
    state = state.copyWith(
      activities: [
        ActivityEntry(
          title: 'Consultation documented',
          detail: _patientName(
            state.referrals
                .firstWhere((item) => item.id == referralId)
                .patientId,
          ),
          at: DateTime.now(),
        ),
        ...state.activities,
      ],
    );
  }

  void escalateReferral(String referralId, String note) {
    _updateReferral(
      referralId,
      (referral) => referral.copyWith(
        status: ReferralStatus.escalated,
        escalationNote: note,
      ),
    );
    final referral =
        state.referrals.firstWhere((item) => item.id == referralId);
    state = state.copyWith(
      activities: [
        ActivityEntry(
          title: 'Referral escalated',
          detail: _patientName(referral.patientId),
          at: DateTime.now(),
        ),
        ...state.activities,
      ],
    );
  }

  String patientName(String patientId) => _patientName(patientId);

  Patient? patientById(String patientId) {
    for (final patient in state.patients) {
      if (patient.id == patientId) return patient;
    }
    return null;
  }

  void _updateReferral(
    String id,
    Referral Function(Referral referral) update,
  ) {
    if (!state.referrals.any((referral) => referral.id == id)) {
      throw StateError('Referral $id was not found.');
    }
    state = state.copyWith(
      referrals: state.referrals
          .map((referral) => referral.id == id ? update(referral) : referral)
          .toList(),
    );
  }

  String _patientName(String id) => patientById(id)?.name ?? 'Unknown patient';

  static String _demoName(UserRole role) => switch (role) {
        UserRole.admin => 'Platform Administrator',
        UserRole.asha => 'Meena Devi',
        UserRole.doctor => 'Dr. Arjun Rao',
        UserRole.patient => 'Anita Kumari',
      };
}

final _now = DateTime.now();

final _demoPatients = <Patient>[
  const Patient(
    id: 'p-001',
    name: 'Anita Kumari',
    age: 34,
    gender: 'Female',
    phone: '9876543210',
    village: 'Rampur',
    address: 'Ward 3, Rampur',
    medicalHistory: 'Routine antenatal care follow-up.',
    conditions: ['Pregnancy'],
    allergies: 'Not provided',
    medications: 'Not provided',
    emergencyContact: 'Ramesh Kumari · 9876501234',
    reports: ['Antenatal check-up · 12 Oct'],
  ),
  const Patient(
    id: 'p-002',
    name: 'Ramesh Kumar',
    age: 58,
    gender: 'Male',
    phone: '9876501234',
    village: 'Rampur',
    address: 'Main Road, Rampur',
    medicalHistory: 'Patient-reported history of high blood pressure.',
    conditions: ['Hypertension (reported)'],
    allergies: 'Not provided',
    medications: 'Not provided',
    emergencyContact: 'Sita Kumar · 9876501112',
    reports: [],
  ),
  const Patient(
    id: 'p-003',
    name: 'Farida Begum',
    age: 27,
    gender: 'Female',
    phone: '9876505678',
    village: 'Chandpur',
    address: 'Near community centre, Chandpur',
    medicalHistory: 'No history recorded.',
    conditions: [],
    allergies: 'Not provided',
    medications: 'Not provided',
    emergencyContact: 'Not provided',
    reports: ['Blood test · 09 Oct'],
  ),
  const Patient(
    id: 'p-004',
    name: 'Mohan Lal',
    age: 42,
    gender: 'Male',
    phone: '9876509988',
    village: 'Rampur',
    address: 'East hamlet, Rampur',
    medicalHistory: 'Patient-reported seasonal asthma.',
    conditions: ['Asthma (reported)'],
    allergies: 'Not provided',
    medications: 'Not provided',
    emergencyContact: 'Not provided',
    reports: [],
  ),
];

final _demoReferrals = <Referral>[
  Referral(
    id: 'r-001',
    patientId: 'p-001',
    reason: 'Antenatal check-up',
    symptoms: 'Routine scheduled maternal health check.',
    facility: 'Rampur Community Health Centre',
    createdAt: _now.subtract(const Duration(days: 2)),
    appointmentAt: _now.add(const Duration(days: 1)),
    priority: 'Routine',
    status: ReferralStatus.scheduled,
  ),
  Referral(
    id: 'r-002',
    patientId: 'p-002',
    reason: 'Blood pressure review',
    symptoms: 'Patient-reported headache; reading not recorded.',
    facility: 'District Health Clinic',
    createdAt: _now.subtract(const Duration(days: 5)),
    appointmentAt: _now.subtract(const Duration(days: 1)),
    priority: 'Soon',
    status: ReferralStatus.attendanceConfirmed,
    attendance: AttendanceStatus.facilityConfirmed,
  ),
  Referral(
    id: 'r-003',
    patientId: 'p-003',
    reason: 'Review test results',
    symptoms: 'Follow-up requested after laboratory testing.',
    facility: 'Chandpur Primary Health Centre',
    createdAt: _now.subtract(const Duration(days: 4)),
    appointmentAt: _now.subtract(const Duration(days: 2)),
    priority: 'Routine',
    status: ReferralStatus.doctorUpdatePending,
    attendance: AttendanceStatus.facilityConfirmed,
  ),
  Referral(
    id: 'r-004',
    patientId: 'p-004',
    reason: 'Respiratory assessment',
    symptoms: 'Patient-reported intermittent wheezing.',
    facility: 'Rampur Community Health Centre',
    createdAt: _now.subtract(const Duration(days: 1)),
    priority: 'Soon',
    status: ReferralStatus.created,
  ),
];

final _demoFollowUps = <FollowUp>[
  FollowUp(
    id: 'f-001',
    patientId: 'p-001',
    dueAt: _now.add(const Duration(days: 2)),
    reason: 'Check appointment attendance and patient wellbeing',
  ),
  FollowUp(
    id: 'f-002',
    patientId: 'p-002',
    dueAt: _now.add(const Duration(days: 1)),
    reason: 'Confirm next steps after clinic review',
  ),
  FollowUp(
    id: 'f-003',
    patientId: 'p-003',
    dueAt: _now.subtract(const Duration(days: 1)),
    reason: 'Check whether doctor update is available',
  ),
];

final _demoActivities = <ActivityEntry>[
  ActivityEntry(
    title: 'Follow-up scheduled',
    detail: 'Anita Kumari · Rampur',
    at: _now.subtract(const Duration(hours: 3)),
    points: 1,
  ),
  ActivityEntry(
    title: 'Patient registered',
    detail: 'Farida Begum · Chandpur',
    at: _now.subtract(const Duration(days: 1)),
    points: 2,
  ),
  ActivityEntry(
    title: 'Referral created',
    detail: 'Mohan Lal · Respiratory assessment',
    at: _now.subtract(const Duration(days: 1, hours: 2)),
    points: 1,
  ),
];
