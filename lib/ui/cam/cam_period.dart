// lib/ui/cam/cam_period.dart
// ══════════════════════════════════════════════════════════════
// react-web's helpers for naming a campaign period, a structure type and a
// date the way the respondent sees them (onefop-period-label.ts,
// respondent-identity.ts, campaigns.ts, douala-date.ts). Same rules, same
// words, so the phone and the site say the same thing.
// ══════════════════════════════════════════════════════════════

class _Period {
  final String kind; // quarter | semester | annual
  final String year;
  final int n;
  const _Period(this.kind, this.year, this.n);
}

_Period? _parsePeriod(String? code) {
  if (code == null || code.isEmpty) return null;
  final q = RegExp(r'^(?:QUARTERLY_)?(\d{4})[-_]T([1-4])(?:_\d+)?$').firstMatch(code);
  if (q != null) return _Period('quarter', q.group(1)!, int.parse(q.group(2)!));
  final s = RegExp(r'^SEMESTER_(\d{4})_S([12])(?:_\d+)?$').firstMatch(code);
  if (s != null) return _Period('semester', s.group(1)!, int.parse(s.group(2)!));
  final a = RegExp(r'^ANNUAL_(\d{4})_AN(?:_\d+)?$').firstMatch(code);
  if (a != null) return _Period('annual', a.group(1)!, 0);
  return null;
}

const _quarterFr = ['1er', '2e', '3e', '4e'];
const _semesterFr = ['1er', '2e'];
const _ordinalEn = ['1st', '2nd', '3rd', '4th'];

/// « 4e trimestre 2026 », « Q4 2026 », « Année 2026 »… An unknown code is
/// returned as is (react-web referencePeriodLabel).
String referencePeriodLabel(String? code, bool en) {
  final p = _parsePeriod(code);
  if (p == null) return code ?? '';
  if (p.kind == 'quarter') {
    return en ? 'Q${p.n} ${p.year}' : '${_quarterFr[p.n - 1]} trimestre ${p.year}';
  }
  if (p.kind == 'semester') {
    return en ? 'H${p.n} ${p.year}' : '${_semesterFr[p.n - 1]} semestre ${p.year}';
  }
  return en ? 'Year ${p.year}' : 'Année ${p.year}';
}

/// « pour le 4e trimestre 2026 » / "for the 4th quarter of 2026": the period
/// inside a sentence (react-web referencePeriodPhrases().forPeriod), or null
/// for an unknown code, so the caller falls back to general wording.
String? referencePeriodForPhrase(String? code, bool en) {
  final p = _parsePeriod(code);
  if (p == null) return null;
  if (en) {
    final noun = p.kind == 'quarter'
        ? 'the ${_ordinalEn[p.n - 1]} quarter of ${p.year}'
        : p.kind == 'semester'
            ? 'the ${_ordinalEn[p.n - 1]} half of ${p.year}'
            : 'the year ${p.year}';
    return 'for $noun';
  }
  if (p.kind == 'annual') return "pour l'année ${p.year}";
  final noun = p.kind == 'quarter'
      ? '${_quarterFr[p.n - 1]} trimestre ${p.year}'
      : '${_semesterFr[p.n - 1]} semestre ${p.year}';
  return 'pour le $noun';
}

/// « Campagne du 4e trimestre 2026 » (react-web referencePeriodPhrases.campaign).
String? _campaignOf(String? code, bool en) {
  final p = _parsePeriod(code);
  if (p == null) return null;
  if (en) {
    final noun = p.kind == 'quarter'
        ? 'the ${_ordinalEn[p.n - 1]} quarter of ${p.year}'
        : p.kind == 'semester'
            ? 'the ${_ordinalEn[p.n - 1]} half of ${p.year}'
            : 'the year ${p.year}';
    return 'Campaign for $noun';
  }
  if (p.kind == 'annual') return "Campagne de l'année ${p.year}";
  final noun = p.kind == 'quarter'
      ? '${_quarterFr[p.n - 1]} trimestre ${p.year}'
      : '${_semesterFr[p.n - 1]} semestre ${p.year}';
  return 'Campagne du $noun';
}

