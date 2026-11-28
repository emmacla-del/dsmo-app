// lib/screens/onefop/modern_jobs/mj_navigation.dart
// ══════════════════════════════════════════════════════════════
// Pure navigation rules of the Modern Jobs wizard, ported from react-web:
//   - wizard-rail-gate.ts (N2 rail gating, N3 restored position);
//   - wizard-navigation.ts preliminaryQuizSlot;
//   - onefop-section-title.ts and pp-nature-wording.ts (how a section is
//     named in the rail and on the review page).
// No widgets, no controller: unit-tested in test/modern_jobs_shell_test.dart.
//
// The gate mirrors Continue, which never leaves an incomplete section:
//   - a step at or before the current one is always reachable (going back);
//   - going forward reaches up to and including the FIRST incomplete step
//     (an incomplete section, or the preliminary quiz while unanswered);
//   - anything after that step is locked.
// ══════════════════════════════════════════════════════════════

/// A place in the section sequence the rail can send the respondent to:
/// a section, or the preliminary quiz (react-web WizardStep).
class MjStep {
  final bool isQuiz;
  final int index;
  const MjStep.section(this.index) : isQuiz = false;
  const MjStep.quiz()
      : isQuiz = true,
        index = -1;

  @override
  bool operator ==(Object other) =>
      other is MjStep && other.isQuiz == isQuiz && other.index == index;
  @override
  int get hashCode => Object.hash(isQuiz, index);
  @override
  String toString() => isQuiz ? 'quiz' : 'section($index)';
}

/// What the gate knows (react-web RailGateModel).
class MjGateModel {
  /// One entry per section: whether it passes the check Continue uses.
  final List<bool> sectionComplete;

  /// The section the preliminary quiz follows, or null when no quiz applies.
  final int? quizAfterIndex;

  /// Whether the preliminary quiz is answered (ignored without a quiz).
  final bool quizComplete;

  const MjGateModel({
    required this.sectionComplete,
    required this.quizAfterIndex,
    required this.quizComplete,
  });
}

/// Position of a step: section i at 2i, the quiz at 2q + 1.
int mjStepOrdinal(MjStep step, int? quizAfterIndex) {
  if (step.isQuiz) return quizAfterIndex == null ? 0 : 2 * quizAfterIndex + 1;
  return 2 * step.index;
}

/// The first incomplete step in sequence order, or null when all are complete.
MjStep? mjFirstIncompleteStep(MjGateModel m) {
  final sectionIndex = m.sectionComplete.indexWhere((c) => !c);
  final quizBlocks = m.quizAfterIndex != null && !m.quizComplete;
  if (sectionIndex == -1) return quizBlocks ? const MjStep.quiz() : null;
  if (quizBlocks &&
      mjStepOrdinal(const MjStep.quiz(), m.quizAfterIndex) < 2 * sectionIndex) {
    return const MjStep.quiz();
  }
  return MjStep.section(sectionIndex);
}

/// The step that locks [target] from [current], or null when it can be
/// reached. [current] is null on the review stage and when restoring.
MjStep? mjRailLock(MjGateModel m, MjStep target, MjStep? current) {
  if (target.isQuiz && m.quizAfterIndex == null) return null;
  final targetOrdinal = mjStepOrdinal(target, m.quizAfterIndex);
  if (current != null && mjStepOrdinal(current, m.quizAfterIndex) >= targetOrdinal) {
    return null;
  }
  final blocker = mjFirstIncompleteStep(m);
  if (blocker == null) return null;
  return targetOrdinal > mjStepOrdinal(blocker, m.quizAfterIndex) ? blocker : null;
}

/// Where a jump to [target] lands: the target, or the step that locks it.
MjStep mjGatedStep(MjGateModel m, MjStep target, MjStep? current) =>
    mjRailLock(m, target, current) ?? target;

/// Where the preliminary quiz sits: right after the section whose id starts
/// with "section1" (section1_entreprise, section1_projectProgram…). Null
/// when there is none or it is the last section.
({int previous, int next})? mjPreliminaryQuizSlot(List<String> sectionIds) {
  final re = RegExp(r'^section1(?![0-9])', caseSensitive: false);
  final idx = sectionIds.indexWhere(re.hasMatch);
  if (idx == -1 || idx + 1 >= sectionIds.length) return null;
  return (previous: idx, next: idx + 1);
}

// ── Section names (onefop-section-title.ts, pp-nature-wording.ts) ──

/// « Section 4. Details sur les resencements… » from the AST's capitals.
String mjFormatSectionTitle(String rawTitle, int index) {
  if (rawTitle.isEmpty) return 'Section $index';
  var cleaned = rawTitle
      .replaceFirst(RegExp(r'^section\s+\d+\s*[.:-]?\s*', caseSensitive: false), '')
      .trim();
  if (cleaned.isEmpty) cleaned = rawTitle;
  cleaned = cleaned.toLowerCase();
  cleaned = cleaned[0].toUpperCase() + cleaned.substring(1);
  cleaned = cleaned
      .replaceAllMapped(RegExp(r'\bctd\b', caseSensitive: false), (_) => 'CTD')
      .replaceAllMapped(RegExp(r'\bong\b', caseSensitive: false), (_) => 'ONG')
      .replaceAllMapped(RegExp(r'\bngos?\b', caseSensitive: false),
          (m) => m[0]!.toUpperCase().replaceFirst(RegExp(r'S$'), 's'))
      .replaceAllMapped(RegExp(r'\bminefop\b', caseSensitive: false), (_) => 'MINEFOP')
      .replaceAllMapped(RegExp(r'\bonefop\b', caseSensitive: false), (_) => 'ONEFOP')
      .replaceAllMapped(RegExp(r'\bdsmo\b', caseSensitive: false), (_) => 'DSMO');
  return 'Section $index. $cleaned';
}

