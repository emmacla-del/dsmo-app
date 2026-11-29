// lib/screens/respondent/respondent_shell.dart
// ══════════════════════════════════════════════════════════════
// The respondent's space, ported from react-web app/home/layout.tsx
// (design/homepage-redesign): the white CAMLEAP masthead with « ☰ Menu »
// below 900px, and a rail — a drawer on a phone, a column from 900px —
// holding the survey's action, the five destinations (Accueil, Mes
// enquêtes, Messages, Établissement & Paramètres, Aide) with their counts,
// and at its foot the establishment, its type, the campaign line and
// « Se déconnecter ».
//
// On a phone (below 900px) the drawer gives way to a bottom tab bar:
// Accueil, Mes enquêtes, Messages, Établissement. Aide and « Se
// déconnecter » sit at the foot of the Établissement tab. An account still
// awaiting approval keeps the menu and drawer, as it has no tabs to show.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/user.dart';
import '../../ui/cam/cam_home_widgets.dart';
import '../../ui/cam/cam_masthead.dart';
import '../../ui/cam/cam_period.dart';
import '../../ui/cam/cam_tokens.dart';
import 'respondent_data.dart';
import 'respondent_declarations_page.dart';
import 'respondent_establishment_page.dart';
import 'respondent_pages.dart';
import 'respondent_text.dart';

/// Drafts and corrections waiting on the respondent (the rail's and the
/// tab bar's count on « Mes enquêtes »).
int respondentActionCount(RespondentData? d) {
  if (d == null) return 0;
  final live = {
    for (final s in d.onefop)
      if (s['status'] == 'APPROVED' || s['status'] == 'PENDING_REVIEW')
        s['quarterCode'] ?? s['period'],
  }..remove(null);
  return d.dsmo.where((x) => x['status'] == 'DRAFT').length +
      d.onefop
          .where((s) =>
              (s['status'] == 'DRAFT' || s['status'] == 'CORRECTION_REQUESTED') &&
              !live.contains(s['quarterCode'] ?? s['period']))
          .length;
}

/// What the shell needs from the app: the survey and declaration flows,
/// a filing's PDF and sign-out.
class RespondentHost {
  /// The account's own questionnaire for the open campaign.
  final Future<void> Function() openOnefop;

  /// The DSMO declaration wizard.
  final Future<void> Function() openDsmo;

  /// The chooser (react-web NewDeclarationDialog): « Nouvelle enquête », or
  /// the survey when the account's structure type is unknown.
  final Future<void> Function() openChooser;

  /// A filing's PDF ([dsmo]: a DSMO declaration, else an ONEFOP survey).
  final Future<void> Function(bool dsmo, String id) openPdf;

  final Future<void> Function() logout;

  const RespondentHost({
    required this.openOnefop,
    required this.openDsmo,
    required this.openChooser,
    required this.openPdf,
    required this.logout,
  });
}

class RespondentShell extends ConsumerStatefulWidget {
  final User user;
  final RespondentHost host;
  const RespondentShell({super.key, required this.user, required this.host});

  @override
  ConsumerState<RespondentShell> createState() => _RespondentShellState();
}

