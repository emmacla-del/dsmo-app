// lib/screens/register2/register_rules.dart
// The registration wizard's rules, ported from react-web (design/
// homepage-redesign): cameroon-phone.ts, password-strength.ts,
// register-constants.ts (visibility, pruning, resolvers),
// register-entity-sections.ts, register-completeness.ts,
// register-required.ts and register-date.ts. Same names, same logic.

import 'register_data.dart';

const kRegistrationSteps = ['entityType', 'respondent', 'entityInfo', 'location', 'security', 'review'];

// ── Phone (cameroon-phone.ts) ───────────────────────────────────────

String normalizeCameroonPhone(String? raw) {
  final digits = (raw ?? '').replaceAll(RegExp(r'[\s.\-()]'), '').replaceFirst(RegExp(r'^\+'), '');
  if (RegExp(r'^00237\d{9}$').hasMatch(digits)) return digits.substring(5);
  if (RegExp(r'^237\d{9}$').hasMatch(digits)) return digits.substring(3);
  return digits;
}

bool isValidCameroonPhone(String? raw) =>
    RegExp(r'^[26]\d{8}$').hasMatch(normalizeCameroonPhone(raw));

// ── Password (password-strength.ts) ─────────────────────────────────

const kPasswordMinLength = 8;
const kPasswordMinStrength = 0.35;

double passwordStrength(String p) {
  if (p.isEmpty) return 0;
  var s = 0.0;
  if (p.length >= 8) s += 0.25;
  if (p.length >= 12) s += 0.15;
  if (RegExp(r'[A-Z]').hasMatch(p)) s += 0.2;
  if (RegExp(r'[0-9]').hasMatch(p)) s += 0.2;
  if (RegExp(r'[!@#$%^&*]').hasMatch(p)) s += 0.2;
  return s.clamp(0, 1).toDouble();
}

/// weak | medium | strong | veryStrong
String passwordStrengthBand(double score) {
  if (score < 0.35) return 'weak';
  if (score < 0.65) return 'medium';
  if (score < 0.9) return 'strong';
  return 'veryStrong';
}

/// required | tooShort | tooWeak, or null when the password is acceptable.
String? validatePassword(String p) {
  if (p.isEmpty) return 'required';
  if (p.length < 8) return 'tooShort';
  if (passwordStrength(p) < 0.35) return 'tooWeak';
  return null;
}

Map<String, bool> passwordRuleChecks(String p) => {
      'length': p.length >= 8,
      'uppercase': RegExp(r'[A-Z]').hasMatch(p),
      'digit': RegExp(r'[0-9]').hasMatch(p),
      'special': RegExp(r'[!@#$%^&*]').hasMatch(p),
    };

// ── Dates (register-date.ts): stored DD/MM/YYYY ─────────────────────

String dateForCalendar(String? v) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(v ?? '');
  return m == null ? '' : '${m[3]}-${m[2]}-${m[1]}';
}

String dateFromCalendar(String v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  return m == null ? '' : '${m[3]}/${m[2]}/${m[1]}';
}

/// The years a year question offers: this year down to 1900, a stored value
/// outside that range kept first (year-options.ts).
List<String> yearOptions(String? current, [DateTime? now]) {
  final years = [for (var y = (now ?? DateTime.now()).year; y >= 1900; y--) '$y'];
  final kept = (current ?? '').trim();
  if (kept.isNotEmpty && !years.contains(kept)) years.insert(0, kept);
  return years;
}

// ── Entity fields (register-constants.ts) ───────────────────────────

/// The backend's entity type (RegisterCompanyDto.entityType).
String entityApiValue(String type) => const {
      'enterprise': 'ENTREPRISE',
      'cooperative': 'COOPERATIVE',
      'ctd': 'CTD',
      'ong': 'ONG',
      'administration': 'ADMINISTRATION',
      'projectProgram': 'PROJECT_PROGRAM',
      'vocationalTraining': 'VOCATIONAL_TRAINING',
    }[type]!;

bool isFieldVisible(RegField f, Map<String, String> data, [List<RegField>? all]) {
  if (f.dependsOn == null) return true;
  if (data[f.dependsOn] != f.dependsValue) return false;
  if (all != null) {
    for (final p in all) {
      if (p.key == f.dependsOn) return isFieldVisible(p, data, all);
    }
  }
  return true;
}

const _ppKind = {
  'Projet/ Project': ('du projet', 'of the project'),
  'Programme/ Program': ('du programme', 'of the programme'),
  'Structure sous-tutelle/ Structure under supervision': ('de la structure', 'of the structure'),
};

/// A field's label; a project's name follows its type of entity
/// (react-web entityFieldLabel, pp-nature-wording.ts).
RegText entityFieldLabel(RegField f, Map<String, String> data) {
  if (f.key != 'projectProgramName') return f.label;
  final w = _ppKind[data['projectNature']] ?? ('du projet ou du programme', 'of the project or programme');
  return RegText('Nom ${w.$1}', 'Name ${w.$2}');
}

