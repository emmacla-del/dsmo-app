// lib/screens/respondent/respondent_pages.dart
// ══════════════════════════════════════════════════════════════
// The respondent's pages, ported from react-web (design/homepage-redesign):
//   • RespondentHomePage — app/home/page.tsx: who this is, this campaign's
//     survey (its state, the four-step track, one action), earlier
//     declarations, the latest messages.
//   • RespondentMessagesPage — app/home/messages/page.tsx.
//   • RespondentHelpPage — app/home/aide/page.tsx.
// Same wording and order; no cards, sections divided by hairlines.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../ui/cam/cam_home_widgets.dart';
import '../../ui/cam/cam_period.dart';
import '../../ui/cam/cam_tokens.dart';
import 'respondent_data.dart';
import 'respondent_text.dart';

/// What the pages ask the shell to do.
class RespondentActions {
  /// « Répondre à l'enquête »: the account's own questionnaire.
  final VoidCallback takeSurvey;

  /// « Reprendre la saisie » / « Corriger »: the filing's wizard.
  final void Function(RespondentEntry entry) openWizard;

  /// « Télécharger une copie (PDF) » / « Voir mon dossier ».
  final void Function(RespondentEntry entry) openPdf;

  /// The rail's destinations, by slug.
  final void Function(String slug) goTo;

  const RespondentActions({
    required this.takeSurvey,
    required this.openWizard,
    required this.openPdf,
    required this.goTo,
  });
}

enum EntryGroup { draft, pending, approved, correction, rejected }

class RespondentEntry {
  final String id;
  final bool dsmo;
  final EntryGroup group;
  final String period;
  final DateTime? date;
  final Map<String, dynamic> raw;
  const RespondentEntry(this.id, this.dsmo, this.group, this.period, this.date, this.raw);
}

const _dsmoGroups = {
  'DRAFT': EntryGroup.draft,
  'SUBMITTED': EntryGroup.pending,
  'DIVISION_APPROVED': EntryGroup.pending,
  'REGION_APPROVED': EntryGroup.pending,
  'FINAL_APPROVED': EntryGroup.approved,
  'REJECTED': EntryGroup.rejected,
};
const _onefopGroups = {
  'DRAFT': EntryGroup.draft,
  'PENDING_REVIEW': EntryGroup.pending,
  'CORRECTION_REQUESTED': EntryGroup.correction,
  'APPROVED': EntryGroup.approved,
  'REJECTED': EntryGroup.rejected,
};

DateTime? _date(Object? v) => DateTime.tryParse('${v ?? ''}');

/// Today, for the days left before the deadline; a test sets a fixed day
/// so the count, and the golden image, do not change from day to day.
@visibleForTesting
DateTime Function() respondentNow = DateTime.now;

/// Every filing, newest first (react-web allEntries).
List<RespondentEntry> respondentEntries(RespondentData d, bool en) {
  final list = <RespondentEntry>[
    for (final x in d.dsmo)
      RespondentEntry(
        '${x['id']}',
        true,
        _dsmoGroups[x['status']] ?? EntryGroup.pending,
        x['year'] != null ? '${x['year']}' : '—',
        _date(x['updatedAt']) ?? _date(x['createdAt']),
        x,
      ),
    for (final x in d.onefop)
      RespondentEntry(
        '${x['id']}',
        false,
        _onefopGroups[x['status']] ?? EntryGroup.pending,
        (x['quarterCode'] ?? x['period']) != null
            ? referencePeriodLabel('${x['quarterCode'] ?? x['period']}', en)
            : '—',
        _date(x['submittedAt']) ?? _date(x['updatedAt']) ?? _date(x['createdAt']),
        x,
      ),
  ];
  list.sort((a, b) {
    if (a.date == null && b.date == null) return 0;
    if (a.date == null) return 1;
    if (b.date == null) return -1;
    return b.date!.compareTo(a.date!);
  });
  return list;
}

CamBadgeKind badgeKind(EntryGroup g) => switch (g) {
      EntryGroup.draft => CamBadgeKind.neutral,
      EntryGroup.pending => CamBadgeKind.info,
      EntryGroup.approved => CamBadgeKind.success,
      EntryGroup.correction => CamBadgeKind.warning,
      EntryGroup.rejected => CamBadgeKind.error,
    };

