import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';

class PatientWorkspace extends ConsumerStatefulWidget {
  const PatientWorkspace({super.key, this.readOnly = false});

  final bool readOnly;

  @override
  ConsumerState<PatientWorkspace> createState() => _PatientWorkspaceState();
}

class _PatientWorkspaceState extends ConsumerState<PatientWorkspace> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final patients = ref.watch(appControllerProvider).patients;
    final query = _search.text.trim().toLowerCase();
    final filtered = patients
        .where((patient) =>
            patient.name.toLowerCase().contains(query) ||
            patient.village.toLowerCase().contains(query) ||
            patient.phone.contains(query))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        if (!widget.readOnly)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const PatientFormDialog(),
              ),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Register a patient'),
            ),
          ),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search name, village or mobile',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Text('${filtered.length} patient${filtered.length == 1 ? '' : 's'}',
            style: const TextStyle(
                color: AppColors.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          const EmptyState(
              title: 'No matching patients',
              message: 'Try another name, village or mobile number.')
        else
          ...filtered.map((patient) => _PatientCard(
                patient: patient,
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => PatientDetailDialog(patient: patient),
                ),
              )),
      ],
    );
  }
}

class PatientFormDialog extends ConsumerStatefulWidget {
  const PatientFormDialog({super.key});

  @override
  ConsumerState<PatientFormDialog> createState() => _PatientFormDialogState();
}

class _PatientFormDialogState extends ConsumerState<PatientFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _phone = TextEditingController();
  final _village = TextEditingController();
  final _address = TextEditingController();
  final _history = TextEditingController();
  final _conditions = TextEditingController();
  final _emergency = TextEditingController();
  String? _gender;
  DateTime? _dateOfBirth;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    _village.dispose();
    _address.dispose();
    _history.dispose();
    _conditions.dispose();
    _emergency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Register patient'),
        content: SizedBox(
          width: 460,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(_name, 'Patient name', required: true),
                  _field(_age, 'Age in years',
                      required: true, keyboard: TextInputType.number),
                  DropdownButtonFormField<String>(
                    value: _gender,
                    decoration: const InputDecoration(labelText: 'Gender'),
                    hint: const Text('Select gender'),
                    items: const [
                      'Female',
                      'Male',
                      'Non-binary',
                      'Prefer not to say'
                    ]
                        .map((value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ))
                        .toList(),
                    onChanged: (value) => setState(() => _gender = value),
                    validator: (value) =>
                        value == null ? 'Select a gender option.' : null,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selected = await showDatePicker(
                        context: context,
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                        initialDate: DateTime(2000),
                      );
                      if (selected != null && mounted) {
                        setState(() => _dateOfBirth = selected);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(_dateOfBirth == null
                        ? 'Add date of birth (optional)'
                        : 'Date of birth · ${formatDate(_dateOfBirth)}'),
                  ),
                  _field(_phone, 'Mobile number',
                      required: true,
                      phone: true,
                      keyboard: TextInputType.phone),
                  _field(_village, 'Village', required: true),
                  _field(_address, 'Address'),
                  _field(_history, 'Relevant medical history', maxLines: 2),
                  _field(_conditions, 'Existing health conditions'),
                  _field(_emergency, 'Emergency contact'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Document uploads are not enabled in this demo.'),
                      ),
                    ),
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Documents · demo unavailable'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Only enter information you are authorized to record. Demo data remains in memory on this device.',
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              final age = int.tryParse(_age.text.trim());
              if (age == null || age < 0 || age > 125) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Enter an age between 0 and 125.')),
                );
                return;
              }
              final id = 'p-${DateTime.now().microsecondsSinceEpoch}';
              ref.read(appControllerProvider.notifier).addPatient(Patient(
                    id: id,
                    name: _name.text.trim(),
                    age: age,
                    gender: _gender!,
                    phone: _phone.text.trim(),
                    village: _village.text.trim(),
                    address: _address.text.trim(),
                    dateOfBirth: _dateOfBirth,
                    medicalHistory: _history.text.trim(),
                    conditions: _conditions.text.trim().isEmpty
                        ? const []
                        : _conditions.text
                            .split(',')
                            .map((item) => item.trim())
                            .where((item) => item.isNotEmpty)
                            .toList(),
                    emergencyContact: _emergency.text.trim().isEmpty
                        ? 'Not provided'
                        : _emergency.text.trim(),
                  ));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Patient added to demo records.')),
              );
            },
            child: const Text('Save patient'),
          ),
        ],
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool phone = false,
    TextInputType? keyboard,
    int maxLines = 1,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
          validator: required
              ? (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return 'Required.';
                  if (phone && !RegExp(r'^\d{10}$').hasMatch(text)) {
                    return 'Enter a valid 10-digit mobile number.';
                  }
                  return null;
                }
              : null,
        ),
      );
}

