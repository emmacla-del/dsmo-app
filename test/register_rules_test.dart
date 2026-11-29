// The registration wizard's rules (lib/screens/register2), checked against
// the cases react-web's own tests pin down (register-completeness.test.ts,
// register-required.test.ts, register-constants.test.ts,
// register-entity-sections.test.ts).
import 'package:flutter_test/flutter_test.dart';

import 'package:dsmo_app/screens/register2/register_data.dart';
import 'package:dsmo_app/screens/register2/register_rules.dart';
import 'package:dsmo_app/screens/register2/register_summary.dart';

String _label(String key) => key;
String _entityLabel(RegField f) => f.label.fr;

const _respondent = RegRespondent(
  firstName: 'Awa',
  lastName: 'Ngono',
  function: 'Directeur Général',
  email: 'awa@acme.cm',
  phone1: '677123456',
);

/// Every required field of a type, filled (gates opened as needed).
Map<String, String> _requiredOnly(String type) {
  final fields = kEntityConfigs[type]!.fields;
  final data = <String, String>{};
  for (final f in fields) {
    if (f.dependsOn != null) continue;
    if (!f.required) continue;
    data[f.key] = f.kind == 'tel'
        ? '677000000'
        : f.options.isNotEmpty
            ? f.options.first.value
            : 'x';
  }
  // Gates whose first option opens dependents: fill what is now visible.
  for (final f in fields) {
    if (f.required && isFieldVisible(f, data, fields) && !data.containsKey(f.key)) {
      data[f.key] = f.kind == 'tel' ? '677000000' : (f.options.isNotEmpty ? f.options.first.value : 'x');
    }
  }
  return data;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the six steps, in order', () {
    expect(kRegistrationSteps,
        ['entityType', 'respondent', 'entityInfo', 'location', 'security', 'review']);
  });

  test('Cameroon phones: 9 digits starting 2 or 6, +237 and 00237 accepted', () {
    expect(isValidCameroonPhone('677123456'), isTrue);
    expect(isValidCameroonPhone('+237 677 12 34 56'), isTrue);
    expect(isValidCameroonPhone('00237677123456'), isTrue);
    expect(isValidCameroonPhone('233123456'), isTrue);
    expect(isValidCameroonPhone('777123456'), isFalse);
    expect(isValidCameroonPhone('67712345'), isFalse);
  });

  test('password: length, strength and the rule checks agree', () {
    expect(validatePassword(''), 'required');
    expect(validatePassword('abc'), 'tooShort');
    expect(validatePassword('abcdefgh'), 'tooWeak');
    expect(validatePassword('Abcdefg1'), isNull);
    expect(passwordRuleChecks('Abcdefg1!'), {'length': true, 'uppercase': true, 'digit': true, 'special': true});
    expect(passwordStrengthBand(passwordStrength('Abcdefghijk1!')), 'veryStrong');
  });

  test('respondent: Autre requires the typed job; a taken email blocks', () {
    const s = RegForm(respondent: _respondent);
    expect(isRespondentComplete(s), isTrue);
    final other = RegForm(respondent: _respondent.copyWith(function: kRespondentFunctionOther));
    expect(isRespondentComplete(other), isFalse);
    expect(isRespondentComplete(RegForm(respondent: _respondent.copyWith(function: kRespondentFunctionOther, functionOther: 'Comptable'))), isTrue);
    expect(isRespondentComplete(const RegForm(respondent: _respondent, emailAvailable: false)), isFalse);
    expect(isRespondentComplete(RegForm(respondent: _respondent.copyWith(phone2: '12'))), isFalse);
    expect(isRespondentComplete(RegForm(respondent: _respondent.copyWith(email: 'awa@'))), isFalse);
  });

  test('filling only the required fields completes section 3, for every type', () {
    for (final type in kEntityConfigs.keys) {
      final s = RegForm(entityType: type, entityData: _requiredOnly(type));
      expect(isEntityInfoComplete(s), isTrue, reason: type);
    }
  });

  test('CNPS is required for five types and absent for the other two', () {
    for (final type in ['enterprise', 'cooperative', 'ctd', 'ong', 'vocationalTraining']) {
      final f = kEntityConfigs[type]!.fields.firstWhere((f) => f.key == 'cnpsNumber');
      expect(f.required, isTrue, reason: type);
    }
    for (final type in ['administration', 'projectProgram']) {
      expect(kEntityConfigs[type]!.fields.any((f) => f.key == 'cnpsNumber'), isFalse, reason: type);
    }
  });

  test('a required field behind a closed gate is not required', () {
    final data = _requiredOnly('vocationalTraining')..['authorizationStatus'] = 'Non/ No';
    data.remove('authorizationYear');
    data.remove('authorizationOrderNumber');
    data.remove('authorizationOrderDate');
    expect(isEntityInfoComplete(RegForm(entityType: 'vocationalTraining', entityData: data)), isTrue);
  });

  test('location: a department is not reported before a region', () {
    const s = RegForm();
    final missing = missingFieldsToReport('location', s, _label, _entityLabel).map((f) => f.id).toList();
    expect(missing, ['reg-region', 'reg-area']);
    const noSubs = RegForm(regionId: 'r', departmentId: 'd', area: 'Urbain', subdivisionsStatus: 'empty');
    expect(missingFieldsToReport('location', noSubs, _label, _entityLabel), isEmpty);
    expect(isLocationComplete(noSubs), isFalse);
  });

  test('pruning keeps the shared fields and drops the old type\'s own', () {
    final pruned = pruneEntityDataForType(
        {'companyName': 'ACME', 'address': 'Bastos', 'phone': '677000000'}, 'ong');
    expect(pruned, {'address': 'Bastos', 'phone': '677000000'});
  });

  test('a closed gate drops its children, grandchildren included, from what is sent', () {
    final sent = visibleEntityDataForType({
      'centerName': 'CFP',
      'functionalStatus': 'Fonctionnelle',
      'nonFunctionalReason': 'Autres',
      'nonFunctionalReasonOther': 'x',
    }, 'vocationalTraining');
    expect(sent.keys, ['centerName', 'functionalStatus']);
  });

  test('every declared field is placed in a named group', () {
    for (final type in kEntityConfigs.keys) {
      final all = <String, String>{
        for (final f in kEntityConfigs[type]!.fields)
          if (f.dependsOn != null) f.dependsOn!: f.dependsValue!,
      };
      final groups = entityFieldGroups(type, all);
      expect(groups.any((g) => g.title.fr == 'Informations complémentaires'), isFalse, reason: type);
    }
  });

  test('a project\'s name follows its type of entity', () {
    final f = kEntityConfigs['projectProgram']!.fields.firstWhere((f) => f.key == 'projectProgramName');
    expect(entityFieldLabel(f, {'projectNature': 'Programme/ Program'}).fr, 'Nom du programme');
    expect(entityFieldLabel(f, const {}).fr, 'Nom du projet ou du programme');
  });

  test('a draft round-trips and lands on the first unfinished section', () {
    const s = RegForm(entityType: 'enterprise', respondent: _respondent, entityData: {'companyName': 'ACME'});
    const draft = RegisterDraft(2, s, RegNames(regionName: 'Centre'));
    final back = RegisterDraft.parse(draft.toJson())!;
    expect(back.form.entityType, 'enterprise');
    expect(back.form.respondent.email, 'awa@acme.cm');
    expect(back.names.regionName, 'Centre');
    expect(restoredReached(back.step, back.form), 2);
    expect(draftHasData(const RegForm()), isFalse);
  });

  test('the review names the function and hides the password', () {
    final rows = summaryRows('respondent', const RegForm(respondent: _respondent), const RegNames(), _label, false);
    expect(rows.map((r) => r.value), contains('Directeur Général'));
    expect(summaryRows('security', const RegForm(password: 'Abcdefg1', confirmPassword: 'x'), const RegNames(), _label, false), isEmpty);
  });
}
