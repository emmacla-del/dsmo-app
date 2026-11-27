// lib/screens/register2/register_summary.dart
// The review's rows and the wizard's draft, ported from react-web
// register-summary.ts and register-draft.ts (design/homepage-redesign).
//
// The draft: react-web keeps it in the tab's sessionStorage, so a reload
// keeps the answers and closing the tab drops them. On a phone the app's
// own storage plays that part (the app being closed by the system is the
// reload), and it is cleared once the registration is sent, as there.
// The password is never kept.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'register_data.dart';
import 'register_rules.dart';

class SummaryRow {
  final String label;
  final String value;
  final String? brief;
  const SummaryRow(this.label, this.value, [this.brief]);
}

/// The names the review shows for the chosen location and branch.
class RegNames {
  final String regionName, departmentName, subdivisionName, branchName;
  final String? branchNameEn;
  const RegNames({
    this.regionName = '',
    this.departmentName = '',
    this.subdivisionName = '',
    this.branchName = '',
    this.branchNameEn,
  });
}

String optionLabel(List<RegOption> options, String value, bool en) {
  for (final o in options) {
    if (o.value == value) return o.label(en);
  }
  return value;
}

/// One section's rows for the review (react-web summaryRows). [label] names
/// a step field by its message key.
List<SummaryRow> summaryRows(
  String step,
  RegForm s,
  RegNames names,
  String Function(String key) label,
  bool en,
) {
  SummaryRow? row(String l, String? v) {
    final t = (v ?? '').trim();
    return t.isEmpty ? null : SummaryRow(l, t);
  }

  List<SummaryRow> compact(List<SummaryRow?> rows) => rows.whereType<SummaryRow>().toList();

  switch (step) {
    case 'entityType':
      return compact([
        row(label('summaryEntityTypeLabel'),
            s.entityType == null ? '' : kEntityConfigs[s.entityType]!.title.of(en)),
      ]);
    case 'respondent':
      final r = s.respondent;
      final fullName = '${r.firstName.trim()} ${r.lastName.trim()}'.trim();
      final fn = r.function == kRespondentFunctionOther
          ? (r.functionOther.trim().isNotEmpty
              ? r.functionOther.trim()
              : optionLabel(kAllRespondentFunctionOptions, r.function, en))
          : (r.function.isNotEmpty ? optionLabel(kAllRespondentFunctionOptions, r.function, en) : '');
      return compact([
        row(label('summaryFullNameLabel'), fullName),
        row(label('functionLabel'), fn),
        row(label('professionalEmailLabel'), r.email),
        row(label('phone1Label'), r.phone1),
        row(label('phone2Label'), r.phone2),
      ]);
    case 'entityInfo':
      final type = s.entityType;
      if (type == null) return const [];
      final config = kEntityConfigs[type]!;
      return compact([
        for (final f in config.fields)
          if (isFieldVisible(f, s.entityData, config.fields))
            row(
              entityFieldLabel(f, s.entityData).of(en),
              () {
                final raw = s.entityData[f.key];
                if (f.kind == 'branch') {
                  if (raw == null || raw.isEmpty) return '';
                  return en && (names.branchNameEn ?? '').isNotEmpty ? names.branchNameEn : names.branchName;
                }
                if (f.options.isNotEmpty && raw != null && raw.isNotEmpty) {
                  return optionLabel(f.options, raw, en);
                }
                return raw;
              }(),
            ),
      ]);
    case 'location':
      return compact([
        row(label('regionLabel'), names.regionName),
        row(label('departmentLabel'), names.departmentName),
        row(label('subdivisionLabel'), names.subdivisionName),
        row(label('areaLabel'), s.area.isEmpty ? '' : optionLabel(kAreaOptions, s.area, en)),
      ]);
    case 'security':
      if (!isSecurityComplete(s)) return const [];
      return [SummaryRow(label('passwordLabel'), label('summaryPasswordValue'), label('summaryPasswordSet'))];
  }
  return const [];
}