class PatientDetailDialog extends ConsumerWidget {
  const PatientDetailDialog({required this.patient, super.key});

  final Patient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final referrals = ref
        .watch(appControllerProvider)
        .referrals
        .where((item) => item.patientId == patient.id)
        .toList();
    return AlertDialog(
      title: Text(patient.name),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PatientSummary(patient: patient),
              const SectionHeading('Medical history'),
              Text(
                patient.medicalHistory.isEmpty
                    ? 'No history recorded.'
                    : patient.medicalHistory,
              ),
              const SectionHeading('Existing conditions'),
              Text(patient.conditions.isEmpty
                  ? 'None recorded.'
                  : patient.conditions.join(', ')),
              const SectionHeading('Allergies & medications'),
              Text('Allergies: ${patient.allergies}'),
              Text('Current medications: ${patient.medications}'),
              const SectionHeading('Reports'),
              if (patient.reports.isEmpty)
                const Text('No reports recorded.')
              else
                ...patient.reports.map((report) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.description_outlined),
                      title: Text(report),
                    )),
              const SectionHeading('Referral history'),
              if (referrals.isEmpty)
                const Text('No referrals recorded.')
              else
                ...referrals.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.reason,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 5),
                          StatusBadge(item.status),
                          if (item.clinicalSummary.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text('Clinician-entered: ${item.clinicalSummary}'),
                          ],
                        ],
                      ),
                    )),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
      ],
    );
  }
}

class ReferralWorkspace extends ConsumerWidget {
  const ReferralWorkspace({required this.role, super.key});

  final UserRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final patientId = state.user?.patientId;
    final referrals = state.referrals
        .where((item) => patientId == null || item.patientId == patientId)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        if (role == UserRole.asha)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: state.patients.isEmpty
                  ? null
                  : () => showDialog<void>(
                        context: context,
                        builder: (_) => const ReferralFormDialog(),
                      ),
              icon: const Icon(Icons.add),
              label: const Text('Create referral'),
            ),
          ),
        if (role == UserRole.patient)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Your care team can confirm attendance and add clinical updates here.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        if (referrals.isEmpty)
          const EmptyState(
              title: 'No referrals yet',
              message: 'New referrals will appear here.',
              icon: Icons.assignment_outlined)
        else
          ...referrals.map((referral) {
            final patient = ref
                .read(appControllerProvider.notifier)
                .patientById(referral.patientId);
            return _ReferralCard(
              referral: referral,
              patientName: patient?.name ?? 'Unknown patient',
              patient: patient,
              role: role,
            );
          }),
      ],
    );
  }
}

class ReferralFormDialog extends ConsumerStatefulWidget {
  const ReferralFormDialog({super.key});

  @override
  ConsumerState<ReferralFormDialog> createState() => _ReferralFormDialogState();
}

