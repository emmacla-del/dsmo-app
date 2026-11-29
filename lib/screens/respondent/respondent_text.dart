// lib/screens/respondent/respondent_text.dart
// react-web's own words for the respondent area (messages fr/en:
// homeLayout, homeNav.item, homeLandingPage, homeMessagesPage,
// homeHelpPage), so the phone says what the site says.

import 'package:flutter/widgets.dart';

class RespondentText {
  final bool en;
  const RespondentText(this.en);
  factory RespondentText.of(BuildContext context) =>
      RespondentText(Localizations.localeOf(context).languageCode == 'en');
  String _s(String fr, String e) => en ? e : fr;

  // Layout and rail
  String get menuLabel => 'Menu';
  String get openMenu => _s('Ouvrir le menu', 'Open menu');
  String get logout => _s('Se déconnecter', 'Log out');
  String get pendingNavHint => _s(
      "Les autres pages s'ouvrent dès que l'ONEFOP a approuvé votre inscription.",
      'The other pages open once ONEFOP approves your registration.');
  String get navHome => _s('Accueil', 'Home');
  String get navSurveys => _s('Mes enquêtes', 'My surveys');
  String get navMessages => 'Messages';
  String get navEstablishment => _s('Établissement & Paramètres', 'Establishment & Settings');
  String get navHelp => _s('Aide', 'Help');
  String get navEstablishmentShort => _s('Établissement', 'Establishment');
  String unreadTooltip(int n) => _s('$n non lu${n > 1 ? 's' : ''}', '$n unread');
  String get helpOpen => _s("Ouvrir l'aide", 'Open help');
  String get loading => _s('Chargement…', 'Loading…');

  // Home
  String get welcomeTitle => _s('Bienvenue', 'Welcome');
  String get campaignStatusTitle => _s('Campagne en cours', 'Current Campaign');
  String get campaignClosedBadge => _s('Campagne clôturée', 'Campaign Closed');
  String get campaignClosedNotice => _s(
      "Aucune campagne de collecte n'est ouverte actuellement. Vous pouvez consulter l'historique de vos dépôts ou éditer votre attestation.",
      'No data collection campaign is currently open. You can view your submission history or download your registration attestation.');
  String deadline(String date) => _s('Échéance : $date', 'Deadline: $date');
  String daysLeft(int n) => n == 0
      ? _s("Dernier jour", 'Last day')
      : _s('$n jour${n > 1 ? 's' : ''}', '$n day${n > 1 ? 's' : ''}');
  String get daysLeftTail => _s("pour déposer votre enquête", 'to file your survey');
  String get statusNone => _s("Votre enquête pour cette campagne est attendue avant l'échéance.",
      'Your survey for this campaign is expected before the deadline.');
  String get surveyDraft => _s("Votre enquête est en cours de saisie. Reprenez là où vous vous êtes arrêté.",
      'Your survey is in progress. Pick up where you left off.');
  String get surveyPending => _s("Votre enquête a été transmise et est en cours d'instruction.",
      'Your survey has been submitted and is under review.');
  String get surveyApproved => _s('Votre enquête pour cette campagne a été visée. Merci.',
      'Your survey for this campaign has been endorsed. Thank you.');
  String get surveyAlsoEndorsed => _s('Un autre dépôt de cette campagne a déjà été visé.',
      'Another filing for this campaign has already been endorsed.');
  String get surveyCorrection => _s(
      'Le MINEFOP vous demande de corriger votre enquête avant de pouvoir la viser.',
      'MINEFOP has asked you to correct your survey before it can be endorsed.');
  String get surveyRejected => _s(
      "Votre enquête n'a pas été acceptée. Consultez votre dossier pour le détail.",
      'Your survey was not accepted. See your filing for the details.');
  String get takeSurvey => _s("Répondre à l'enquête", 'Take the survey');
  String get resumeDraft => _s('Reprendre la saisie', 'Resume draft');
  String get correctSurvey => _s('Corriger mon enquête', 'Correct my survey');
  String get correct => _s('Corriger', 'Correct');
  String get continueDraft => _s('Continuer', 'Continue');
  String get viewFiling => _s('Voir mon dossier', 'View my filing');
  String get downloadReceipt => _s('Télécharger une copie (PDF)', 'Download a copy (PDF)');
  String get earlierHeading => _s('Déclarations précédentes', 'Earlier declarations');
  String get viewAllSubmissions => _s("Tout l'historique →", 'Full history →');
  String get dsmoDeclaration => _s("Déclaration de main-d'œuvre (DSMO)", 'Workforce declaration (DSMO)');
  String get latestMessages => _s('Derniers messages', 'Latest messages');
  String get viewAllMessages => _s('Tous les messages →', 'All messages →');
  String get statusDraft => _s('Brouillon', 'Draft');
  String get statusPending => _s("En attente d'examen", 'Awaiting review');
  String get statusApproved => _s('Visé & Conforme', 'Approved & Endorsed');
  String get statusCorrection => _s('À corriger', 'Correction required');
  String get statusRefused => _s('Rejeté', 'Rejected');
  String get trackLabel => _s("Étapes de l'enquête", 'Survey steps');
  List<String> get trackSteps => [
        _s('Inscription', 'Registration'),
        _s('Saisie', 'Data entry'),
        _s('Dépôt', 'Filing'),
        _s("Visa de l'ONEFOP", 'ONEFOP endorsement'),
      ];
  Map<String, String> get trackStates => {
        'done': _s('Terminée', 'Done'),
        'ready': _s('À commencer', 'Not started'),
        'current': _s('En cours', 'In progress'),
        'todo': _s('À venir', 'To come'),
        'correction': _s('Correction demandée', 'Correction requested'),
        'rejected': _s('Rejetée', 'Rejected'),
      };
  String get pdfError => _s("Impossible d'ouvrir le document.", 'Unable to open the document.');