class _RespondentShellState extends ConsumerState<RespondentShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  String _page = 'home';

  bool get _awaitingApproval => isCompanyAwaitingApproval(widget.user);

  void _goTo(String slug) {
    _scaffold.currentState?.closeDrawer();
    setState(() => _page = slug);
    if (slug == 'home' || slug == 'messages') ref.invalidate(respondentDataProvider);
  }

  /// A message's link (« Consulter → ») to the page it names.
  static String _slugFor(String href) {
    final path = Uri.tryParse(href)?.path ?? href;
    for (final slug in ['declarations', 'messages', 'etablissement', 'aide']) {
      if (path.startsWith('/home/$slug')) return slug;
    }
    return 'home';
  }

  RespondentActions get _actions => RespondentActions(
        takeSurvey: () {
          final entity = ref.read(respondentDataProvider).valueOrNull?.company?['entityType'];
          (entity != null ? widget.host.openOnefop : widget.host.openChooser)();
        },
        openWizard: (e) => (e.dsmo ? widget.host.openDsmo : widget.host.openOnefop)(),
        openPdf: (e) {
          // As on the site: a DSMO filing opens its PDF; an ONEFOP one
          // opens « Mes enquêtes », where its copy is.
          if (e.dsmo) {
            widget.host.openPdf(true, e.id);
          } else {
            _goTo('declarations');
          }
        },
        goTo: _goTo,
      );

  @override
  Widget build(BuildContext context) {
    final t = RespondentText.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final data = ref.watch(respondentDataProvider).valueOrNull;
    final rail = _Rail(
      t: t,
      user: widget.user,
      data: data,
      current: _page,
      awaitingApproval: _awaitingApproval,
      onGo: _goTo,
      onSurvey: () {
        _scaffold.currentState?.closeDrawer();
        _actions.takeSurvey();
      },
      onResume: (dsmo) {
        _scaffold.currentState?.closeDrawer();
        (dsmo ? widget.host.openDsmo : widget.host.openOnefop)();
      },
      onLogout: widget.host.logout,
    );

    // Phone: a bottom tab bar instead of the drawer, once the account is approved.
    final tabs = !wide && !_awaitingApproval;

    final masthead = AppMasthead(
      workspace: true,
      tools: [
        if (!wide && !tabs)
          _MenuButton(
            t: t,
            onTap: () => _scaffold.currentState?.openDrawer(),
          ),
      ],
    );

    final Widget page = switch (_page) {
      'declarations' => RespondentDeclarationsPage(
          actions: _actions,
          onNew: () => widget.host.openChooser(),
          openPdf: (e) => widget.host.openPdf(e.dsmo, e.id),
        ),
      'etablissement' => tabs
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RespondentEstablishmentPage(user: widget.user),
              _AccountFoot(t: t, onHelp: () => _goTo('aide'), onLogout: widget.host.logout),
            ])
          : RespondentEstablishmentPage(user: widget.user),
      'messages' => RespondentMessagesPage(openLink: (href) => _goTo(_slugFor(href))),
      'aide' => const RespondentHelpPage(),
      _ => RespondentHomePage(actions: _actions),
    };
    // The document scrolls as one, masthead included, as on the site.
    final Widget body = RefreshIndicator(
        color: CamColors.green,
        onRefresh: () async => ref.invalidate(respondentDataProvider),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (!wide) SliverToBoxAdapter(child: masthead),
            SliverToBoxAdapter(child: page),
          ],
        ),
      );

    return PopScope(
      // Android's back on another tab returns to Accueil before leaving.
      canPop: !tabs || _page == 'home',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo('home');
      },
      child: Scaffold(
      key: _scaffold,
      backgroundColor: CamColors.bg,
      bottomNavigationBar: tabs
          ? _TabBar(
              t: t,
              current: _page,
              surveysCount: respondentActionCount(data),
              unread: data?.unreadCount ?? 0,
              onGo: (slug) {
                if (slug == _page) {
                  ref.invalidate(respondentDataProvider);
                } else {
                  _goTo(slug);
                }
              },
            )
          : null,
      drawer: wide || tabs
          ? null
          : Drawer(
              width: (MediaQuery.sizeOf(context).width * 0.86).clamp(0, 280).toDouble(),
              backgroundColor: CamColors.surface,
              shape: const RoundedRectangleBorder(),
              child: SafeArea(child: rail),
            ),
      body: wide
          ? Column(children: [
              masthead,
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    width: 280,
                    decoration: const BoxDecoration(
                      color: CamColors.surface,
                      border: Border(right: BorderSide(color: CamColors.border)),
                    ),
                    child: rail,
                  ),
                  Expanded(child: body),
                ]),
              ),
            ])
          : body,
      ),
    );
  }
}

/// The phone's bottom tab bar (Material 3 NavigationBar in the CAM-LEAP
/// colours). « Aide » has no tab of its own: it opens from the
/// Établissement tab, which stays selected.
class _TabBar extends StatelessWidget {
  final RespondentText t;
  final String current;
  final int surveysCount;
  final int unread;
  final ValueChanged<String> onGo;
  const _TabBar({
    required this.t,
    required this.current,
    required this.surveysCount,
    required this.unread,
    required this.onGo,
  });

  static const _slugs = ['home', 'declarations', 'messages', 'etablissement'];