class _ReferralFormDialogState extends ConsumerState<ReferralFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _symptoms = TextEditingController();
  final _facility = TextEditingController();
  String? _patientId;
  String _priority = 'Routine';
  DateTime? _appointment;

  @override
  void dispose() {
    _reason.dispose();
    _symptoms.dispose();
    _facility.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final patients = ref.watch(appControllerProvider).patients;
    _patientId ??= patients.isEmpty ? null : patients.first.id;
    return AlertDialog(
      title: const Text('Create referral'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: _patientId,
                  decoration: const InputDecoration(labelText: 'Patient'),
                  items: patients
                      .map((patient) => DropdownMenuItem(
                            value: patient.id,
                            child: Text(patient.name),
                          ))
                      .toList(),
                  onChanged: (value) => setState(() => _patientId = value),
                  validator: (value) =>
                      value == null ? 'Select a patient.' : null,
                ),
                const SizedBox(height: 12),
                _field(_reason, 'Referral reason', required: true),
                _field(_symptoms, 'Symptoms and observations', maxLines: 3),
                _field(_facility, 'Destination facility', required: true),
                DropdownButtonFormField<String>(
                  value: _priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: const ['Routine', 'Soon', 'Urgent']
                      .map((value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ))
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _priority = value ?? 'Routine'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      initialDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (date == null || !context.mounted) return;
                    final time = await showTimePicker(
                      context: context,
                      initialTime: const TimeOfDay(hour: 10, minute: 0),
                    );
                    if (time != null && mounted) {
                      setState(() {
                        _appointment = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          time.hour,
                          time.minute,
                        );
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(_appointment == null
                      ? 'Set appointment (optional)'
                      : 'Appointment · ${formatDate(_appointment)}'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final now = DateTime.now();
            ref.read(appControllerProvider.notifier).addReferral(Referral(
                  id: 'r-${now.microsecondsSinceEpoch}',
                  patientId: _patientId!,
                  reason: _reason.text.trim(),
                  symptoms: _symptoms.text.trim(),
                  facility: _facility.text.trim(),
                  createdAt: now,
                  priority: _priority,
                  appointmentAt: _appointment,
                  status: _appointment == null
                      ? ReferralStatus.created
                      : ReferralStatus.scheduled,
                ));
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Referral added to demo records.')),
            );
          },
          child: const Text('Submit referral'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
          validator: required
              ? (value) => value?.trim().isEmpty ?? true ? 'Required.' : null
              : null,
        ),
      );
}

class _ReferralCard extends ConsumerWidget {
  const _ReferralCard({
    required this.referral,
    required this.patientName,
    required this.patient,
    required this.role,
  });

  final Referral referral;
  final String patientName;
  final Patient? patient;
  final UserRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(patientName,
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                  ),
                  StatusBadge(referral.status),
                ],
              ),
              const SizedBox(height: 10),
              Text(referral.reason,
                  style: const TextStyle(
                      color: AppColors.ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 5),
              Text(referral.facility,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 8),
              InfoRow('Priority', referral.priority),
              InfoRow('Appointment', formatDate(referral.appointmentAt)),
              InfoRow('Attendance', referral.attendance.label),
              if (referral.status == ReferralStatus.doctorUpdatePending ||
                  referral.status == ReferralStatus.attendanceConfirmed)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    referral.status == ReferralStatus.doctorUpdatePending
                        ? 'Consultation is recorded; doctor documentation is pending.'
                        : 'Facility attendance is confirmed; consultation details are not yet recorded.',
                    style: const TextStyle(
                        color: AppColors.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              if (referral.clinicalSummary.isNotEmpty) ...[
                const Divider(),
                const Text('Clinician-entered consultation',
                    style: TextStyle(
                        color: AppColors.tealDark,
                        fontWeight: FontWeight.w700)),
                InfoRow('Date', formatDate(referral.consultationAt)),
                InfoRow('Summary', referral.clinicalSummary),
                if (referral.diagnosis.isNotEmpty)
                  InfoRow('Diagnosis', referral.diagnosis),
                if (referral.prescription.isNotEmpty)
                  InfoRow('Prescription', referral.prescription),
                if (referral.followUpRecommendation.isNotEmpty)
                  InfoRow('Follow-up', referral.followUpRecommendation),
              ],
              if (referral.escalationNote.isNotEmpty)
                InfoRow('Escalation action', referral.escalationNote),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (role == UserRole.doctor &&
                      referral.status != ReferralStatus.completed)
                    OutlinedButton.icon(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => ConsultationDialog(
                          referral: referral,
                          patient: patient,
                        ),
                      ),
                      icon: const Icon(Icons.edit_note_outlined),
                      label: const Text('Open referral'),
                    ),
                  if (role == UserRole.patient &&
                      referral.attendance == AttendanceStatus.unconfirmed)
                    OutlinedButton.icon(
                      onPressed: () {
                        ref
                            .read(appControllerProvider.notifier)
                            .reportAttendance(referral.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Attendance report saved as patient-reported; facility confirmation is still pending.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('I attended'),
                    ),
                  if (role == UserRole.admin &&
                      referral.status != ReferralStatus.completed &&
                      referral.status != ReferralStatus.escalated)
                    OutlinedButton.icon(
                      onPressed: () => _assignFollowUp(context, ref),
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text('Assign follow-up'),
                    ),
                  if (role == UserRole.admin &&
                      referral.status != ReferralStatus.completed &&
                      referral.status != ReferralStatus.escalated)
                    OutlinedButton.icon(
                      onPressed: () => _escalate(context, ref),
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Escalate'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );

  Future<void> _escalate(BuildContext context, WidgetRef ref) async {
    final note = await _textPrompt(
      context,
      title: 'Escalate referral',
      label: 'Follow-up action or reason',
    );
    if (note == null || note.trim().isEmpty || !context.mounted) return;
    ref
        .read(appControllerProvider.notifier)
        .escalateReferral(referral.id, note.trim());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Referral escalated for follow-up.')),
    );
  }

  Future<void> _assignFollowUp(BuildContext context, WidgetRef ref) async {
    final action = await _textPrompt(
      context,
      title: 'Assign follow-up action',
      label: 'Action for the ASHA team',
    );
    if (action == null || action.trim().isEmpty || !context.mounted) return;
    ref.read(appControllerProvider.notifier).addFollowUp(
          FollowUp(
            id: 'f-${DateTime.now().microsecondsSinceEpoch}',
            patientId: referral.patientId,
            dueAt: DateTime.now().add(const Duration(days: 1)),
            reason: action.trim(),
            assignedTo: 'ASHA team',
          ),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Follow-up action assigned to ASHA team.')),
    );
  }
}

class ConsultationDialog extends ConsumerStatefulWidget {
  const ConsultationDialog({required this.referral, this.patient, super.key});

  final Referral referral;
  final Patient? patient;

  @override
  ConsumerState<ConsultationDialog> createState() => _ConsultationDialogState();
}

class _ConsultationDialogState extends ConsumerState<ConsultationDialog> {
  final _summary = TextEditingController();
  final _diagnosis = TextEditingController();
  final _prescription = TextEditingController();
  final _followUp = TextEditingController();

  @override
  void initState() {
    super.initState();
    _summary.text = widget.referral.clinicalSummary;
    _diagnosis.text = widget.referral.diagnosis;
    _prescription.text = widget.referral.prescription;
    _followUp.text = widget.referral.followUpRecommendation;
  }

  @override
  void dispose() {
    _summary.dispose();
    _diagnosis.dispose();
    _prescription.dispose();
    _followUp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentReferral = ref
        .watch(appControllerProvider)
        .referrals
        .firstWhere((item) => item.id == widget.referral.id);
    final patient = widget.patient;
    return AlertDialog(
      title: const Text('Referral & consultation'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(patient?.name ?? 'Patient',
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              InfoRow('Age / gender',
                  '${patient?.age?.toString() ?? '—'} / ${patient?.gender ?? '—'}'),
              InfoRow(
                  'Medical history',
                  patient?.medicalHistory.isNotEmpty == true
                      ? patient!.medicalHistory
                      : 'No history recorded'),
              InfoRow(
                  'Existing conditions',
                  patient?.conditions.isNotEmpty == true
                      ? patient!.conditions.join(', ')
                      : 'None recorded'),
              InfoRow('Allergies', patient?.allergies ?? 'Not provided'),
              InfoRow('Current medications',
                  patient?.medications ?? 'Not provided'),
              InfoRow('Referral reason', widget.referral.reason),
              InfoRow(
                  'Reported symptoms',
                  widget.referral.symptoms.isEmpty
                      ? 'None provided'
                      : widget.referral.symptoms),
              InfoRow('Attendance source', currentReferral.attendance.label),
              if (currentReferral.attendance !=
                  AttendanceStatus.facilityConfirmed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: OutlinedButton.icon(
                    onPressed: () {
                      ref
                          .read(appControllerProvider.notifier)
                          .confirmFacilityAttendance(widget.referral.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Attendance confirmed by facility. A consultation is not assumed.'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Confirm facility attendance'),
                  ),
                ),
              if (currentReferral.attendance ==
                      AttendanceStatus.facilityConfirmed &&
                  currentReferral.status == ReferralStatus.attendanceConfirmed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton.icon(
                    onPressed: () => ref
                        .read(appControllerProvider.notifier)
                        .markConsultationOccurred(widget.referral.id),
                    icon: const Icon(Icons.pending_actions_outlined),
                    label: const Text(
                        'Consultation occurred · documentation pending'),
                  ),
                ),
              const Divider(),
              const Text(
                'Clinical documentation',
                style: TextStyle(
                    color: AppColors.navy, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Clinician-entered information only. No AI-generated suggestions.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              _clinicalField(_summary, 'Consultation observations & summary',
                  maxLines: 3),
              _clinicalField(_diagnosis, 'Diagnosis entered by clinician'),
              _clinicalField(_prescription, 'Prescription details',
                  maxLines: 2),
              _clinicalField(_followUp, 'Follow-up recommendation',
                  maxLines: 2),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
        FilledButton(
          onPressed: () {
            if (_summary.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Add consultation observations before saving.'),
                ),
              );
              return;
            }
            ref.read(appControllerProvider.notifier).saveConsultation(
                  widget.referral.id,
                  summary: _summary.text.trim(),
                  diagnosis: _diagnosis.text.trim(),
                  prescription: _prescription.text.trim(),
                  followUpRecommendation: _followUp.text.trim(),
                );
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Consultation saved as clinician-entered.')),
            );
          },
          child: const Text('Save consultation'),
        ),
      ],
    );
  }

  Widget _clinicalField(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: TextField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
        ),
      );
}

class FollowUpWorkspace extends ConsumerWidget {
  const FollowUpWorkspace({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: state.patients.isEmpty
                ? null
                : () => showDialog<void>(
                      context: context,
                      builder: (_) => const FollowUpFormDialog(),
                    ),
            icon: const Icon(Icons.add_alarm_outlined),
            label: const Text('Schedule follow-up'),
          ),
        ),
        const SectionHeading('Pending follow-ups'),
        ...state.followUps
            .where((item) => item.status == FollowUpStatus.pending)
            .map((item) => _FollowUpCard(followUp: item)),
        if (state.followUps
            .every((item) => item.status != FollowUpStatus.pending))
          const EmptyState(
              title: 'All caught up',
              message: 'There are no pending follow-ups.'),
        const SectionHeading('Completed'),
        ...state.followUps
            .where((item) => item.status == FollowUpStatus.completed)
            .map((item) => _FollowUpCard(followUp: item)),
      ],
    );
  }
}

