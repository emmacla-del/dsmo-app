// lib/screens/respondent/respondent_declarations_page.dart
// ══════════════════════════════════════════════════════════════
// « Mes enquêtes », ported from react-web app/home/declarations/page.tsx
// (design/homepage-redesign): the title and « Nouvelle enquête », four
// tabs with their counts (Toutes, À traiter, En attente d'examen, Visées),
// a search box, the campaign filter when both streams are present and a
// refresh button, then one row per filing — its title, date and period,
// its status, and Continuer / Corriger et resoumettre / PDF ↓ — with the
// reviewer's note on a returned file. Same wording as React.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/cam/cam_home_widgets.dart';
import '../../ui/cam/cam_tokens.dart';
import 'respondent_data.dart';
import 'respondent_pages.dart';

class _T {
  final bool en;
  const _T(this.en);
  String _s(String fr, String e) => en ? e : fr;

  String get title => _s('Mes enquêtes', 'My surveys');
  String get subtitle => _s("Suivez vos enquêtes, soumissions et statuts d'approbation.",
      'Track your surveys, submissions, and approval statuses.');
  String get newSurvey => _s('Nouvelle enquête', 'New survey');
  String tabAll(int n) => _s('Toutes ($n)', 'All ($n)');
  String tabAction(int n) => _s('À traiter ($n)', 'Action required ($n)');
  String tabPending(int n) => _s("En attente d'examen ($n)", 'Awaiting review ($n)');
  String tabApproved(int n) => _s('Visées ($n)', 'Endorsed ($n)');
  String get search => _s('Rechercher des déclarations...', 'Search declarations...');
  String get allCampaigns => _s('Toutes les campagnes', 'All campaigns');
  String get dsmoOption => 'DSMO';
  String get onefopOption => _s('Enquête ONEFOP', 'ONEFOP Survey');
  String get refresh => _s('Rafraîchir', 'Refresh');
  String get loading => _s('Chargement…', 'Loading…');
  String get errorLoading => _s('Erreur de chargement', 'Loading error');
  String get retry => _s('Réessayer', 'Retry');
  String period(String p) => _s('Période : $p', 'Period: $p');
  String get continueButton => _s('Continuer', 'Continue');
  String get correctAndResubmit => _s('Corriger et resoumettre', 'Correct and resubmit');
  String get pdf => 'PDF ↓';
  String get downloadPdf => _s('Télécharger le PDF', 'Download PDF');
  String get correctionTitle => _s("⚠️ Demande de correction de l'administration :",
      '⚠️ Correction requested by the administration:');
  String get correctionFallback => _s(
      'Des ajustements ou compléments sont requis sur votre déclaration. Veuillez corriger et resoumettre.',
      'Adjustments or additional information are required on your declaration. Please correct and resubmit.');
  String get emptyNoResultsTitle => _s('Aucun résultat pour ce filtre', 'No results for this filter');
  String get emptyNoResultsBody =>
      _s("Essayez d'autres filtres ou effacez la recherche.", 'Try different filters or clear the search.');
  String get emptyNoneTitle => _s("Aucune déclaration pour l'instant", 'No declarations yet');
  String get emptyNoneBody => _s('Soumettez votre première déclaration DSMO pour commencer.',
      'Submit your first DSMO declaration to get started.');
  String get attestationNotice => _s(
      'Votre attestation officielle d\'immatriculation est téléchargeable dans la rubrique',
      'Your official registration certificate is available under');
  String get attestationLink => _s('Établissement & Paramètres', 'Establishment & Settings');
  String get dateUnknown => _s('Date inconnue', 'Unknown date');
  List<String> get months => en
      ? ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
      : ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
  String dsmoSubtitle(String year) => _s('Déclaration DSMO $year', 'DSMO Declaration $year');
  String onefopWithEntity(String e) => _s('Enquête ONEFOP · $e', 'ONEFOP Survey · $e');

  String dsmoStatus(String s) => switch (s) {
        'DRAFT' => _s('Brouillon', 'Draft'),
        'SUBMITTED' => _s('Soumis', 'Submitted'),
        'DIVISION_APPROVED' => _s('Approuvé – Division', 'Approved – Division'),
        'REGION_APPROVED' => _s('Approuvé – Région', 'Approved – Region'),
        'FINAL_APPROVED' => _s('Approuvé', 'Approved'),
        'REJECTED' => _s('Rejeté', 'Rejected'),
        _ => s,
      };