  @override
  Widget build(BuildContext context) {
    final index = switch (current) {
      'declarations' => 1,
      'messages' => 2,
      'etablissement' || 'aide' => 3,
      _ => 0,
    };
    Widget icon(IconData data, int count, {bool dot = false}) => count > 0
        ? Badge(
            label: dot ? null : Text('$count'),
            smallSize: 9,
            backgroundColor: dot ? CamColors.error : CamHomeColors.warning,
            textColor: CamColors.surface,
            child: Icon(data),
          )
        : Icon(data);
    final label = CamType.style(size: 12, weight: FontWeight.w600, height: 1.2);
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          height: 68,
          backgroundColor: CamColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          indicatorColor: CamColors.primaryTint,
          labelTextStyle: WidgetStateProperty.resolveWith((s) => label.copyWith(
              color: s.contains(WidgetState.selected) ? CamColors.greenDark : CamColors.textMuted)),
          iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected) ? CamColors.greenDark : CamColors.textMuted)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => onGo(_slugs[i]),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: t.navHome,
            ),
            NavigationDestination(
              icon: icon(Icons.assignment_outlined, surveysCount),
              selectedIcon: icon(Icons.assignment, surveysCount),
              label: t.navSurveys,
            ),
            NavigationDestination(
              icon: icon(Icons.chat_bubble_outline, unread, dot: true),
              selectedIcon: icon(Icons.chat_bubble, unread, dot: true),
              label: t.navMessages,
              tooltip: unread > 0 ? t.unreadTooltip(unread) : null,
            ),
            NavigationDestination(
              icon: const Icon(Icons.business_outlined),
              selectedIcon: const Icon(Icons.business),
              label: t.navEstablishmentShort,
            ),
          ],
        ),
      ),
    );
  }
}

/// At the foot of the Établissement tab on a phone: help and sign-out,
/// which the drawer's foot held before.
class _AccountFoot extends StatelessWidget {
  final RespondentText t;
  final VoidCallback onHelp;
  final Future<void> Function() onLogout;
  const _AccountFoot({required this.t, required this.onHelp, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(CamSpace.s4, 0, CamSpace.s4, CamSpace.s6),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CamHomeSection(children: [
            CamHomeH2(t.navHelp),
            Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s3),
              child: Text(t.helpSubtitle, style: camHomeBody()),
            ),
            Wrap(spacing: CamSpace.s2, runSpacing: CamSpace.s2, children: [
              CamButton(label: t.helpOpen, primary: false, onPressed: onHelp),
              CamButton(label: t.logout, primary: false, onPressed: () => onLogout()),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// `.cam-home-menu-button`: « ☰ Menu », below 900px.
class _MenuButton extends StatelessWidget {
  final RespondentText t;
  final VoidCallback onTap;
  const _MenuButton({required this.t, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: t.openMenu,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CamSpace.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: CamSpace.s3),
          decoration: BoxDecoration(
            border: Border.all(color: CamColors.borderStrong),
            borderRadius: BorderRadius.circular(CamSpace.radiusSm),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('☰', style: CamType.style(size: CamType.sizeSm)),
            const SizedBox(width: CamSpace.s2),
            Text(t.menuLabel, style: CamType.style(size: CamType.sizeSm)),
          ]),
        ),
      ),
    );
  }
}

/// `.cam-home-rail`.
class _Rail extends StatelessWidget {
  final RespondentText t;
  final User user;
  final RespondentData? data;
  final String current;
  final bool awaitingApproval;
  final ValueChanged<String> onGo;
  final VoidCallback onSurvey;
  final ValueChanged<bool> onResume;
  final Future<void> Function() onLogout;

