import 'package:flutter/material.dart';

import '../../core/patient_localization.dart';

const doctorQualifications = <String>[
  'MBBS',
  'MD',
  'MS',
  'DNB',
  'DM',
  'MCh',
  'BDS',
  'MDS',
  'BAMS',
  'BHMS',
  'BUMS',
  'BSMS',
  'BNYS',
  'Other',
];

const doctorSpecializations = <String>[
  'General Medicine',
  'General Surgery',
  'Cardiology',
  'Dermatology',
  'Pediatrics',
  'Gynecology & Obstetrics',
  'Orthopedics',
  'Neurology',
  'Neurosurgery',
  'Psychiatry',
  'Ophthalmology',
  'ENT',
  'Oncology',
  'Radiology',
  'Anesthesiology',
  'Emergency Medicine',
  'Pulmonology',
  'Nephrology',
  'Gastroenterology',
  'Endocrinology',
  'Urology',
  'Dentistry',
  'Other',
];

const _doctorHindiLabels = <String, String>{
  'Create doctor': 'डॉक्टर जोड़ें',
  'Edit doctor profile': 'डॉक्टर प्रोफ़ाइल संपादित करें',
  'Cancel': 'रद्द करें',
  'Create': 'बनाएँ',
  'Save': 'सहेजें',
  'Qualification': 'योग्यता',
  'Specialization': 'विशेषज्ञता',
  'Select qualification': 'योग्यता चुनें',
  'Select specialization': 'विशेषज्ञता चुनें',
  'Other': 'अन्य',
  'Specify qualification': 'योग्यता लिखें',
  'Specify specialization': 'विशेषज्ञता लिखें',
  'Medical registration number': 'चिकित्सा पंजीकरण संख्या',
  'Not provided': 'उपलब्ध नहीं',
  'Full name': 'पूरा नाम',
  'Full Name': 'पूरा नाम',
  'Phone': 'फ़ोन',
  'Email (optional)': 'ईमेल (वैकल्पिक)',
  'Email': 'ईमेल',
  'Hospital / clinic name (optional)': 'अस्पताल / क्लिनिक का नाम (वैकल्पिक)',
  'Hospital / clinic address (optional)': 'अस्पताल / क्लिनिक का पता (वैकल्पिक)',
  'Facility Name': 'संस्थान का नाम',
  'Facility Address': 'संस्थान का पता',
  'Enter the qualification.': 'योग्यता दर्ज करें।',
  'Enter the specialization.': 'विशेषज्ञता दर्ज करें।',
  'Enter the medical registration number.':
      'चिकित्सा पंजीकरण संख्या दर्ज करें।',
  'Enter a valid full name.': 'मान्य पूरा नाम दर्ज करें।',
  'Enter a valid 10-digit phone number.':
      'मान्य 10 अंकों का फोन नंबर दर्ज करें।',
  'Enter a valid email address or leave it blank.':
      'मान्य ईमेल दर्ज करें या खाली छोड़ें।',
  'General Medicine': 'सामान्य चिकित्सा',
  'General Surgery': 'सामान्य शल्य चिकित्सा',
  'Cardiology': 'हृदय रोग',
  'Dermatology': 'त्वचा रोग',
  'Pediatrics': 'बाल रोग',
  'Gynecology & Obstetrics': 'स्त्री रोग एवं प्रसूति',
  'Orthopedics': 'हड्डी रोग',
  'Neurology': 'तंत्रिका रोग',
  'Neurosurgery': 'न्यूरोसर्जरी',
  'Psychiatry': 'मनोचिकित्सा',
  'Ophthalmology': 'नेत्र रोग',
  'ENT': 'ईएनटी',
  'Oncology': 'कैंसर रोग',
  'Radiology': 'रेडियोलॉजी',
  'Anesthesiology': 'एनेस्थीसिया',
  'Emergency Medicine': 'आपातकालीन चिकित्सा',
  'Pulmonology': 'फेफड़ों के रोग',
  'Nephrology': 'गुर्दा रोग',
  'Gastroenterology': 'पाचन तंत्र रोग',
  'Endocrinology': 'अंतःस्रावी रोग',
  'Urology': 'मूत्र रोग',
  'Dentistry': 'दंत चिकित्सा',
};

String doctorProfessionalLabel(String value, String languageCode) =>
    languageCode == 'hi'
        ? _doctorHindiLabels[value] ?? patientTranslation(value, languageCode)
        : value;

String doctorProfessionalValue(String? value, String languageCode) {
  final normalized = value?.trim() ?? '';
  if (normalized.isEmpty) return '';
  return doctorProfessionalLabel(normalized, languageCode);
}

String? doctorInitialSelection(String? value, List<String> options) {
  final normalized = value?.trim() ?? '';
  if (normalized.isEmpty) return null;
  return options.contains(normalized) ? normalized : 'Other';
}

String doctorInitialCustomValue(String? value, List<String> options) {
  final normalized = value?.trim() ?? '';
  if (normalized.isEmpty ||
      options.contains(normalized) && normalized != 'Other') {
    return '';
  }
  return normalized;
}

class DoctorProfessionalFields extends StatelessWidget {
  const DoctorProfessionalFields({
    required this.qualification,
    required this.specialization,
    required this.qualificationOtherController,
    required this.specializationOtherController,
    required this.languageCode,
    required this.onQualificationChanged,
    required this.onSpecializationChanged,
    super.key,
  });

  final String? qualification;
  final String? specialization;
  final TextEditingController qualificationOtherController;
  final TextEditingController specializationOtherController;
  final String languageCode;
  final ValueChanged<String?> onQualificationChanged;
  final ValueChanged<String?> onSpecializationChanged;

  String _text(String value) => doctorProfessionalLabel(value, languageCode);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            value: qualification,
            isExpanded: true,
            decoration: InputDecoration(labelText: _text('Qualification')),
            items: doctorQualifications
                .map(
                  (value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(_text(value)),
                  ),
                )
                .toList(),
            validator: (value) =>
                value == null ? _text('Select qualification') : null,
            onChanged: onQualificationChanged,
          ),
          if (qualification == 'Other') ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: qualificationOtherController,
              maxLength: 200,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: _text('Specify qualification'),
              ),
              validator: (value) => value?.trim().isNotEmpty == true
                  ? null
                  : _text('Enter the qualification.'),
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: specialization,
            isExpanded: true,
            decoration: InputDecoration(labelText: _text('Specialization')),
            items: doctorSpecializations
                .map(
                  (value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(_text(value)),
                  ),
                )
                .toList(),
            validator: (value) =>
                value == null ? _text('Select specialization') : null,
            onChanged: onSpecializationChanged,
          ),
          if (specialization == 'Other') ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: specializationOtherController,
              maxLength: 150,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: _text('Specify specialization'),
              ),
              validator: (value) => value?.trim().isNotEmpty == true
                  ? null
                  : _text('Enter the specialization.'),
            ),
          ],
        ],
      );
}