/// The few values a collapsed section shows (react-web sectionSummary).
String sectionSummary(List<SummaryRow> rows, [int maxValues = 3]) => rows
    .map((r) => (r.brief ?? r.value).trim())
    .where((v) => v.isNotEmpty)
    .take(maxValues)
    .join(', ');

// ── Draft (register-draft.ts) ──────────────────────────────────────

const kRegisterDraftKey = 'camleap.register.draft.v1';
const kRegisterDraftVersion = 1;

class RegisterDraft {
  final int step;
  final RegForm form;
  final RegNames names;
  const RegisterDraft(this.step, this.form, this.names);

  Map<String, Object?> toJson() => {
        'version': kRegisterDraftVersion,
        'step': step,
        'entityType': form.entityType,
        'respondent': form.respondent.toJson(),
        'entityData': form.entityData,
        'regionId': form.regionId,
        'regionName': names.regionName,
        'departmentId': form.departmentId,
        'departmentName': names.departmentName,
        'subdivisionId': form.subdivisionId,
        'subdivisionName': names.subdivisionName,
        'area': form.area,
        'branchName': names.branchName,
        'branchNameEn': names.branchNameEn,
      };

  static RegisterDraft? parse(Object? raw) {
    if (raw is! Map || raw['version'] != kRegisterDraftVersion) return null;
    String str(Object? v) => v is String ? v : '';
    final type = raw['entityType'];
    final entityData = <String, String>{
      if (raw['entityData'] is Map)
        for (final e in (raw['entityData'] as Map).entries)
          if (e.value is String) '${e.key}': e.value as String,
    };
    final step = raw['step'] is int ? (raw['step'] as int).clamp(0, kRegistrationSteps.length - 1) : 0;
    return RegisterDraft(
      step,
      RegForm(
        entityType: type is String && kEntityConfigs.containsKey(type) ? type : null,
        respondent: RegRespondent.fromJson(raw['respondent'] is Map ? raw['respondent'] as Map : const {}),
        entityData: entityData,
        regionId: str(raw['regionId']),
        departmentId: str(raw['departmentId']),
        subdivisionId: str(raw['subdivisionId']),
        area: str(raw['area']),
      ),
      RegNames(
        regionName: str(raw['regionName']),
        departmentName: str(raw['departmentName']),
        subdivisionName: str(raw['subdivisionName']),
        branchName: str(raw['branchName']),
        branchNameEn: str(raw['branchNameEn']),
      ),
    );
  }
}

/// The furthest section a restored draft opens (react-web restoredReached).
int restoredReached(int savedStep, RegForm s) {
  final last = kRegistrationSteps.length - 1;
  var firstIncomplete = 0;
  while (firstIncomplete <= last && isSectionComplete(kRegistrationSteps[firstIncomplete], s)) {
    firstIncomplete++;
  }
  final v = savedStep > firstIncomplete - 1 ? savedStep : firstIncomplete - 1;
  return v.clamp(0, last);
}

/// Whether anything worth keeping has been entered.
bool draftHasData(RegForm s) {
  if (s.entityType != null) return true;
  if (s.respondent.toJson().values.any((v) => v.trim().isNotEmpty)) return true;
  if (s.entityData.values.any((v) => v.trim().isNotEmpty)) return true;
  if (s.regionId.isNotEmpty || s.departmentId.isNotEmpty || s.subdivisionId.isNotEmpty) return true;
  if (s.area.isNotEmpty) return true;
  return s.password.isNotEmpty || s.confirmPassword.isNotEmpty;
}

Future<RegisterDraft?> loadStoredDraft() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kRegisterDraftKey);
    if (raw == null) return null;
    return RegisterDraft.parse(jsonDecode(raw));
  } catch (_) {
    return null;
  }
}

Future<void> saveStoredDraft(RegisterDraft draft) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kRegisterDraftKey, jsonEncode(draft.toJson()));
  } catch (_) {}
}

Future<void> clearStoredDraft() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(kRegisterDraftKey);
  } catch (_) {}
}