  const _Rail({
    required this.t,
    required this.user,
    required this.data,
    required this.current,
    required this.awaitingApproval,
    required this.onGo,
    required this.onSurvey,
    required this.onResume,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final d = data;
    final quarter = d?.quarter;
    final code = quarter?['code'] as String?;

    // The open campaign's filing, as the layout picks it (activeSubmission).
    Map<String, dynamic>? active;
    if (code != null && d != null) {
      final matches =
          d.onefop.where((s) => (s['quarterCode'] ?? s['period']) == code).toList();
      Map<String, dynamic>? find(bool Function(Map<String, dynamic>) f) {
        for (final s in matches) {
          if (f(s)) return s;
        }
        return null;
      }

      active = find((s) => s['status'] == 'APPROVED' || s['status'] == 'PENDING_REVIEW') ??
          find((s) => s['status'] == 'CORRECTION_REQUESTED') ??
          find((s) => s['status'] == 'DRAFT') ??
          (matches.isEmpty ? null : matches.first);
    }
    final surveyState = active == null
        ? 'none'
        : switch (active['status']) {
            'DRAFT' => 'draft',
            'CORRECTION_REQUESTED' => 'correction',
            'APPROVED' => 'approved',
            'REJECTED' => 'rejected',
            _ => 'pending',
          };

    // Drafts and corrections waiting on the respondent.
    final actionCount = respondentActionCount(d);
    final unread = d?.unreadCount ?? 0;

    final showSurvey = current != 'home' &&
        !awaitingApproval &&
        quarter?['isOpen'] == true &&
        (surveyState == 'none' || surveyState == 'draft' || surveyState == 'correction');

    final items = awaitingApproval
        ? const <(String, String)>[]
        : [
            ('home', t.navHome),
            ('declarations', t.navSurveys),
            ('messages', t.navMessages),
            ('etablissement', t.navEstablishment),
            ('aide', t.navHelp),
          ];

    final company = d?.company;
    final companyName = (company?['name'] as String?)?.isNotEmpty == true
        ? company!['name'] as String
        : [user.firstName, user.lastName].where((s) => s != null && s.isNotEmpty).join(' ');
    final companyType = respondentTypeLabel(company?['entityType'] as String?, t.en);
    final campaignLine = awaitingApproval ? null : formatCampaignLine(quarter, t.en);
    final meta = CamType.style(size: 12, height: CamType.lineUi, color: CamColors.textMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSurvey)
          Padding(
            padding: const EdgeInsets.fromLTRB(CamSpace.s4, CamSpace.s4, CamSpace.s4, 0),
            child: CamButton(
              block: true,
              small: true,
              label: '${surveyState == 'none' ? t.takeSurvey : surveyState == 'draft' ? t.resumeDraft : t.correctSurvey} →',
              onPressed: surveyState == 'none' ? onSurvey : () => onResume(false),
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
            children: [
              for (final (slug, label) in items)
                _NavLink(
                  label: label,
                  active: current == slug,
                  count: slug == 'declarations'
                      ? actionCount
                      : slug == 'messages'
                          ? unread
                          : 0,
                  warning: slug == 'declarations',
                  onTap: () => onGo(slug),
                ),
              if (awaitingApproval)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: CamSpace.s2, horizontal: CamSpace.s4),
                  child: Text(t.pendingNavHint, style: meta),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(CamSpace.s4),
          decoration:
              const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(companyName.isNotEmpty ? companyName : user.email,
                  style: CamType.style(
                      size: CamType.sizeSm, weight: FontWeight.w600, height: CamType.lineUi)),
              if (companyType != null)
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(companyType, style: meta)),
              if (campaignLine != null)
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(campaignLine, style: meta)),
              const SizedBox(height: CamSpace.s3),
              CamHomeLink(t.logout,
                  onTap: () => onLogout(), color: CamColors.textMuted, size: CamType.sizeXs),
            ],
          ),
        ),
      ],
    );
  }
}

/// `.cam-home-nav-link`.
class _NavLink extends StatelessWidget {
  final String label;
  final bool active;
  final int count;
  final bool warning;
  final VoidCallback onTap;
  const _NavLink({
    required this.label,
    required this.active,
    required this.count,
    required this.warning,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? CamColors.green : CamColors.text;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.fromLTRB(CamSpace.s4 - 3, CamSpace.s2, CamSpace.s4, CamSpace.s2),
          decoration: BoxDecoration(
            border: Border(
                left: BorderSide(width: 3, color: active ? CamColors.green : Colors.transparent)),
          ),
          child: Row(children: [
            Expanded(
              child: Text(label,
                  style: CamType.style(
                      size: CamType.sizeSm,
                      weight: active ? FontWeight.w700 : FontWeight.w600,
                      height: CamType.lineUi,
                      color: color)),
            ),
            if (count > 0) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: warning ? CamHomeColors.warning : CamColors.green,
                ),
              ),
              const SizedBox(width: CamSpace.s1),
              Text('$count',
                  style: CamType.style(
                      size: CamType.sizeXs,
                      weight: FontWeight.w600,
                      color: active ? CamColors.green : CamColors.textMuted)),
            ],
          ]),
        ),
      ),
    );
  }
}