String groupLabel(RespondentText t, EntryGroup g) => switch (g) {
      EntryGroup.draft => t.statusDraft,
      EntryGroup.approved => t.statusApproved,
      EntryGroup.correction => t.statusCorrection,
      EntryGroup.rejected => t.statusRefused,
      EntryGroup.pending => t.statusPending,
    };

/// The page column (`.cam-home-main` + `.cam-home-page`).
class RespondentPageFrame extends StatelessWidget {
  final List<Widget> children;
  const RespondentPageFrame({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Padding(
      padding: wide
          ? const EdgeInsets.symmetric(vertical: CamSpace.s6, horizontal: CamSpace.s5)
          : const EdgeInsets.symmetric(vertical: CamSpace.s5, horizontal: CamSpace.s4),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

// ── Home ──────────────────────────────────────────────────────────

class RespondentHomePage extends ConsumerWidget {
  final RespondentActions actions;
  const RespondentHomePage({super.key, required this.actions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RespondentText.of(context);
    final async = ref.watch(respondentDataProvider);
    final data = async.valueOrNull;
    final loading = async.isLoading && data == null;
    final d = data ?? const RespondentData();

    final company = d.company;
    final quarter = d.quarter;
    final open = quarter?['isOpen'] == true;
    final campaign = campaignPhrase(quarter, t.en);
    final typeLabel = respondentTypeLabel(company?['entityType'] as String?, t.en);

    final all = respondentEntries(d, t.en);
    final code = quarter?['code'] as String?;
    bool same(RespondentEntry e) =>
        code != null && (e.raw['quarterCode'] == code || e.raw['period'] == code);
    final campaignEntries = code == null ? <RespondentEntry>[] : all.where(same).toList();
    RespondentEntry? firstOf(bool Function(RespondentEntry) f) {
      for (final e in campaignEntries) {
        if (f(e)) return e;
      }
      return null;
    }

    final live = firstOf((e) => e.group == EntryGroup.approved || e.group == EntryGroup.pending);
    final openCorrection = live == null ? firstOf((e) => e.group == EntryGroup.correction) : null;
    final submission =
        live ?? openCorrection ?? (campaignEntries.isEmpty ? null : campaignEntries.first);
    final endorsedAlongside =
        openCorrection != null ? firstOf((e) => e.group == EntryGroup.approved) : null;
    final state = submission?.group;
    final correctionReason =
        state == EntryGroup.correction ? submission?.raw['rejectionReason'] as String? : null;

    final location = [company?['subdivision'], company?['department'], company?['region']]
        .where((v) => v != null && '$v'.isNotEmpty)
        .join(', ');
    final identity = [typeLabel, company?['establishmentId'], location]
        .where((v) => v != null && '$v'.isNotEmpty)
        .join(' · ');
    final earlier =
        all.where((e) => e != submission && e != endorsedAlongside).take(3).toList();
    final messages = d.notifications.take(2).toList();

    final stateText = !open
        ? t.campaignClosedNotice
        : loading
            ? t.loading
            : switch (state) {
                null => t.statusNone,
                EntryGroup.draft => t.surveyDraft,
                EntryGroup.pending => t.surveyPending,
                EntryGroup.approved => t.surveyApproved,
                EntryGroup.correction => t.surveyCorrection,
                EntryGroup.rejected => t.surveyRejected,
              };
    final trackState = switch (state) {
      null => SurveyTrackState.none,
      EntryGroup.draft => SurveyTrackState.draft,
      EntryGroup.correction => SurveyTrackState.correction,
      EntryGroup.pending => SurveyTrackState.pending,
      EntryGroup.approved => SurveyTrackState.approved,
      EntryGroup.rejected => SurveyTrackState.rejected,
    };

    // On a phone the survey's actions run the full width of the screen.
    final phone = MediaQuery.sizeOf(context).width < 600;

    // Days left to file, while the survey is still the respondent's to do.
    final deadlineAt = DateTime.tryParse('${quarter?['deadline'] ?? ''}')?.toLocal();
    final toDo = state == null || state == EntryGroup.draft || state == EntryGroup.correction;
    int? daysLeft;
    if (open && toDo && deadlineAt != null) {
      final now = respondentNow();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(deadlineAt.year, deadlineAt.month, deadlineAt.day);
      final n = due.difference(today).inDays;
      if (n >= 0) daysLeft = n;
    }

    if (loading) {
      return RespondentPageFrame(children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s5),
          child: Text(t.loading, style: camHomeBody().copyWith(color: CamColors.textMuted)),
        ),
      ]);
    }

    return RespondentPageFrame(children: [
      // Who this is.
      CamHomeHead(
        title: (company?['name'] as String?)?.isNotEmpty == true
            ? company!['name'] as String
            : t.welcomeTitle,
        lede: identity,
      ),

      // The one thing to do: this campaign's survey.
      CamHomeSection(flag: true, children: [
        CamHomeH2(campaign ?? (quarter?['label'] as String?) ?? t.campaignStatusTitle),
        if (daysLeft != null)
          Padding(
            padding: const EdgeInsets.only(bottom: CamSpace.s3),
            child: Semantics(
              container: true,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: CamSpace.s2,
                children: [
                  Text(t.daysLeft(daysLeft),
                      style: TextStyle(
                        fontFamily: CamType.serif,
                        fontSize: 34,
                        height: 1.05,
                        fontWeight: FontWeight.w600,
                        color: daysLeft <= 7 ? CamColors.amberText : CamColors.greenDark,
                      )),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(t.daysLeftTail, style: camHomeBody()),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: CamSpace.s2),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CamSpace.s2,
            runSpacing: CamSpace.s2,
            children: [
              if (quarter != null && !open) CamBadge(t.campaignClosedBadge),
              if (open && submission != null)
                CamBadge(groupLabel(t, submission.group), kind: badgeKind(submission.group)),
              Text(stateText, style: camHomeBody()),
            ],
          ),
        ),
        if (open)
          CamSurveyTrack(
            state: trackState,
            stepNames: t.trackSteps,
            stateLabels: t.trackStates,
            groupLabel: t.trackLabel,
          ),
        if (open && correctionReason != null && correctionReason.isNotEmpty)
          Text(correctionReason, style: camHomeBody()),
        if (open && endorsedAlongside != null)
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s2),
            child: Text(t.surveyAlsoEndorsed, style: camHomeBody()),
          ),
        if (open && quarter?['deadline'] != null)
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s2),
            child: Text(
                t.deadline(formatDoualaDate(quarter!['deadline']) ?? '${quarter['deadline']}'),
                style: camHomeMeta()),
          ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s3),
            child: Wrap(
              spacing: CamSpace.s2,
              runSpacing: CamSpace.s2,
              children: [
                if (state == null)
                  CamButton(label: '${t.takeSurvey} →', block: phone, onPressed: actions.takeSurvey),
                if ((state == EntryGroup.draft || state == EntryGroup.correction) && submission != null)
                  CamButton(
                    label: '${state == EntryGroup.draft ? t.resumeDraft : t.correctSurvey} →',
                    block: phone,
                    onPressed: () => actions.openWizard(submission),
                  ),
                if (endorsedAlongside != null)
                  CamButton(
                    label: t.downloadReceipt,
                    primary: false,
                    onPressed: () => actions.openPdf(endorsedAlongside),
                  ),
                if ((state == EntryGroup.pending ||
                        state == EntryGroup.approved ||
                        state == EntryGroup.rejected) &&
                    submission != null)
                  CamButton(
                    label: state == EntryGroup.rejected ? t.viewFiling : t.downloadReceipt,
                    primary: false,
                    onPressed: () => actions.openPdf(submission),
                  ),
              ],
            ),
          ),
      ]),