/// Keeps only the values the new type also declares.
Map<String, String> pruneEntityDataForType(Map<String, String> data, String nextType) {
  final keep = {for (final f in kEntityConfigs[nextType]!.fields) f.key};
  return {for (final e in data.entries) if (keep.contains(e.key)) e.key: e.value};
}

/// The values to send: the type's own fields whose gate is open.
Map<String, String> visibleEntityDataForType(Map<String, String> data, String type) {
  final fields = kEntityConfigs[type]!.fields;
  return {
    for (final f in fields)
      if (data[f.key] != null && isFieldVisible(f, data, fields)) f.key: data[f.key]!,
  };
}

String resolveCompanyName(Map<String, String> d, String fallback) {
  for (final k in ['companyName', 'cooperativeName', 'ctdName', 'ngoName', 'centerName', 'administrationName', 'projectProgramName']) {
    final v = d[k];
    if (v != null && v.trim().isNotEmpty) return v;
  }
  return fallback;
}

String resolveAddress(Map<String, String> d) {
  for (final k in ['address', 'cooperativeHeadOffice']) {
    final v = d[k];
    if (v != null && v.trim().isNotEmpty) return v;
  }
  return '';
}

String resolveMainActivity(Map<String, String> d, String? type) {
  if (type == 'vocationalTraining') return 'Formation professionnelle';
  for (final k in ['mainActivity', 'mainMission']) {
    final v = d[k];
    if (v != null && v.trim().isNotEmpty) return v;
  }
  return '';
}

// ── Field groups (register-entity-sections.ts) ──────────────────────

const _layout = <String, List<(RegText, List<String>)>>{
  'enterprise': [
    (RegText('Identité juridique', 'Legal identity'), ['companyName', 'legalStatus']),
    (RegText('Fiscalité et affiliation', 'Tax and social security'), ['taxNumber', 'cnpsNumber']),
    (RegText('Capital et rattachement', 'Capital and parent company'), ['socialCapital', 'parentCompany']),
    (RegText('Activité économique', 'Economic activity'), ['mainActivity', 'activitySector', 'branchId', 'secondaryActivity']),
    (RegText('Siège social et contact', 'Registered office and contact'), ['address', 'phone', 'phone2', 'poBox']),
  ],
  'cooperative': [
    (RegText('Identité de la coopérative', 'Cooperative identity'), ['cooperativeName', 'cooperativeType', 'yearOfCreation', 'taxNumber', 'cnpsNumber']),
    (RegText('Activité', 'Activity'), ['mainActivity', 'activitySector', 'branchId']),
    (RegText('Siège social et contact', 'Registered office and contact'), ['cooperativeHeadOffice', 'phone', 'phone2', 'poBox']),
  ],
  'ctd': [
    (RegText('Identification de la CTD', 'RLA identification'), ['ctdType', 'ctdName', 'yearOfCreation', 'taxNumber', 'cnpsNumber']),
    (RegText('Activité', 'Activity'), ['activitySector', 'branchId']),
    (RegText('Siège et contact', 'Head office and contact'), ['address', 'phone', 'phone2', 'poBox']),
  ],
  'ong': [
    (RegText('Enregistrement et mission', 'Registration and mission'), ['ngoName', 'registrationNumber', 'taxNumber', 'cnpsNumber', 'yearOfCreation', 'mainMission']),
    (RegText('Activité', 'Activity'), ['activitySector', 'branchId']),
    (RegText('Siège social et contact', 'Registered office and contact'), ['address', 'phone', 'phone2', 'poBox']),
  ],
  'administration': [
    (RegText('Identification administrative', 'Administrative identity'), ['administrationName', 'sigle', 'mainMission']),
    (RegText('Activité', 'Activity'), ['activitySector', 'branchId']),
    (RegText('Siège et contact', 'Head office and contact'), ['address', 'phone', 'phone2', 'poBox']),
  ],
  'projectProgram': [
    (RegText('Identification', 'Identification'), ['projectNature', 'projectProgramName', 'sigle', 'mainMission']),
    (RegText('Activité', 'Activity'), ['activitySector', 'branchId']),
    (RegText('Siège et contact', 'Head office and contact'), ['address', 'phone', 'phone2', 'poBox']),
  ],
  'vocationalTraining': [
    (RegText('Identification du centre', 'Centre identification'), ['centerName', 'sigle', 'taxNumber', 'cnpsNumber', 'cfpType', 'educationSystem', 'yearOfCreation']),
    (RegText('Situation opérationnelle', 'Operational status'), ['functionalStatus', 'nonFunctionalReason', 'nonFunctionalReasonOther']),
    (RegText('Agrément de fonctionnement', 'Operating authorization'), ['authorizationStatus', 'authorizationYear', 'authorizationOrderNumber', 'authorizationOrderDate']),
    (RegText('Localisation et contact', 'Location and contact'), ['address', 'phone', 'phone2', 'poBox']),
    (RegText('Promoteur / Directeur', 'Promoter / Director'), ['promoterName', 'promoterSex', 'promoterPhone1', 'promoterPhone2']),
  ],
};

