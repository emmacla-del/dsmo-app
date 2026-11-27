// lib/screens/respondent/respondent_establishment_page.dart
// ══════════════════════════════════════════════════════════════
// « Établissement & Paramètres », ported from react-web
// app/home/etablissement/page.tsx (design/homepage-redesign): two tabs.
//   • Fiche d'immatriculation: the registration certificate (the page's
//     one action), the establishment's identity, contact and supervision
//     as label / value lists, and « Demander une modification » by e-mail.
//   • Paramètres & Sécurité: change the password; the login, account
//     status and two-step verification.
// Same wording and the same rules (no NA- placeholder NIU, no workforce
// of 0) as React.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../models/user.dart';
import '../../ui/cam/cam_home_widgets.dart';
import '../../ui/cam/cam_period.dart';
import '../../ui/cam/cam_tokens.dart';
import 'respondent_data.dart';
import 'respondent_pages.dart';
import 'respondent_text.dart' show kSiteEmail;

class _T {
  final bool en;
  const _T(this.en);
  String _s(String fr, String e) => en ? e : fr;

  String get pageTitle => _s('Mon établissement', 'My establishment');
  String get pageSubtitle => _s("Fiche d'immatriculation officielle au répertoire national ONEFOP.",
      'Official registration record in the ONEFOP national directory.');
  String get tabRecord => _s("Fiche d'immatriculation", 'Registration record');
  String get tabSettings => _s('Paramètres & Sécurité', 'Settings & Security');
  String get loading => _s('Chargement…', 'Loading…');
  String get attestationTitle => _s("Attestation d'inscription", 'Registration attestation');
  String get attestationDesc => _s(
      "Document officiel certifiant l'immatriculation régulière de votre établissement auprès du MINEFOP.",
      "Official document certifying your establishment's registration with MINEFOP.");
  String get attestationDownload => _s('Télécharger mon attestation (PDF)', 'Download my attestation (PDF)');
  String get attestationLoading => _s('Génération en cours…', 'Generating PDF…');
  String get attestationUnavailable => _s("L'attestation officielle n'est pas encore disponible pour ce compte.",
      'The official attestation is not yet available for this account.');
  String get attestationOpenError => _s("Impossible d'ouvrir l'attestation. Veuillez réessayer.",
      'Unable to open attestation. Please try again.');
  String get sectionIdentity => _s("Identité de l'établissement", 'Establishment identity');
  String get sectionContact => _s('Coordonnées & Localisation', 'Contact & Location');
  String get sectionSupervision => _s('Tutelle & Rattachement administratif', 'Administrative supervision');
  String get name => _s('Raison sociale', 'Legal name');
  String get entityType => _s("Type d'établissement", 'Establishment type');
  String get taxNumber => _s('Numéro contribuable (NIU)', 'Taxpayer ID (NIU)');
  String get cnpsNumber => _s('Numéro CNPS', 'CNPS number');
  String get mainActivity => _s('Activité principale', 'Main activity');
  String get secondaryActivity => _s('Activité secondaire', 'Secondary activity');
  String get totalEmployees => _s('Effectif total déclaré', 'Total declared workforce');
  String employees(int n) => _s('$n salariés déclarés', '$n declared employees');
  String get address => _s('Adresse physique', 'Physical address');
  String get phone => _s('Téléphone / WhatsApp', 'Phone / WhatsApp');
  String get email => _s('Courriel', 'Email');
  String get postalBox => _s('Boîte postale', 'PO Box');
  String get region => _s('Région', 'Region');
  String get department => _s('Département', 'Department');
  String get subdivision => _s('Arrondissement / Commune', 'Subdivision / Council');
  String get notSpecified => _s('Non renseigné', 'Not specified');
  String get requestChangeTitle => _s('Demande de modification des données', 'Request data update');
  String get requestChangeDesc => _s(
      "Les données d'immatriculation font l'objet d'un visa administratif et ne peuvent être modifiées directement en ligne. Pour toute mise à jour de vos informations statutaires, adressez une demande à la cellule d'assistance.",
      'Registration records are subject to administrative endorsement and cannot be altered directly online. For statutory updates, submit a request to support.');
  String get requestChangeButton => _s('Demander une modification', 'Request a change');
  String changeSubject(String who) => _s("Demande de modification d'informations - $who",
      'Request for information update - $who');
  String get passwordHeading => _s('Changer le mot de passe', 'Change password');
  String get currentPassword => _s('Mot de passe actuel', 'Current password');
  String get newPassword => _s('Nouveau mot de passe', 'New password');
  String get confirmPassword => _s('Confirmer le nouveau mot de passe', 'Confirm new password');
  String get mismatch => _s('Les deux mots de passe ne correspondent pas.', 'Passwords do not match.');
  String get tooShort =>
      _s('Le mot de passe doit comporter au moins 8 caractères.', 'Password must be at least 8 characters.');
  String get changed => _s('Votre mot de passe a été modifié avec succès.',
      'Your password has been updated successfully.');
  String get changeButton => _s('Mettre à jour le mot de passe', 'Update password');
  String get updating => _s('Mise à jour en cours…', 'Updating password…');
  String get show => _s('Afficher', 'Show');
  String get hide => _s('Masquer', 'Hide');
  String get securityHeading => _s('Sécurité & Identifiant', 'Security & Credentials');
  String get loginEmail => _s('Identifiant de connexion', 'Login email');
  String get accountStatus => _s('Statut du compte', 'Account status');
  String get twoFactor => _s('Authentification à deux facteurs (2FA)', 'Two-factor authentication (2FA)');
  String get twoFactorOn => _s('Activée', 'Enabled');
  String get twoFactorOff => _s('Non configurée', 'Not configured');
  String status(String? s) => switch (s ?? 'ACTIVE') {
        'PENDING_APPROVAL' => _s('En attente', 'Pending'),
        'ACTIVE' => _s('Actif', 'Active'),
        'REJECTED' => _s('Rejeté', 'Rejected'),
        'COMPLEMENTS_REQUESTED' => _s('Compléments demandés', 'Further information requested'),
        _ => s ?? '—',
      };
}