  // The home card's words, so one filing reads the same in both places.
  String onefopStatus(String s) => switch (s) {
        'DRAFT' => _s('Brouillon', 'Draft'),
        'PENDING_REVIEW' => _s("En attente d'examen", 'Awaiting review'),
        'CORRECTION_REQUESTED' => _s('À corriger', 'Correction required'),
        'APPROVED' => _s('Visé & Conforme', 'Approved & Endorsed'),
        'REJECTED' => _s('Rejeté', 'Rejected'),
        _ => s,
      };

  // react-web ENTITY_TYPE_OPTION_KEYS, same keys; an unlisted type is
  // shown as stored, as there.
  String? entityOption(String? apiType) => switch (apiType ?? '') {
        'ENTREPRISE' => _s('Entreprise', 'Company'),
        'COOPERATIVE' => _s('Coopérative', 'Cooperative'),
        'CTD' => _s('Collectivité territoriale', 'Local authority'),
        'ONG' => _s('ONG ou association', 'NGO or association'),
        'ADMINISTRATION' => _s('Administration publique', 'Public administration'),
        'PROJECT_PROGRAM' =>
          _s('Projet, programme ou structure sous-tutelle', 'Project, programme or supervised structure'),
        'VOCATIONAL_TRAINING' => _s('Centre de formation professionnelle', 'Vocational training centre'),
        _ => null,
      };
}

class _Row {
  final RespondentEntry entry;
  final String subtitle;
  const _Row(this.entry, this.subtitle);
}

enum _Tab { all, action, pending, approved }

class RespondentDeclarationsPage extends ConsumerStatefulWidget {
  final RespondentActions actions;

  /// « Nouvelle enquête »: the chooser (react-web NewDeclarationDialog).
  final VoidCallback onNew;

  /// A filing's PDF, for both streams.
  final void Function(RespondentEntry entry) openPdf;

  const RespondentDeclarationsPage({
    super.key,
    required this.actions,
    required this.onNew,
    required this.openPdf,
  });

  @override
  ConsumerState<RespondentDeclarationsPage> createState() => _State();
}

class _State extends ConsumerState<RespondentDeclarationsPage> {
  _Tab _tab = _Tab.all;
  String _stream = 'ALL'; // ALL | DSMO | ONEFOP
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _date(DateTime? d, _T t) {
    if (d == null) return t.dateUnknown;
    final l = d.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(l.day)} ${t.months[l.month - 1]} ${l.year} ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = _T(Localizations.localeOf(context).languageCode == 'en');
    final async = ref.watch(respondentDataProvider);
    final data = async.valueOrNull;

    final rows = <_Row>[
      for (final e in respondentEntries(data ?? const RespondentData(), t.en))
        _Row(
          e,
          e.dsmo
              ? t.dsmoSubtitle(e.raw['year'] != null ? '${e.raw['year']}' : '')
              : () {
                  final type = e.raw['entityType'] as String?;
                  final label = type != null
                      ? t.onefopWithEntity(t.entityOption(type) ?? type)
                      : t.onefopOption;
                  return '$label${e.period != '—' ? ' · ${e.period}' : ''}';
                }(),
        ),
    ];
    final multipleStreams = rows.any((r) => r.entry.dsmo) && rows.any((r) => !r.entry.dsmo);
    final live = {
      for (final r in rows)
        if (r.entry.group == EntryGroup.approved || r.entry.group == EntryGroup.pending)
          r.entry.period,
    };
    bool needsAction(RespondentEntry e) =>
        (e.group == EntryGroup.draft || e.group == EntryGroup.correction) &&
        !live.contains(e.period);
    final actionCount = rows.where((r) => needsAction(r.entry)).length;
    final pendingCount = rows.where((r) => r.entry.group == EntryGroup.pending).length;
    final approvedCount = rows.where((r) => r.entry.group == EntryGroup.approved).length;

    final q = _search.text.trim().toLowerCase();
    final shown = rows.where((r) {
      final e = r.entry;
      if (_tab == _Tab.action && !needsAction(e)) return false;
      if (_tab == _Tab.pending && e.group != EntryGroup.pending) return false;
      if (_tab == _Tab.approved && e.group != EntryGroup.approved) return false;
      if (_stream == 'DSMO' && !e.dsmo) return false;
      if (_stream == 'ONEFOP' && e.dsmo) return false;
      if (q.isNotEmpty) {
        return r.subtitle.toLowerCase().contains(q) ||
            e.period.toLowerCase().contains(q) ||
            (e.dsmo ? 'dsmo' : 'onefop').contains(q);
      }
      return true;
    }).toList();