      // Earlier declarations: only when there are some.
      if (earlier.isNotEmpty)
        CamHomeSection(children: [
          CamHomeH2(t.earlierHeading,
              trailing: CamHomeLink(t.viewAllSubmissions, onTap: () => actions.goTo('declarations'))),
          for (final e in earlier)
            CamHomeRow(
              main: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.period,
                      style: CamType.style(
                          size: CamType.sizeSm, weight: FontWeight.w600, height: CamType.lineUi)),
                  Text('${e.dsmo ? '${t.dsmoDeclaration} · ' : ''}${formatSubmissionDate(e.date)}',
                      style: camHomeMeta()),
                ],
              ),
              side: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CamSpace.s2,
                runSpacing: CamSpace.s2,
                children: [
                  CamBadge(groupLabel(t, e.group), kind: badgeKind(e.group)),
                  if (e.group == EntryGroup.draft || e.group == EntryGroup.correction)
                    CamButton(
                      label: e.group == EntryGroup.draft ? t.continueDraft : t.correct,
                      primary: false,
                      small: true,
                      onPressed: () => actions.openWizard(e),
                    )
                  else
                    CamButton(
                      label: t.downloadReceipt,
                      primary: false,
                      small: true,
                      onPressed: () => actions.openPdf(e),
                    ),
                ],
              ),
            ),
        ]),

      // Messages: only when there are some.
      if (messages.isNotEmpty)
        CamHomeSection(children: [
          CamHomeH2(t.latestMessages,
              trailing: CamHomeLink(t.viewAllMessages, onTap: () => actions.goTo('messages'))),
          for (final m in messages) _MessageRow(message: m, t: t, preview: true),
        ]),
    ]);
  }
}