class RespondentEstablishmentPage extends ConsumerStatefulWidget {
  final User user;
  const RespondentEstablishmentPage({super.key, required this.user});

  @override
  ConsumerState<RespondentEstablishmentPage> createState() => _State();
}

class _State extends ConsumerState<RespondentEstablishmentPage> {
  bool _settings = false;
  bool _attestationLoading = false;
  String? _attestationError;

  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _showCurrent = false;
  bool _showNew = false;
  bool _pwPending = false;
  String? _pwError;
  String? _pwSuccess;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _openAttestation(_T t) async {
    setState(() {
      _attestationError = null;
      _attestationLoading = true;
    });
    try {
      final url = await ref.read(apiClientProvider).getAttestationUrl();
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        setState(() => _attestationError = e is ApiException && e.statusCode == 400
            ? t.attestationUnavailable
            : t.attestationOpenError);
      }
    } finally {
      if (mounted) setState(() => _attestationLoading = false);
    }
  }

  Future<void> _changePassword(_T t) async {
    setState(() {
      _pwError = null;
      _pwSuccess = null;
    });
    if (_new.text.length < 8) {
      setState(() => _pwError = t.tooShort);
      return;
    }
    if (_new.text != _confirm.text) {
      setState(() => _pwError = t.mismatch);
      return;
    }
    setState(() => _pwPending = true);
    try {
      final res = await ref.read(apiClientProvider).patch('/auth/change-password',
          data: {'currentPassword': _current.text, 'newPassword': _new.text});
      final message = res.data is Map ? (res.data as Map)['message'] as String? : null;
      if (!mounted) return;
      setState(() {
        _pwSuccess = (message?.isNotEmpty == true) ? message : t.changed;
        _current.clear();
        _new.clear();
        _confirm.clear();
      });
    } catch (e) {
      if (mounted) setState(() => _pwError = e is ApiException ? e.message : '$e');
    } finally {
      if (mounted) setState(() => _pwPending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _T(Localizations.localeOf(context).languageCode == 'en');
    final async = ref.watch(respondentDataProvider);
    final company = async.valueOrNull?.company;
    final user = widget.user;
    String? str(String k) {
      final v = company?[k];
      return v == null || '$v'.isEmpty ? null : '$v';
    }

    final taxNumber = str('taxNumber');
    final niu = taxNumber != null && !taxNumber.startsWith('NA-') ? taxNumber.trim() : null;
    final isTraining = (str('entityType') ?? '').replaceAll('_', '').toLowerCase() == 'vocationaltraining';
    final total = company?['totalEmployees'];
    final workforce = !isTraining && total is num && total > 0 ? total.toInt() : null;
    final canDownload = user.role == 'COMPANY' && user.status == 'ACTIVE';

    Widget tab(String label, bool selected, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(width: 2, color: selected ? CamColors.green : Colors.transparent)),
            ),
            child: Text(label,
                style: CamType.style(
                    size: CamType.sizeSm,
                    weight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? CamColors.green : CamColors.textMuted)),
          ),
        );

    return RespondentPageFrame(children: [
      CamHomeHead(title: str('name') ?? t.pageTitle, lede: t.pageSubtitle),
      Container(
        margin: const EdgeInsets.only(bottom: CamSpace.s4),
        decoration:
            const BoxDecoration(border: Border(bottom: BorderSide(color: CamColors.border))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            tab(t.tabRecord, !_settings, () => setState(() => _settings = false)),
            const SizedBox(width: CamSpace.s4),
            tab(t.tabSettings, _settings, () => setState(() => _settings = true)),
          ]),
        ),
      ),
      if (async.isLoading && async.valueOrNull == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s5),
          child: Text(t.loading, style: camHomeBody().copyWith(color: CamColors.textMuted)),
        )
      else if (!_settings) ...[
        // The first section follows the tabs without a hairline of its own.
        CamHomeSection(afterTabs: true, children: [
          CamHomeH2(t.attestationTitle),
          Text(t.attestationDesc, style: camHomeMeta()),
          if (_attestationError != null)
            Padding(
              padding: const EdgeInsets.only(top: CamSpace.s3),
              child: _Notice(_attestationError!, kind: CamBadgeKind.error),
            ),
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s3),
            child: Align(
              alignment: Alignment.centerLeft,
              child: CamButton(
                label: _attestationLoading ? t.attestationLoading : t.attestationDownload,
                onPressed: !canDownload || _attestationLoading ? null : () => _openAttestation(t),
              ),
            ),
          ),
        ]),
        CamHomeSection(children: [
          CamHomeH2(t.sectionIdentity),
          _Facts([
            (t.name, str('name') ?? '—'),
            (t.entityType, respondentTypeLabel(str('entityType'), t.en) ?? t.notSpecified),
            if (niu != null) (t.taxNumber, niu),
            if (str('cnpsNumber') != null) (t.cnpsNumber, str('cnpsNumber')!),
            (t.mainActivity, str('mainActivity') ?? '—'),
            if (str('secondaryActivity') != null) (t.secondaryActivity, str('secondaryActivity')!),
            if (workforce != null) (t.totalEmployees, t.employees(workforce)),
          ]),
        ]),
        CamHomeSection(children: [
          CamHomeH2(t.sectionContact),
          _Facts([
            (t.address, str('address') ?? '—'),
            (t.phone, str('phone') ?? '—'),
            (t.email, str('email') ?? (user.email.isNotEmpty ? user.email : '—')),
            if (str('fax') != null) (t.postalBox, str('fax')!),
          ]),
        ]),
        CamHomeSection(children: [
          CamHomeH2(t.sectionSupervision),
          _Facts([
            (t.region, str('region') ?? t.notSpecified),
            (t.department, str('department') ?? '—'),
            (t.subdivision, str('subdivision') ?? '—'),
          ]),
        ]),
        CamHomeSection(children: [
          CamHomeH2(t.requestChangeTitle),
          Text(t.requestChangeDesc, style: camHomeMeta()),
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s3),
            child: Align(
              alignment: Alignment.centerLeft,
              child: CamButton(
                label: t.requestChangeButton,
                primary: false,
                small: true,
                onPressed: () => launchUrl(Uri(
                  scheme: 'mailto',
                  path: kSiteEmail,
                  query: 'subject=${Uri.encodeComponent(t.changeSubject(str('name') ?? user.email))}',
                )),
              ),
            ),
          ),
        ]),
      ] else ...[
        CamHomeSection(afterTabs: true, children: [
          CamHomeH2(t.passwordHeading),
          if (_pwSuccess != null)
            Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s3),
              child: _Notice(_pwSuccess!, kind: CamBadgeKind.success),
            ),
          if (_pwError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s3),
              child: _Notice(_pwError!, kind: CamBadgeKind.error),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: CamSpace.containerForm),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PasswordField(
                    label: t.currentPassword,
                    controller: _current,
                    obscure: !_showCurrent,
                    toggleLabel: _showCurrent ? t.hide : t.show,
                    onToggle: () => setState(() => _showCurrent = !_showCurrent),
                    hints: const [AutofillHints.password],
                    onChanged: () => setState(() {}),
                  ),
                  _PasswordField(
                    label: t.newPassword,
                    controller: _new,
                    obscure: !_showNew,
                    toggleLabel: _showNew ? t.hide : t.show,
                    onToggle: () => setState(() => _showNew = !_showNew),
                    hints: const [AutofillHints.newPassword],
                    onChanged: () => setState(() {}),
                  ),
                  _PasswordField(
                    label: t.confirmPassword,
                    controller: _confirm,
                    obscure: !_showNew,
                    hints: const [AutofillHints.newPassword],
                    onChanged: () => setState(() {}),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CamButton(
                      label: _pwPending ? t.updating : t.changeButton,
                      onPressed: _pwPending ||
                              _current.text.isEmpty ||
                              _new.text.isEmpty ||
                              _confirm.text.isEmpty
                          ? null
                          : () => _changePassword(t),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]),
        CamHomeSection(children: [
          CamHomeH2(t.securityHeading),
          _Facts([
            (t.loginEmail, user.email.isNotEmpty ? user.email : '—'),
            (t.accountStatus, t.status(user.status)),
            (t.twoFactor, user.twoFactorEnabled ? t.twoFactorOn : t.twoFactorOff),
          ]),
        ]),
      ],
    ]);
  }
}

