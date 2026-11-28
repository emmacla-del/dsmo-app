// lib/screens/onefop/modern_jobs/mj_text.dart
// ══════════════════════════════════════════════════════════════
// react-web's own words for the Modern Jobs wizard, both languages
// (messages/fr.json and en.json: modernJobs.wizard, modernJobs.sidebar,
// modernJobs.header, modernJobs.nav, wizardRail, wizardShell and
// vtValidationScreen.deposit*). Copied, not reworded: the app and the site
// say the same thing.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/widgets.dart';

class MjText {
  final bool en;
  const MjText(this.en);
  factory MjText.of(BuildContext context) =>
      MjText(Localizations.localeOf(context).languageCode == 'en');

  String _(String fr, String enText) => en ? enText : fr;

  // ── modernJobs.header ──
  String get surveyTitle => _('Recensement emplois modernes', 'Modern Jobs Census');
  String? entityOf(String entityType) => switch (entityType.toLowerCase()) {
        'cooperative' => _('des Coopératives', 'of Cooperatives'),
        'enterprise' || 'entreprise' => _('des Entreprises', 'of Enterprises'),
        'administration' => _('des Administrations publiques', 'of Public administrations'),
        'ong' || 'ngo' => _('des ONG et associations', 'of NGOs and associations'),
        'ctd' => _('des Collectivités territoriales', 'of Local authorities'),
        _ => null,
      };
  String campaign(String code) => _('Campagne $code', 'Campaign $code');
  String get notSaved => _('Non enregistré —', 'Not saved —');
  String get retrySave => _('réessayer', 'retry');
  String get workspace => _('Mon espace', 'My workspace');

  // ── wizardRail / modernJobs.sidebar / wizardShell ──
  String get railTitle => _('Sommaire', 'Contents');
  // « Étape », not « Section »: the sections count from 0 on paper.
  String sectionOf(int n, int total) => _('Étape $n sur $total', 'Step $n of $total');
  String railProgress(int done, int total) =>
      _('$done sur $total sections terminées', '$done of $total sections completed');
  String get railProgressBar => _('Sections terminées', 'Sections completed');
  String get railNavLabel => _('Navigation des sections', 'Section navigation');
  String get stateDone => _('terminée, modifier', 'completed, edit');
  String get stateCurrent => _('étape actuelle', 'current step');
  String get stateInProgress => _('en cours', 'in progress');
  String get stateTodo => _('pas commencée', 'not started');
  String get stateError => _('à corriger', 'to correct');
  String get stateLocked => _('pas encore ouverte', 'not open yet');
  String get railQuiz => _('Quiz préalable', 'Preliminary quiz');
  String get railReview => _('Récapitulatif et dépôt', 'Review and submission');
  String tableCount(int total) => en
      ? '$total ${total == 1 ? 'table' : 'tables'}'
      : '$total ${total == 1 ? 'tableau' : 'tableaux'}';
  String railLockedSection(int number) =>
      _("Terminez la section $number d'abord", 'Complete section $number first');
  String get railLockedQuiz =>
      _("Répondez d'abord au quiz préalable", 'Answer the preliminary quiz first');
  String get statusToCorrect => _('À corriger', 'To correct');
  String get statusInProgress => _('En cours', 'In progress');
  String get statusCompleted => _('Renseigné', 'Completed');

  // ── modernJobs.wizard ──
  String get stageQuiz => _('Quiz préalable de déclaration', 'Preliminary declaration quiz');
  String get close => _('Fermer', 'Close');
  String get reviewHeading =>
      _('Récapitulatif et dépôt de la déclaration', 'Declaration summary and submission');
  String get reviewIntro => _(
      'Vérifiez la conformité de vos déclarations avant de procéder à la transmission officielle au MINEFOP.',
      'Check that your declaration is complete and correct before sending it officially to MINEFOP.');
  String get edit => _('Modifier', 'Edit');
  String editSectionAria(String section) =>
      _('Modifier la section « $section »', 'Edit the $section section');
  String get submitDeclaration => _('Soumettre la déclaration', 'Submit the declaration');
  String fixIssues(int count) => _('Corriger ($count)', 'Fix ($count)');
  String get submitting => _('Transmission en cours…', 'Submitting…');
  String get previous => _('Précédent', 'Previous');
  String stepIndicatorGuided(String section, int current, int total) => _(
      'Section $section • Étape $current / $total', 'Section $section • Step $current / $total');
  String stepIndicatorTable(String section, int current, int total) => _(
      'Section $section • Tableau $current / $total', 'Section $section • Table $current / $total');
  String continueTo(String target) => _('Continuer vers $target', 'Continue to $target');
  String get nextStep => _('Étape suivante', 'Next step');
  String get nextTable => _('Tableau suivant', 'Next table');
  String get nextSection => _('Section suivante', 'Next section');
  String get reviewSubmit => _('Récapitulatif & Dépôt', 'Review & Submit');
  String backTo(String target) => _('Revenir à $target', 'Back to $target');
  String get previousStep => _('Étape précédente', 'Previous step');
  String get previousTable => _('Tableau précédent', 'Previous table');

  // ── modernJobs.nav ──
  String get navLabel => _('Navigation du questionnaire', 'Questionnaire navigation');
  String get navContinue => _('Continuer', 'Continue');
  String get navReviewSubmit => _('Vérifier & Soumettre', 'Review & Submit');

  // ── The review page's inline wording (ModernJobsWizard.tsx) ──
  String issuesTitle(int n) => _('$n point(s) à corriger avant la soumission',
      '$n issue(s) require attention before submission');
  String get issuesBody => _(
      'Veuillez renseigner les champs obligatoires ou corriger les formats invalides ci-dessous.',
      'Please fill required fields or correct invalid formats below.');
  String get periodClosed => _('Période de déclaration fermée', 'Declaration period closed');