/// One message, as on the home page (preview) or the messages page.
class _MessageRow extends StatelessWidget {
  final Map<String, dynamic> message;
  final RespondentText t;
  final bool preview;
  final VoidCallback? onMarkRead;
  final bool marking;
  final VoidCallback? onOpenLink;
  const _MessageRow({
    required this.message,
    required this.t,
    this.preview = false,
    this.onMarkRead,
    this.marking = false,
    this.onOpenLink,
  });

  @override
  Widget build(BuildContext context) {
    final unread = message['readAt'] == null;
    final created = '${message['createdAt'] ?? ''}';
    final body = '${message['body'] ?? ''}';
    final shown = preview && body.length > 180 ? '${body.substring(0, 180)}…' : body;
    return CamHomeRow(
      stacked: true,
      onTap: !preview && unread ? onMarkRead : null,
      main: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CamSpace.s3,
            runSpacing: CamSpace.s1,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CamSpace.s2,
                children: [
                  if (unread) CamBadge(t.unreadBadge, kind: CamBadgeKind.success),
                  Text('${message['subject'] ?? ''}',
                      style: CamType.style(
                          size: CamType.sizeSm,
                          weight: unread ? FontWeight.w700 : FontWeight.w600,
                          height: CamType.lineUi)),
                ],
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CamSpace.s3,
                children: [
                  Text(
                      formatDoualaDate(created) ??
                          (created.length >= 10 ? created.substring(0, 10) : created),
                      style: camHomeMeta()),
                  if (!preview && unread)
                    CamHomeLink(t.markAsRead, onTap: marking ? null : onMarkRead),
                ],
              ),
            ],
          ),
          const SizedBox(height: CamSpace.s1),
          Text(shown, style: preview ? camHomeMeta() : camHomeBody()),
          if (!preview && (message['linkHref'] as String?)?.isNotEmpty == true)
            Align(
              alignment: Alignment.centerLeft,
              child: CamHomeLink(t.viewDetails, onTap: onOpenLink),
            ),
        ],
      ),
    );
  }
}

// ── Messages ──────────────────────────────────────────────────────

class RespondentMessagesPage extends ConsumerStatefulWidget {
  final void Function(String href) openLink;
  const RespondentMessagesPage({super.key, required this.openLink});

  @override
  ConsumerState<RespondentMessagesPage> createState() => _RespondentMessagesPageState();
}

class _RespondentMessagesPageState extends ConsumerState<RespondentMessagesPage> {
  bool _unreadOnly = false;
  String? _marking;
  RespondentData? _local;