  // Messages
  String get messagesSubtitle => _s('Communications officielles et notifications transmises par le MINEFOP.',
      'Official communications and notifications sent by MINEFOP.');
  String tabAll(int n) => _s('Tous ($n)', 'All ($n)');
  String tabUnread(int n) => _s('Non lus ($n)', 'Unread ($n)');
  String get markAsRead => _s('Marquer comme lu', 'Mark as read');
  String get emptyAll => _s(
      'Aucun message pour le moment. Les avis et communications officielles du MINEFOP apparaîtront ici.',
      'No messages at this time. Official notices and communications from MINEFOP will appear here.');
  String get emptyUnread => _s('Aucun message non lu.', 'No unread messages.');
  String get unreadBadge => _s('Nouveau', 'New');
  String get viewDetails => _s('Consulter →', 'View →');

  // Help
  String get helpTitle => _s('Aide & Assistance', 'Help & Support');
  String get helpSubtitle => _s("Besoin d'accompagnement pour remplir votre enquête ou suivre votre dossier ?",
      'Need assistance completing your survey or tracking your file?');
  String get supportHeading => _s("Canaux d'assistance technique", 'Technical support channels');
  String get supportHours => _s('Lundi au vendredi, 8h00 – 15h30', 'Monday to Friday, 8:00 AM – 3:30 PM');
  String get whatsappTitle => _s('Assistance WhatsApp', 'WhatsApp assistance');
  String get whatsappDesc => _s('Échangez en direct avec un assistant technique pour débloquer votre saisie.',
      'Chat directly with technical support to resolve filing questions.');
  String get whatsappButton => _s('Assistance WhatsApp', 'WhatsApp Support');
  String get emailTitle => _s('Support par courriel', 'Email support');
  String get emailDesc => _s('Transmettez vos requêtes administratives ou demandes de rectification.',
      'Submit administrative inquiries or correction requests.');
  String get emailButton => _s('Support par courriel', 'Email Support');
  String get delegationHeading => _s('Votre délégation de rattachement', 'Your supervising regional delegation');
  String get delegationDesc => _s(
      "Délégation Régionale de l'Emploi et de la Formation Professionnelle (MINEFOP)",
      'Regional Delegation of Employment and Vocational Training (MINEFOP)');
  String regionName(String r) => _s('Région : $r', 'Region: $r');
  String departmentName(String d) => _s('Département : $d', 'Division: $d');
  String get noLocation => _s('Non renseignée', 'Not provided');
  String get subdivision => _s('Arrondissement / Commune', 'Subdivision / Council');
  String get guideHeading => _s("Guide de l'utilisateur & FAQ", 'User guide & FAQ');
  String get guideDesc => _s(
      'Consultez la foire aux questions officielle et les fiches pratiques du portail CAMLEAP.',
      'Consult the official FAQ and practical walkthroughs on the CAMLEAP portal.');
  String get guideButton => _s('Consulter la documentation publique →', 'View public documentation →');
}

/// react-web SITE_CONTACT.
const kSiteWhatsappDisplay = '+237 6 51 96 59 05';
const kSiteWhatsappHref = 'https://wa.me/237651965905';
const kSiteEmail = 'camleap@minefop.cm';