class FollowUpFormDialog extends ConsumerStatefulWidget {
  const FollowUpFormDialog({super.key});

  @override
  ConsumerState<FollowUpFormDialog> createState() => _FollowUpFormDialogState();
}

class _FollowUpFormDialogState extends ConsumerState<FollowUpFormDialog> {
  final _reason = TextEditingController();
  String? _patientId;
  DateTime _due = DateTime.now().add(const Duration(days: 1));

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final patients = ref.watch(appControllerProvider).patients;
    _patientId ??= patients.isEmpty ? null : patients.first.id;
    return AlertDialog(
      title: const Text('Schedule follow-up'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            value: _patientId,
            decoration: const InputDecoration(labelText: 'Patient'),
            items: patients
                .map((patient) => DropdownMenuItem(
                      value: patient.id,
                      child: Text(patient.name),
                    ))
                .toList(),
            onChanged: (value) => setState(() => _patientId = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Follow-up reason'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                initialDate: _due,
              );
              if (date != null && mounted) setState(() => _due = date);
            },
            icon: const Icon(Icons.event_outlined),
            label: Text(formatDate(_due)),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: _patientId == null || _reason.text.trim().isEmpty
              ? null
              : () {
                  ref.read(appControllerProvider.notifier).addFollowUp(
                        FollowUp(
                          id: 'f-${DateTime.now().microsecondsSinceEpoch}',
                          patientId: _patientId!,
                          dueAt: _due,
                          reason: _reason.text.trim(),
                        ),
                      );
                  Navigator.pop(context);
                },
          child: const Text('Save follow-up'),
        ),
      ],
    );
  }
}