/// `.cam-home-facts`: labels beside values from 600px, stacked below.
class _Facts extends StatelessWidget {
  final List<(String, String)> rows;
  const _Facts(this.rows);

  @override
  Widget build(BuildContext context) {
    final label = CamType.style(size: CamType.sizeSm, height: CamType.lineUi, color: CamColors.textMuted);
    final value = CamType.style(size: CamType.sizeSm, height: CamType.lineUi, weight: FontWeight.w600);
    const rule = BoxDecoration(border: Border(top: BorderSide(color: CamColors.border)));
    return LayoutBuilder(builder: (context, c) {
      final twoColumns = MediaQuery.sizeOf(context).width >= 600;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (l, v) in rows)
            twoColumns
                ? Container(
                    decoration: rule,
                    padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: (c.maxWidth * 0.3).clamp(160, 224).toDouble(),
                        child: Padding(
                          padding: const EdgeInsets.only(right: CamSpace.s4),
                          child: Text(l, style: label),
                        ),
                      ),
                      Expanded(child: Text(v, style: value)),
                    ]),
                  )
                : Container(
                    decoration: rule,
                    padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l, style: label),
                      Text(v, style: value),
                    ]),
                  ),
        ],
      );
    });
  }
}

/// A `.cam-field` with « Afficher / Masquer » inside, as on the site.
class _PasswordField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool obscure;
  final String? toggleLabel;
  final VoidCallback? onToggle;
  final List<String> hints;
  final VoidCallback onChanged;
  const _PasswordField({
    required this.label,
    required this.controller,
    required this.obscure,
    this.toggleLabel,
    this.onToggle,
    required this.hints,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(CamSpace.radiusSm),
      borderSide: const BorderSide(color: CamColors.borderStrong),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: CamSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: CamSpace.fieldStackGap),
            child: Text(label, style: CamType.style(size: CamType.sizeSm, weight: FontWeight.w600)),
          ),
          TextField(
            controller: controller,
            obscureText: obscure,
            autofillHints: hints,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => onChanged(),
            style: CamType.style(size: CamType.sizeBase),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: CamColors.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: CamSpace.s3, vertical: 11),
              enabledBorder: border,
              focusedBorder:
                  border.copyWith(borderSide: const BorderSide(color: CamColors.green, width: 2)),
              suffixIcon: toggleLabel == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(right: CamSpace.s2),
                      child: CamHomeLink(toggleLabel!, onTap: onToggle, size: CamType.sizeXs),
                    ),
              suffixIconConstraints: const BoxConstraints(minHeight: 32),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.cam-admin-notice` (success / error).
class _Notice extends StatelessWidget {
  final String text;
  final CamBadgeKind kind;
  const _Notice(this.text, {required this.kind});

  @override
  Widget build(BuildContext context) {
    final ok = kind == CamBadgeKind.success;
    final edge = ok ? CamColors.successBorder : CamColors.errorBorder;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: CamSpace.s3, horizontal: CamSpace.s4),
        decoration: BoxDecoration(
          color: ok ? CamColors.successBg : CamColors.errorBg,
          border: Border(
            top: BorderSide(color: edge),
            right: BorderSide(color: edge),
            bottom: BorderSide(color: edge),
            left: BorderSide(width: 3, color: ok ? CamColors.green : CamColors.error),
          ),
        ),
        child: Text(text, style: camHomeBody()),
      ),
    );
  }
}