class RegFieldGroup {
  final RegText title;
  final List<RegField> fields;
  const RegFieldGroup(this.title, this.fields);
}

List<RegFieldGroup> entityFieldGroups(String type, Map<String, String> data) {
  final config = kEntityConfigs[type]!;
  bool visible(RegField f) => isFieldVisible(f, data, config.fields);
  final groups = <RegFieldGroup>[];
  final placed = <String>{};
  for (final (title, keys) in _layout[type]!) {
    final fields = config.fields.where((f) => keys.contains(f.key) && visible(f)).toList();
    if (fields.isEmpty) continue;
    placed.addAll(fields.map((f) => f.key));
    groups.add(RegFieldGroup(title, fields));
  }
  final rest = config.fields.where((f) => !placed.contains(f.key) && visible(f)).toList();
  if (rest.isNotEmpty) {
    groups.add(RegFieldGroup(const RegText('Informations complémentaires', 'Additional information'), rest));
  }
  return groups;
}

/// The required fields, by group (the section's main part).
List<RegFieldGroup> requiredEntityGroups(String type, Map<String, String> data) => [
      for (final g in entityFieldGroups(type, data))
        if (g.fields.any((f) => f.required)) RegFieldGroup(g.title, g.fields.where((f) => f.required).toList()),
    ];

/// The optional fields, in one list after the required ones.
List<RegField> optionalEntityFields(String type, Map<String, String> data) =>
    [for (final g in entityFieldGroups(type, data)) ...g.fields.where((f) => !f.required)];

// ── State and completeness (register-completeness.ts) ──────────────

class RegRespondent {
  final String firstName, lastName, function, functionOther, email, phone1, phone2;
  const RegRespondent({
    this.firstName = '',
    this.lastName = '',
    this.function = '',
    this.functionOther = '',
    this.email = '',
    this.phone1 = '',
    this.phone2 = '',
  });
  RegRespondent copyWith({String? firstName, String? lastName, String? function, String? functionOther, String? email, String? phone1, String? phone2}) =>
      RegRespondent(
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        function: function ?? this.function,
        functionOther: functionOther ?? this.functionOther,
        email: email ?? this.email,
        phone1: phone1 ?? this.phone1,
        phone2: phone2 ?? this.phone2,
      );
  Map<String, String> toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'function': function,
        'functionOther': functionOther,
        'email': email,
        'phone1': phone1,
        'phone2': phone2,
      };
  factory RegRespondent.fromJson(Map m) => RegRespondent(
        firstName: '${m['firstName'] ?? ''}',
        lastName: '${m['lastName'] ?? ''}',
        function: '${m['function'] ?? ''}',
        functionOther: '${m['functionOther'] ?? ''}',
        email: '${m['email'] ?? ''}',
        phone1: '${m['phone1'] ?? ''}',
        phone2: '${m['phone2'] ?? ''}',
      );
}

/// idle | loading | error | empty | ready
typedef SubdivisionsStatus = String;

class RegForm {
  final String? entityType;
  final RegRespondent respondent;
  final bool? emailAvailable;
  final Map<String, String> entityData;
  final String regionId, departmentId, subdivisionId, area;
  final SubdivisionsStatus subdivisionsStatus;
  final String password, confirmPassword;
  const RegForm({
    this.entityType,
    this.respondent = const RegRespondent(),
    this.emailAvailable,
    this.entityData = const {},
    this.regionId = '',
    this.departmentId = '',
    this.subdivisionId = '',
    this.area = '',
    this.subdivisionsStatus = 'idle',
    this.password = '',
    this.confirmPassword = '',
  });
}

bool _filled(String? v) => v != null && v.trim().isNotEmpty;
bool _invalidPhone(String? v) => _filled(v) && !isValidCameroonPhone(v);

bool isPlausibleEmail(String v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim());

bool isRespondentComplete(RegForm s) {
  final r = s.respondent;
  if (!_filled(r.firstName) || !_filled(r.lastName) || !_filled(r.function)) return false;
  if (r.function == kRespondentFunctionOther && !_filled(r.functionOther)) return false;
  if (!_filled(r.email) || !_filled(r.phone1)) return false;
  if (!isPlausibleEmail(r.email)) return false;
  if (_invalidPhone(r.phone1) || _invalidPhone(r.phone2)) return false;
  return s.emailAvailable != false;
}