class _FollowUpCard extends ConsumerWidget {
  const _FollowUpCard({required this.followUp});

  final FollowUp followUp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref
        .read(appControllerProvider.notifier)
        .patientName(followUp.patientId);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name,
                style: const TextStyle(
                    color: AppColors.navy, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(followUp.reason),
            if (followUp.assignedTo.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text('Assigned to · ${followUp.assignedTo}',
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12)),
              ),
            const SizedBox(height: 6),
            Text('Due · ${formatDate(followUp.dueAt)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            if (followUp.notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Notes · ${followUp.notes}'),
            ],
            if (followUp.status == FollowUpStatus.pending) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    final notes = await _textPrompt(
                      context,
                      title: 'Complete follow-up',
                      label: 'Observations and notes',
                    );
                    if (notes == null || !context.mounted) return;
                    ref
                        .read(appControllerProvider.notifier)
                        .completeFollowUp(followUp.id, notes.trim());
                  },
                  icon: const Icon(Icons.task_alt),
                  label: const Text('Mark complete'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PatientRecordsWorkspace extends ConsumerWidget {
  const PatientRecordsWorkspace({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final patient = ref.read(appControllerProvider.notifier).patientById(
          state.user?.patientId ?? 'p-001',
        );
    final referrals = state.referrals
        .where((item) => item.patientId == patient?.id)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (referrals.isEmpty) {
      return const EmptyState(
          title: 'No health records yet',
          message:
              'Consultation summaries, prescriptions and reports will appear here.');
    }
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Health records are shown as recorded by your care team. Missing entries do not indicate that a visit did not happen.',
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        const SectionHeading('Health timeline'),
        ...referrals.map((referral) => _TimelineEntry(
              referral: referral,
            )),
        if (patient != null) ...[
          const SectionHeading('Reports'),
          if (patient.reports.isEmpty)
            const EmptyState(
                title: 'No reports added',
                message: 'Uploaded reports will appear here.')
          else
            ...patient.reports.map((report) => ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(report),
                  subtitle: const Text('Synthetic demo record'),
                )),
        ],
      ],
    );
  }
}