/// The same title without its « Section N. » prefix.
String mjSectionTitleWithoutNumber(String rawTitle, int index) =>
    mjFormatSectionTitle(rawTitle, index).replaceFirst(RegExp(r'^Section\s+\d+\.\s*'), '');

const _shortNavTitles = <String, ({String fr, String en})>{
  'section3_projectProgram': (fr: 'Emploi et travail', en: 'Employment and labour'),
  'section4_projectProgram':
      (fr: 'Recensements et recrutements', en: 'Headcount and recruitment'),
};

/// project | programme | structure | generic, from PP_S1Q01's stored value.
String mjPpNatureKind(Object? value) => switch (value) {
      'Projet/ Project' => 'project',
      'Programme/ Program' => 'programme',
      'Structure sous-tutelle/ Structure under supervision' => 'structure',
      _ => 'generic',
    };

String _ppOf(String kind, bool en) => switch (kind) {
      'project' => en ? 'of the project' : 'du projet',
      'programme' => en ? 'of the programme' : 'du programme',
      'structure' => en ? 'of the structure' : 'de la structure',
      _ => en ? 'of the project or programme' : 'du projet ou du programme',
    };

/// « Identification du projet » (ppIdentificationTitle).
String mjPpIdentificationTitle(String kind, bool en) => 'Identification ${_ppOf(kind, en)}';

/// « Renseignements sur le projet » (ppInformationTitle).
String mjPpInformationTitle(String kind, bool en) => switch (kind) {
      'programme' => en ? 'Programme information' : 'Renseignements sur le programme',
      'structure' => en ? 'Structure information' : 'Renseignements sur la structure',
      _ => en ? 'Project information' : 'Renseignements sur le projet',
    };

/// The name a section carries where it is navigated rather than answered:
/// the rail, the review list (react-web sectionNavTitle).
String mjSectionNavTitle(
  String sectionId,
  String rawTitle,
  int index,
  bool en,
  Map<String, dynamic>? data,
) {
  if (sectionId == 'section1_projectProgram') {
    return mjPpIdentificationTitle(mjPpNatureKind(data?['PP_S1Q01']), en);
  }
  if (sectionId == 'section2_projectProgram') {
    return mjPpInformationTitle(mjPpNatureKind(data?['PP_S1Q01']), en);
  }
  final short = _shortNavTitles[sectionId];
  if (short != null) return en ? short.en : short.fr;
  return mjSectionTitleWithoutNumber(rawTitle, index);
}

// ── Section 1's four cards (Section1ThematicRenderer.tsx) ──

const _activityIds = {
  'S1Q06', 'S1Q07', 'S1Q08', 'S1Q10', 'S1Q11', 'S1Q12',
  'COOP_S1Q07', 'COOP_S1Q08', 'COOP_S1Q09', 'COOP_S1Q11', 'COOP_S1Q12',
  'CTD_S1Q07', 'CTD_S1Q08', 'CTD_S1Q09', 'CTD_S1Q10',
  'ONG_S1Q07', 'ONG_S1Q08', 'ONG_S1Q09', 'ONG_S1Q10', 'ONG_S1Q11',
  'ADMIN_S1Q06', 'ADMIN_S1Q07', 'ADMIN_S1Q08', 'ADMIN_S1Q09', 'ADMIN_S1Q10',
  'PP_S1Q08', 'PP_S1Q09', 'PP_S1Q10', 'PP_S1Q13', 'PP_S1Q14', 'PP_S1Q15', 'PP_S1Q16',
};

/// identity | location | contact | activity (classifySection1Field).
String mjSection1Card(String fieldId) {
  final id = fieldId.toUpperCase();
  if (id.contains('_REGION') ||
      id.contains('_DEPT') ||
      id.contains('_SUBDIV') ||
      id.contains('_LOCALITY') ||
      const {'S1Q03', 'COOP_S1Q04', 'CTD_S1Q04', 'ONG_S1Q04', 'ADMIN_S1Q03', 'PP_S1Q05', 'PP_S1Q11'}
          .contains(id)) {
    return 'location';
  }
  if (id.contains('_TEL') || id.contains('_BP') || id.contains('_EMAIL') || id.contains('_FAX')) {
    return 'contact';
  }
  if (const ['SECTEUR', 'BRANCHE', 'ACTIVITE', 'MISSION', 'OBJECTIF', 'EMPLOYE', 'POSTE', 'TAILLE']
          .any(id.contains) ||
      _activityIds.contains(id)) {
    return 'activity';
  }
  return 'identity';
}

const mjSection1Cards = ['identity', 'location', 'contact', 'activity'];

/// Section 0's order: name, function, the two phones, email, then the rest.
List<String> mjSection0Order(List<String> ids) {
  const lead = ['S0Q01', 'S0Q02', 'S0Q03_TEL1', 'S0Q03_TEL2', 'S0Q03_EMAIL'];
  return [
    for (final id in lead)
      if (ids.contains(id)) id,
    for (final id in ids)
      if (!lead.contains(id)) id,
  ];
}

/// « du projet » (fr) / "the project" (en), for Section 0's intro.
String mjPpEntity(Object? natureValue, bool en) {
  final kind = mjPpNatureKind(natureValue);
  if (en) {
    return switch (kind) {
      'project' => 'the project',
      'programme' => 'the programme',
      'structure' => 'the structure',
      _ => 'the project or programme',
    };
  }
  return _ppOf(kind, false);
}
