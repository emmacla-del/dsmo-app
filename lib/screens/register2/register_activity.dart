// lib/screens/register2/register_activity.dart
// The two activity questions of step 3, ported from react-web
// src/lib/register-activity.ts: « Secteur d'activité » is the form's own
// three answers; « Branche d'activité » is a row of the `sectors` table,
// whose `category` is the sector it belongs to.

import 'register_reference.dart';

const _sectorOfCategory = {
  'Primary': 'Primaire/ Primary',
  'Secondary': 'Secondaire/ Secondary',
  'Tertiary': 'Tertiaire/ Tertiary',
  'Public': 'Tertiaire/ Tertiary',
};

/// The form's sector for a branch, or null for a category it has no answer for.
String? sectorOfBranch(String? category) => category == null ? null : _sectorOfCategory[category];

/// Branches only some kinds of body can be in, keyed by the French name.
const _branchOnlyFor = {
  'Administration publique et défense': ['administration', 'ctd', 'projectProgram'],
  'Organismes extraterritoriaux': ['ong', 'projectProgram'],
};

/// The branches offered once a sector is chosen. Nothing until then.
List<RegBranch> branchesFor(List<RegBranch> branches, String? sector, String? entityType) {
  if (sector == null || sector.isEmpty) return const [];
  return branches.where((b) {
    if (sectorOfBranch(b.category) != sector) return false;
    final only = _branchOnlyFor[b.name];
    return only == null || (entityType != null && only.contains(entityType));
  }).toList();
}

/// [data] without its branch when that branch is no longer offered.
Map<String, String> dropUnofferedBranch(
    Map<String, String> data, List<RegBranch> branches, String? entityType) {
  final id = data['branchId'];
  if (id == null || id.isEmpty) return data;
  if (branchesFor(branches, data['activitySector'], entityType).any((b) => b.id == id)) return data;
  return Map.of(data)..remove('branchId');
}

/// A real calendar date written DD/MM/YYYY, from 1900 to today
/// (react-web onefop-validation.ts isValidDayMonthYear).
bool isValidDayMonthYear(String v, [DateTime? today]) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(v);
  if (m == null) return false;
  final day = int.parse(m[1]!), month = int.parse(m[2]!), year = int.parse(m[3]!);
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return false;
  return year >= 1900 && !date.isAfter(today ?? DateTime.now());
}