class ConsultationHistoryWorkspace extends ConsumerWidget {
  const ConsultationHistoryWorkspace({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final completed = state.referrals
        .where((item) => item.status == ReferralStatus.completed)
        .toList();
    if (completed.isEmpty) {
      return const EmptyState(
          title: 'No completed consultations',
          message: 'Completed consultations will be available in this history.',
          icon: Icons.history);
    }
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        ...completed.map((referral) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        ref
                            .read(appControllerProvider.notifier)
                            .patientName(referral.patientId),
                        style: const TextStyle(
                            color: AppColors.navy,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(referral.reason),
                    InfoRow(
                        'Consultation', formatDate(referral.consultationAt)),
                    InfoRow('Summary', referral.clinicalSummary),
                    if (referral.diagnosis.isNotEmpty)
                      InfoRow('Diagnosis', referral.diagnosis),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class WorkerMonitoringWorkspace extends ConsumerWidget {
  const WorkerMonitoringWorkspace({super.key});

  static const _workers = [
    ('Meena Devi', 'Rampur', '18 patients', '92%'),
    ('Sunita Verma', 'Chandpur', '14 patients', '86%'),
    ('Rekha Singh', 'Nandgaon', '21 patients', '90%'),
    ('Pooja Das', 'Lakshmipur', '12 patients', '83%'),
    ('Asha Patel', 'Devgarh', '17 patients', '88%'),
    ('Lata Yadav', 'Rampur East', '16 patients', '94%'),
    ('Nirmala Roy', 'Basantpur', '11 patients', '81%'),
    ('Geeta Kumari', 'Chandpur West', '19 patients', '89%'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        const Text(
          'Activity summaries are operational indicators for this demo, not government payment, employment or reward calculations.',
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        const SectionHeading('Assigned ASHA workers'),
        ..._workers.map((worker) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.mutedSurface,
                  child: Text(worker.$1[0],
                      style: const TextStyle(
                          color: AppColors.tealDark,
                          fontWeight: FontWeight.w700)),
                ),
                title: Text(worker.$1,
                    style: const TextStyle(
                        color: AppColors.navy, fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${worker.$2} · ${worker.$3} · Follow-up completion ${worker.$4}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(worker.$1),
                    content: Text(
                      'Village: ${worker.$2}\nRegistered patients: ${worker.$3}\nFollow-up completion: ${worker.$4}\n\n${state.activities.length} recent team activities are recorded in this demo.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      )
                    ],
                  ),
                ),
              ),
            )),
      ],
    );
  }
}

class ActivityWorkspace extends ConsumerWidget {
  const ActivityWorkspace({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activities = ref.watch(appControllerProvider).activities;
    final points = activities.fold<int>(
      0,
      (total, activity) => total + (activity.points ?? 0),
    );
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Icon(Icons.insights_outlined,
                    color: AppColors.teal, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Transparent activity points',
                          style: TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700)),
                      Text('$points points in this sample activity feed',
                          style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Points are illustrative activity counts only. They are not government payments, financial rewards or a guarantee of compensation.',
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        const SectionHeading('Recent team activity'),
        if (activities.isEmpty)
          const EmptyState(
              title: 'No activity yet',
              message: 'Completed activities will be listed here.')
        else
          ...activities.map((activity) => ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.mutedSurface,
                  child: Icon(Icons.check_rounded, color: AppColors.teal),
                ),
                title: Text(activity.title),
                subtitle:
                    Text('${activity.detail} · ${formatDate(activity.at)}'),
                trailing: activity.points == null
                    ? null
                    : Text('+${activity.points}',
                        style: const TextStyle(
                            color: AppColors.tealDark,
                            fontWeight: FontWeight.w700)),
              )),
      ],
    );
  }
}