  Future<void> _markRead(Map<String, dynamic> n) async {
    if (n['readAt'] != null) return;
    final id = '${n['id']}';
    setState(() => _marking = id);
    try {
      await markNotificationRead(ref.read(apiClientProvider), id);
      final current = _local ?? ref.read(respondentDataProvider).valueOrNull;
      if (current != null && mounted) setState(() => _local = current.withNotificationRead(id));
    } catch (_) {
      // Best effort, as on the site.
    } finally {
      if (mounted) setState(() => _marking = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = RespondentText.of(context);
    final async = ref.watch(respondentDataProvider);
    final data = _local ?? async.valueOrNull;
    final all = data?.notifications ?? const <Map<String, dynamic>>[];
    final unread = all.where((n) => n['readAt'] == null).length;
    final shown = _unreadOnly ? all.where((n) => n['readAt'] == null).toList() : all;

    Widget tab(String label, bool selected, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(
                      width: 2, color: selected ? CamColors.green : Colors.transparent)),
            ),
            child: Text(label,
                style: CamType.style(
                    size: CamType.sizeSm,
                    weight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? CamColors.green : CamColors.textMuted)),
          ),
        );

    return RespondentPageFrame(children: [
      CamHomeHead(title: t.navMessages, lede: t.messagesSubtitle),
      Container(
        margin: const EdgeInsets.only(bottom: CamSpace.s4),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: CamColors.border))),
        child: Row(children: [
          tab(t.tabAll(all.length), !_unreadOnly, () => setState(() => _unreadOnly = false)),
          const SizedBox(width: CamSpace.s4),
          tab(t.tabUnread(unread), _unreadOnly, () => setState(() => _unreadOnly = true)),
        ]),
      ),
      if (async.isLoading && data == null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s5),
          child: Text(t.loading, style: camHomeBody().copyWith(color: CamColors.textMuted)),
        )
      else if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s5),
          child: Text(_unreadOnly ? t.emptyUnread : t.emptyAll,
              style: camHomeBody().copyWith(color: CamColors.textMuted)),
        )
      else
        CamCardList(children: [
          for (final n in shown)
            _MessageRow(
              message: n,
              t: t,
              marking: _marking == '${n['id']}',
              onMarkRead: () => _markRead(n),
              onOpenLink: () => widget.openLink('${n['linkHref']}'),
            ),
        ]),
    ]);
  }
}

// ── Help ──────────────────────────────────────────────────────────

class RespondentHelpPage extends ConsumerWidget {
  const RespondentHelpPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = RespondentText.of(context);
    final company = ref.watch(respondentDataProvider).valueOrNull?.company;
    final region = company?['region'] as String?;
    final department = company?['department'] as String?;
    final subdivision = company?['subdivision'] as String?;

    Widget channel(String title, String desc, String value, String button, bool primary, Uri uri) =>
        CamHomeRow(
          main: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  style: CamType.style(
                      size: CamType.sizeSm, weight: FontWeight.w600, height: CamType.lineUi)),
              Text(desc, style: camHomeMeta()),
              Text(value, style: camHomeBody()),
            ],
          ),
          side: CamButton(
            label: button,
            primary: primary,
            small: true,
            onPressed: () => launchUrl(uri, mode: LaunchMode.externalApplication),
          ),
        );

    return RespondentPageFrame(children: [
      CamHomeHead(title: t.helpTitle, lede: t.helpSubtitle),
      CamHomeSection(children: [
        CamHomeH2(t.supportHeading, trailing: Text(t.supportHours, style: camHomeMeta())),
        channel(t.whatsappTitle, t.whatsappDesc, kSiteWhatsappDisplay, t.whatsappButton, true,
            Uri.parse(kSiteWhatsappHref)),
        channel(t.emailTitle, t.emailDesc, kSiteEmail, t.emailButton, false,
            Uri(scheme: 'mailto', path: kSiteEmail)),
      ]),
      CamHomeSection(children: [
        CamHomeH2(t.delegationHeading),
        Padding(
          padding: const EdgeInsets.only(bottom: CamSpace.s3),
          child: Text(t.delegationDesc, style: camHomeMeta()),
        ),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: t.regionName(region?.isNotEmpty == true ? region! : t.noLocation)),
            if (department?.isNotEmpty == true) TextSpan(text: '\n${t.departmentName(department!)}'),
            if (subdivision?.isNotEmpty == true) ...[
              TextSpan(text: '\n${t.subdivision} : '),
              TextSpan(text: subdivision, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ]),
          style: camHomeBody(),
        ),
      ]),
      CamHomeSection(children: [
        CamHomeH2(t.guideHeading),
        Text(t.guideDesc, style: camHomeMeta()),
      ]),
    ]);
  }
}