  // ── vtValidationScreen.deposit* ──
  String get depositTitle => _('Dépôt du questionnaire', 'Submitting the questionnaire');
  String get depositBody => _(
      "Après cette vérification, le document officiel s'affiche pour une dernière lecture. Une fois déposé, le questionnaire ne peut plus être modifié, sauf si l'ONEFOP demande une correction.",
      'After this check, the official document opens for a last read. Once submitted, the questionnaire can no longer be changed unless ONEFOP requests a correction.');

  // ── modernJobs.coherence (the review list) ──
  String pointsToCheck(int n) => en
      ? '$n ${n == 1 ? 'point' : 'points'} to check'
      : '$n ${n == 1 ? 'point' : 'points'} à vérifier';
  String get coherenceIntro => _(
      'Ils ne bloquent pas l’envoi. Corrigez-les si besoin, ou confirmez que les chiffres sont justes.',
      'These do not block submission. Correct them if needed, or confirm the figures are right.');

  // ── modernJobs.section ──
  String get section0Heading =>
      _('Section 0 : Identification du répondant', 'Section 0: Respondent identification');
  String section0Intro(String entityType, String ppEntity) => switch (entityType) {
        'projectProgram' => _('Informations sur la personne remplissant ce questionnaire pour le compte $ppEntity.',
            'Information about the person completing this questionnaire on behalf of $ppEntity.'),
        'administration' => _(
            "Informations sur la personne remplissant ce questionnaire pour le compte de l’administration.",
            'Information about the person completing this questionnaire on behalf of the administration.'),
        'ong' => _("Informations sur la personne remplissant ce questionnaire pour le compte de l’ONG.",
            'Information about the person completing this questionnaire on behalf of the NGO.'),
        'cooperative' => _(
            'Informations sur la personne remplissant ce questionnaire pour le compte de la coopérative.',
            'Information about the person completing this questionnaire on behalf of the cooperative.'),
        'ctd' => _(
            'Informations sur la personne remplissant ce questionnaire pour le compte de la collectivité.',
            'Information about the person completing this questionnaire on behalf of the local authority.'),
        _ => _("Informations sur la personne remplissant ce questionnaire pour le compte de l’établissement.",
            'Information about the person completing this questionnaire on behalf of the establishment.'),
      };
  String topicsSummary(int total, int completed) => en
      ? '$total ${total == 1 ? 'topic' : 'topics'} • $completed completed'
      : '$total ${total == 1 ? 'thématique' : 'thématiques'} • $completed ${completed == 1 ? 'renseignée' : 'renseignées'}';
  String tablesSummary(int total, int completed) => en
      ? '$total ${total == 1 ? 'statistical table' : 'statistical tables'} • $completed completed'
      : '$total ${total == 1 ? 'tableau statistique' : 'tableaux statistiques'} • $completed ${completed == 1 ? 'complété' : 'complétés'}';
  String get allNone => _('Toutes les rubriques de cette section sont déclarées à néant.',
      'All items in this section are reported as none.');
  String get noTablesFromQuiz => _(
      'Selon vos réponses au quiz préalable de déclaration, aucun tableau n’est à renseigner pour cette section.',
      'Based on your answers to the preliminary declaration quiz, no tables need to be filled in for this section.');
  String get editQuiz => _('Modifier le quiz préalable', 'Edit preliminary quiz');
  String get requiredQuestionsNote => _('Toutes les questions sont obligatoires, sauf mention « facultatif ».',
      'All questions are required unless marked "optional".');

  // ── modernJobs.section1 ──
  String cardStatus(String status) => switch (status) {
        'has-errors' => _('À corriger', 'To correct'),
        'complete' => _('Complété', 'Complete'),
        'in-progress' => _('En cours', 'In progress'),
        _ => _('Non entamé', 'Not started'),
      };
  String cardTitle(String card, String entity) => switch (card) {
        'identity' => entity == 'projectProgram'
            ? _('Identification et tutelle', 'Identification and supervision')
            : _('Identité légale', 'Legal identity'),
        'location' => _('Localisation administrative', 'Administrative location'),
        'contact' => _('Contacts officiels', 'Official contacts'),
        _ => _('Activité et effectifs globaux', 'Activity & overall workforce'),
      };
  String cardDescription(String card, String entity) => switch (card) {
        'identity' => entity == 'projectProgram'
            ? _('Nom, sigle, responsable et ministère ou organisme de tutelle.',
                'Name, acronym, person in charge and supervising ministry or body.')
            : _('Dénomination officielle, statut juridique, sigle et immatriculation de la structure.',
                'Official name, legal status, acronym and registration details of the organisation.'),
        'location' => entity == 'projectProgram'
            ? _("Milieu d'implantation, siège social et rattachement administratif (Région, Département, Arrondissement, Localité).",
                'Area of operation, head office and administrative attachment (Region, Department, Subdivision, Locality).')
            : _("Milieu d'implantation et rattachement administratif territorial officiel (Région, Département, Arrondissement, Localité).",
                'Area of operation and official administrative attachment (Region, Department, Subdivision, Locality).'),
        'contact' => _('Coordonnées téléphoniques et postales officielles de la structure.',
            'Official telephone and postal contact details of the organisation.'),
        _ => _('Secteur d’activité, branche, missions principales et effectifs permanents déclarés.',
            'Sector of activity, branch, main missions and declared permanent workforce.'),
      };
}