    Widget tab(_Tab id, String label, {bool alert = false}) {
      final selected = _tab == id;
      return InkWell(
        onTap: () => setState(() => _tab = id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
          decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(width: 2, color: selected ? CamColors.green : Colors.transparent)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label,
                style: CamType.style(
                    size: CamType.sizeSm,
                    weight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? CamColors.green : CamColors.textMuted)),
            if (alert) ...[
              const SizedBox(width: CamSpace.s2),
              Container(
                width: 7,
                height: 7,
                decoration:
                    const BoxDecoration(shape: BoxShape.circle, color: CamHomeColors.warning),
              ),
            ],
          ]),
        ),
      );
    }

    final control = OutlineInputBorder(
      borderRadius: BorderRadius.circular(CamSpace.radiusSm),
      borderSide: const BorderSide(color: CamColors.borderStrong),
    );

    return RespondentPageFrame(children: [
      // Head: title, lede, and « Nouvelle enquête » (secondary). The
      // title block carries the head's bottom space.
      Padding(
        padding: const EdgeInsets.only(bottom: CamSpace.s6),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.start,
          spacing: CamSpace.s3,
          runSpacing: CamSpace.s3,
          children: [
            CamHomeHead(title: t.title, lede: t.subtitle, bottom: 0),
            CamButton(label: t.newSurvey, primary: false, onPressed: widget.onNew),
          ],
        ),
      ),

      // Tabs.
      Container(
        margin: const EdgeInsets.only(bottom: CamSpace.s4),
        decoration:
            const BoxDecoration(border: Border(bottom: BorderSide(color: CamColors.border))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            tab(_Tab.all, t.tabAll(rows.length)),
            const SizedBox(width: CamSpace.s4),
            tab(_Tab.action, t.tabAction(actionCount), alert: actionCount > 0),
            const SizedBox(width: CamSpace.s4),
            tab(_Tab.pending, t.tabPending(pendingCount)),
            const SizedBox(width: CamSpace.s4),
            tab(_Tab.approved, t.tabApproved(approvedCount)),
          ]),
        ),
      ),

      // Toolbar: the search grows (up to 360px) beside the filter and
      // refresh, as react-web's flex row; the filter wraps under it when
      // there is no room.
      Padding(
        padding: const EdgeInsets.only(bottom: CamSpace.s4),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: CamSpace.s3,
          runSpacing: CamSpace.s3,
          children: [
            LayoutBuilder(builder: (context, c) {
              final refresh = Tooltip(
                message: t.refresh,
                child: CamButton(
                  label: '↻',
                  primary: false,
                  onPressed: () => ref.invalidate(respondentDataProvider),
                ),
              );
              return SizedBox(
                width: c.maxWidth,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _search,
                          onChanged: (_) => setState(() {}),
                          style: CamType.style(size: CamType.sizeBase),
                          decoration: InputDecoration(
                            hintText: t.search,
                            hintStyle:
                                CamType.style(size: CamType.sizeBase, color: CamColors.textMuted),
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: CamSpace.s3, vertical: 10),
                            filled: true,
                            fillColor: CamColors.surface,
                            enabledBorder: control,
                            focusedBorder: control.copyWith(
                                borderSide: const BorderSide(color: CamColors.green, width: 2)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!multipleStreams) ...[const SizedBox(width: CamSpace.s3), refresh],
                ]),
              );
            }),
            if (multipleStreams)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: CamSpace.s3),
                  decoration: BoxDecoration(
                    color: CamColors.surface,
                    border: Border.all(color: CamColors.borderStrong),
                    borderRadius: BorderRadius.circular(CamSpace.radiusSm),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _stream,
                      style: CamType.style(size: CamType.sizeBase),
                      onChanged: (v) => setState(() => _stream = v ?? 'ALL'),
                      items: [
                        DropdownMenuItem(value: 'ALL', child: Text(t.allCampaigns)),
                        DropdownMenuItem(value: 'ONEFOP', child: Text(t.onefopOption)),
                        DropdownMenuItem(value: 'DSMO', child: Text(t.dsmoOption)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: CamSpace.s2),
                Tooltip(
                  message: t.refresh,
                  child: CamButton(
                    label: '↻',
                    primary: false,
                    onPressed: () => ref.invalidate(respondentDataProvider),
                  ),
                ),
              ]),
          ],
        ),
      ),

      if (async.isLoading && data == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s5),
          child: Text(t.loading, style: camHomeBody().copyWith(color: CamColors.textMuted)),
        )
      else if (async.hasError && data == null)
        _Notice(
          error: true,
          child: Row(children: [
            Expanded(child: Text(t.errorLoading, style: camHomeBody())),
            CamButton(
                label: t.retry,
                primary: false,
                small: true,
                onPressed: () => ref.invalidate(respondentDataProvider)),
          ]),
        )
      else if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rows.isNotEmpty ? t.emptyNoResultsTitle : t.emptyNoneTitle,
                  style: CamType.style(size: CamType.sizeSm, weight: FontWeight.w600)),
              const SizedBox(height: CamSpace.s1),
              Text(rows.isNotEmpty ? t.emptyNoResultsBody : t.emptyNoneBody,
                  style: camHomeBody().copyWith(color: CamColors.textMuted)),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: CamSpace.s3),
                  child: CamButton(label: t.newSurvey, onPressed: widget.onNew),
                ),
            ],
          ),
        )
      else
        CamCardList(children: [for (final r in shown) _row(r, t, live)]),

      // Footnote: the certificate is on the establishment page.
      Padding(
        padding: const EdgeInsets.only(top: CamSpace.s6),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('${t.attestationNotice} ', style: camHomeMeta()),
            CamHomeLink(t.attestationLink, onTap: () => widget.actions.goTo('etablissement')),
            Text('.', style: camHomeMeta()),
          ],
        ),
      ),
    ]);
  }

  Widget _row(_Row r, _T t, Set<String> live) {
    final e = r.entry;
    final status = '${e.raw['status'] ?? ''}';
    final label = e.dsmo ? t.dsmoStatus(status) : t.onefopStatus(status);
    final hasPdf = e.dsmo
        ? ((e.raw['pdfUrl'] as String?)?.isNotEmpty == true || e.group == EntryGroup.approved)
        : e.group != EntryGroup.draft;
    final correction = status == 'CORRECTION_REQUESTED';
    return CamHomeRow(
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(r.subtitle,
              style: CamType.style(size: CamType.sizeSm, weight: FontWeight.w600, height: CamType.lineUi)),
          Text('${_date(e.date, t)} · ${t.period(e.period)}', style: camHomeMeta()),
        ],
      ),
      side: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CamSpace.s2,
            runSpacing: CamSpace.s2,
            children: [
              CamBadge(label, kind: badgeKind(e.group)),
              if (correction && !live.contains(e.period))
                CamButton(
                  label: '${t.correctAndResubmit} →',
                  primary: false,
                  small: true,
                  onPressed: () => widget.actions.openWizard(e),
                ),
              if (e.group == EntryGroup.draft)
                CamButton(
                  label: '${t.continueButton} →',
                  primary: false,
                  small: true,
                  onPressed: () => widget.actions.openWizard(e),
                ),
              if (hasPdf)
                Tooltip(
                  message: t.downloadPdf,
                  child: CamButton(
                    label: t.pdf,
                    primary: false,
                    small: true,
                    onPressed: () => widget.openPdf(e),
                  ),
                ),
            ],
          ),
          if (correction)
            Padding(
              padding: const EdgeInsets.only(top: CamSpace.s2),
              child: _Notice(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${t.correctionTitle} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(
                        text: (e.raw['rejectionReason'] as String?)?.isNotEmpty == true
                            ? e.raw['rejectionReason'] as String
                            : t.correctionFallback),
                  ]),
                  style: camHomeBody(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `.cam-admin-notice--warn` / `--error`.
class _Notice extends StatelessWidget {
  final Widget child;
  final bool error;
  const _Notice({required this.child, this.error = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: CamSpace.s3, horizontal: CamSpace.s4),
      decoration: BoxDecoration(
        color: error ? CamColors.errorBg : CamColors.warningBg,
        border: Border(
          top: BorderSide(color: error ? CamColors.errorBorder : CamHomeColors.warningBorder),
          right: BorderSide(color: error ? CamColors.errorBorder : CamHomeColors.warningBorder),
          bottom: BorderSide(color: error ? CamColors.errorBorder : CamHomeColors.warningBorder),
          left: BorderSide(width: 3, color: error ? CamColors.error : const Color(0xFFE8A020)),
        ),
      ),
      child: child,
    );
  }
}