/// react-web formatCampaignDisplayName.
String formatCampaignDisplayName(String name) {
  if (name.isEmpty) return '—';
  if (name.contains('COLLECTE DES DONNEES SUR LES EMPLOIS') || name.contains('SECTEUR MODERNE')) {
    return 'Collecte des données sur les emplois (Secteur moderne)';
  }
  if (name.contains("DECLARATION SUR LA SITUATION DE LA MAIN D'OEUVRE") ||
      name.contains("MAIN D'OEUVRE")) {
    return "Déclaration sur la situation de la main d'œuvre (DSMO)";
  }
  if (name.length > 40 && name == name.toUpperCase()) {
    return name[0] + name.substring(1).toLowerCase();
  }
  return name;
}

/// The current campaign in words (react-web campaignPhrase).
String? campaignPhrase(Map<String, dynamic>? quarter, bool en) {
  if (quarter == null) return null;
  final code = quarter['code'] as String?;
  final phrase = _campaignOf(code, en);
  if (phrase != null) return phrase;
  final label = quarter['label'] as String?;
  if (label != null && label.isNotEmpty) return formatCampaignDisplayName(label);
  return code != null ? referencePeriodLabel(code, en) : null;
}

/// The rail's campaign line: « T4 2026 · clôture 31/12 » (react-web
/// formatCampaignLine in home/layout.tsx).
String? formatCampaignLine(Map<String, dynamic>? quarter, bool en) {
  if (quarter == null) return null;
  if (quarter['isOpen'] == false) return en ? 'Period closed' : 'Période fermée';
  var periodStr = '';
  final code = quarter['code'] as String?;
  if (code != null && code.isNotEmpty) {
    final m = RegExp(r'^(?:QUARTERLY_)?(\d{4})[-_]T([1-4])(?:_\d+)?$').firstMatch(code);
    periodStr = m != null
        ? (en ? 'Q${m.group(2)} ${m.group(1)}' : 'T${m.group(2)} ${m.group(1)}')
        : referencePeriodLabel(code, en);
  } else {
    periodStr = (quarter['label'] as String?) ?? '';
  }
  if (periodStr.isEmpty) return null;
  final deadline = DateTime.tryParse('${quarter['deadline'] ?? ''}');
  if (deadline == null) return periodStr;
  final d = deadline.toLocal();
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  return '$periodStr · ${en ? 'closes' : 'clôture'} $dd/$mm';
}

/// Company.entityType from the API to the schema key (react-web
/// parseCompanyEntityType).
String? parseCompanyEntityType(String? apiValue) {
  switch ((apiValue ?? '').toUpperCase()) {
    case 'ENTERPRISE':
    case 'ENTREPRISE':
      return 'enterprise';
    case 'COOPERATIVE':
      return 'cooperative';
    case 'CTD':
      return 'ctd';
    case 'ONG':
      return 'ong';
    case 'ADMINISTRATION':
      return 'administration';
    case 'PROJECT_PROGRAM':
      return 'projectProgram';
    case 'VOCATIONAL_TRAINING':
      return 'vocationalTraining';
  }
  return null;
}

const _entityLabels = {
  'enterprise': ('Entreprise', 'Enterprise'),
  'cooperative': ('Coopérative', 'Cooperative'),
  'ctd': ('Collectivité territoriale', 'Local authority'),
  'ong': ('ONG ou association', 'NGO or association'),
  'administration': ('Administration publique', 'Public administration'),
  'projectProgram': ('Projet ou programme', 'Project or programme'),
  'vocationalTraining': ('Centre de formation professionnelle', 'Vocational training centre'),
};

/// The respondent's structure type in words, or null when unknown
/// (react-web respondentTypeLabel).
String? respondentTypeLabel(String? entityType, bool en) {
  final key = parseCompanyEntityType(entityType);
  if (key == null) return null;
  final l = _entityLabels[key];
  return l == null ? key : (en ? l.$2 : l.$1);
}

/// The calendar date in Douala (UTC+1, no daylight saving): « 31/12/2026 »
/// (react-web formatDoualaDate). Null for a missing or unreadable value.
String? formatDoualaDate(Object? value) {
  final DateTime? d = value is DateTime ? value : DateTime.tryParse('${value ?? ''}');
  if (d == null) return null;
  final douala = d.toUtc().add(const Duration(hours: 1));
  final dd = douala.day.toString().padLeft(2, '0');
  final mm = douala.month.toString().padLeft(2, '0');
  return '$dd/$mm/${douala.year}';
}

/// « 31/12/2026 14:05 » in the device's time (react-web formatSubmissionDate).
String formatSubmissionDate(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.day)}/${two(l.month)}/${l.year} ${two(l.hour)}:${two(l.minute)}';
}