bool isEntityInfoComplete(RegForm s) {
  final type = s.entityType;
  if (type == null) return false;
  final fields = kEntityConfigs[type]!.fields;
  for (final f in fields) {
    if (!f.required || !isFieldVisible(f, s.entityData, fields)) continue;
    if (!_filled(s.entityData[f.key])) return false;
  }
  for (final f in fields) {
    if (f.kind != 'tel' || !isFieldVisible(f, s.entityData, fields)) continue;
    if (_invalidPhone(s.entityData[f.key])) return false;
  }
  return true;
}

bool isLocationComplete(RegForm s) =>
    _filled(s.regionId) && _filled(s.departmentId) && _filled(s.area) && _filled(s.subdivisionId);

bool isSecurityComplete(RegForm s) =>
    s.password.length >= kPasswordMinLength &&
    passwordStrength(s.password) >= kPasswordMinStrength &&
    s.password == s.confirmPassword;

bool isSectionComplete(String step, RegForm s) => switch (step) {
      'entityType' => s.entityType != null,
      'respondent' => isRespondentComplete(s),
      'entityInfo' => isEntityInfoComplete(s),
      'location' => isLocationComplete(s),
      'security' => isSecurityComplete(s),
      _ => false,
    };

// ── Required fields (register-required.ts) ─────────────────────────

class RequiredFieldRef {
  final String id;
  final String name;
  final bool filled;
  const RequiredFieldRef(this.id, this.name, this.filled);
}

/// The section's required fields, in screen order. [label] names a step
/// field by its message key (e.g. 'firstNameLabel'); [entityLabel] names an
/// entity field.
List<RequiredFieldRef> requiredFieldsFor(
  String step,
  RegForm s,
  String Function(String key) label,
  String Function(RegField f) entityLabel,
) {
  RequiredFieldRef ref(String id, String name, String? v) => RequiredFieldRef(id, name, _filled(v));
  final typeRef = RequiredFieldRef('reg-entity-type', label('stepEntityType'), s.entityType != null);
  switch (step) {
    case 'entityType':
      return [typeRef];
    case 'respondent':
      final r = s.respondent;
      return [
        ref('reg-first-name', label('firstNameLabel'), r.firstName),
        ref('reg-last-name', label('lastNameLabel'), r.lastName),
        ref('reg-function', label('functionLabel'), r.function),
        if (r.function == kRespondentFunctionOther)
          ref('reg-function-other', label('functionOtherLabel'), r.functionOther),
        ref('reg-email', label('professionalEmailLabel'), r.email),
        ref('reg-phone1', label('phone1Label'), r.phone1),
      ];
    case 'entityInfo':
      final type = s.entityType;
      if (type == null) return [typeRef];
      final fields = kEntityConfigs[type]!.fields;
      return [
        for (final f in fields)
          if (f.required && isFieldVisible(f, s.entityData, fields))
            ref('reg-entity-${f.key}', entityLabel(f), s.entityData[f.key]),
      ];
    case 'location':
      return [
        ref('reg-region', label('regionLabel'), s.regionId),
        ref('reg-department', label('departmentLabel'), s.departmentId),
        if (s.subdivisionsStatus != 'empty') ref('reg-subdivision', label('subdivisionLabel'), s.subdivisionId),
        ref('reg-area', label('areaLabel'), s.area),
      ];
    case 'security':
      return [
        ref('reg-password', label('passwordLabel'), s.password),
        ref('reg-confirm-password', label('confirmPasswordLabel'), s.confirmPassword),
      ];
  }
  return const [];
}

/// What the missing-fields prompt lists: a department is not reported
/// before a region, nor a subdivision before a department.
List<RequiredFieldRef> missingFieldsToReport(
  String step,
  RegForm s,
  String Function(String key) label,
  String Function(RegField f) entityLabel,
) {
  final missing = requiredFieldsFor(step, s, label, entityLabel).where((f) => !f.filled).toList();
  if (step != 'location') return missing;
  return missing
      .where((f) =>
          !(f.id == 'reg-department' && s.regionId.isEmpty) &&
          !(f.id == 'reg-subdivision' && s.departmentId.isEmpty))
      .toList();
}

// ── The rail (register-rail.ts) ────────────────────────────────────

/// done | current | currentComplete | revealed | locked
String railItemState(int index, int current, int reached, List<bool> completed) {
  if (index > reached) return 'locked';
  if (index == current) return completed[index] ? 'currentComplete' : 'current';
  return completed[index] ? 'done' : 'revealed';
}

/// Where a restored draft lands: the first revealed section not complete.
int firstIncompleteWithin(int reached, bool Function(String step) isComplete) {
  for (var i = 0; i <= reached && i < kRegistrationSteps.length; i++) {
    if (!isComplete(kRegistrationSteps[i])) return i;
  }
  return reached;
}