class ProfileWorkspace extends ConsumerWidget {
  const ProfileWorkspace({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(appControllerProvider).user;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 34,
                  backgroundColor: AppColors.mutedSurface,
                  child: Icon(Icons.person_outline,
                      color: AppColors.teal, size: 34),
                ),
                const SizedBox(height: 12),
                Text(user?.name ?? '',
                    style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(user?.role.label ?? '',
                    style: const TextStyle(color: AppColors.tealDark)),
                const Divider(height: 28),
                InfoRow('Mobile', user?.phone ?? ''),
                const InfoRow('Account', 'Temporary demo session'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'This demonstration does not provide production identity verification, access controls or secure health-record storage.',
          style: TextStyle(color: AppColors.muted, height: 1.45),
        ),
      ],
    );
  }
}

class _PatientCard extends StatelessWidget {
  const _PatientCard({required this.patient, required this.onTap});

  final Patient patient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: const CircleAvatar(
            backgroundColor: AppColors.mutedSurface,
            child: Icon(Icons.person_outline, color: AppColors.teal),
          ),
          title: Text(patient.name,
              style: const TextStyle(
                  color: AppColors.navy, fontWeight: FontWeight.w700)),
          subtitle: Text(
              '${patient.age?.toString() ?? 'Age not provided'}${patient.age == null ? '' : ' years'} · ${patient.gender} · ${patient.village}\n${patient.phone}',
              maxLines: 2),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
          onTap: onTap,
        ),
      );
}

class _PatientSummary extends StatelessWidget {
  const _PatientSummary({required this.patient});

  final Patient patient;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          InfoRow('Age / gender',
              '${patient.age?.toString() ?? '—'} / ${patient.gender}'),
          InfoRow('Date of birth', formatDate(patient.dateOfBirth)),
          InfoRow(
              'Mobile', patient.phone.isEmpty ? 'Not provided' : patient.phone),
          InfoRow('Village', patient.village),
          InfoRow('Address',
              patient.address.isEmpty ? 'Not provided' : patient.address),
          InfoRow(
              'Emergency contact',
              patient.emergencyContact.isEmpty
                  ? 'Not provided'
                  : patient.emergencyContact),
        ],
      );
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({required this.referral});

  final Referral referral;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.circle, size: 10, color: AppColors.teal),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(formatDate(referral.createdAt),
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 12)),
                    ),
                    StatusBadge(referral.status),
                  ],
                ),
                const SizedBox(height: 10),
                Text(referral.reason,
                    style: const TextStyle(
                        color: AppColors.navy, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(referral.facility,
                    style: const TextStyle(color: AppColors.muted)),
                InfoRow('Attendance', referral.attendance.label),
                if (referral.clinicalSummary.isNotEmpty) ...[
                  const Divider(),
                  const Text('Doctor consultation update',
                      style: TextStyle(
                          color: AppColors.tealDark,
                          fontWeight: FontWeight.w700)),
                  InfoRow(
                      'Consultation date', formatDate(referral.consultationAt)),
                  InfoRow('Clinical summary', referral.clinicalSummary),
                  if (referral.diagnosis.isNotEmpty)
                    InfoRow('Diagnosis', referral.diagnosis),
                  if (referral.prescription.isNotEmpty)
                    InfoRow('Prescription', referral.prescription),
                  if (referral.followUpRecommendation.isNotEmpty)
                    InfoRow('Follow-up', referral.followUpRecommendation),
                ] else if (referral.status ==
                    ReferralStatus.doctorUpdatePending)
                  const Text(
                    'A consultation is recorded; the doctor update is pending.',
                    style: TextStyle(
                        color: AppColors.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  )
                else if (referral.attendance ==
                    AttendanceStatus.facilityConfirmed)
                  const Text(
                    'Facility attendance is confirmed. Consultation details are not yet recorded.',
                    style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ),
      );
}

Future<String?> _textPrompt(
  BuildContext context, {
  required String title,
  required String label,
}) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        maxLines: 3,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}
