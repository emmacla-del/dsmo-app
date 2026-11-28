// lib/ui/cam/cam_home_widgets.dart
// ══════════════════════════════════════════════════════════════
// The respondent area's building blocks, ported from react-web's
// `.cam-home-*`, `.cam-badge*` and `.cam-button*` rules (globals.css,
// admin-console.css): page head, section, heading, body and meta text,
// list rows, status badges, buttons and the four-step survey track. No
// boxes: sections are told apart by a heading and a hairline.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import 'cam_tokens.dart';

abstract final class CamHomeColors {
  static const success = Color(0xFF00766C);
  static const warning = Color(0xFF92400E);
  static const warningBorder = Color(0xFFF0D999);
  static const info = Color(0xFF1A6896);
  static const infoBg = Color(0xFFEBF4F9);
  static const infoBorder = Color(0xFFB6D7EA);
}

/// `.cam-badge-*` kinds.
enum CamBadgeKind { neutral, info, success, warning, error }

class CamBadge extends StatelessWidget {
  final String label;
  final CamBadgeKind kind;
  const CamBadge(this.label, {super.key, this.kind = CamBadgeKind.neutral});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (kind) {
      CamBadgeKind.success => (CamColors.successBg, CamHomeColors.success, CamColors.successBorder),
      CamBadgeKind.warning => (CamColors.warningBg, CamHomeColors.warning, CamHomeColors.warningBorder),
      CamBadgeKind.error => (CamColors.errorBg, CamColors.error, CamColors.errorBorder),
      CamBadgeKind.info => (CamHomeColors.infoBg, CamHomeColors.info, CamHomeColors.infoBorder),
      CamBadgeKind.neutral => (CamColors.bg, CamColors.textMuted, CamColors.border),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: CamSpace.s2, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: CamType.style(
              size: CamType.size3xs, weight: FontWeight.w700, color: fg, letterSpacing: 0.24)),
    );
  }
}

/// `.cam-button` (primary / secondary; `sm`: 32px).
class CamButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool small;
  final bool block;
  const CamButton({
    super.key,
    required this.label,
    this.onPressed,
    this.primary = true,
    this.small = false,
    this.block = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CamSpace.radiusControl);
    final child = Material(
      color: primary ? CamColors.green : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: primary ? Colors.transparent : CamColors.border),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: radius,
        hoverColor: primary ? CamColors.greenDark : CamColors.surfaceSubtle,
        child: ConstrainedBox(
          // A full-width button is the screen's main action: thumb-sized.
          constraints: BoxConstraints(minHeight: small ? 32 : (block ? 48 : 40)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? CamSpace.s3 : CamSpace.s5, vertical: 6),
            child: Row(
              mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: CamType.style(
                      size: small ? CamType.sizeSm : CamType.sizeBase,
                      weight: FontWeight.w600,
                      color: primary ? CamColors.surface : CamColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Opacity(opacity: onPressed == null ? 0.6 : 1, child: child);
  }
}

/// `.cam-text-button` / `.cam-home-link`: a green text action.
class CamHomeLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  const CamHomeLink(this.label,
      {super.key, this.onTap, this.color = CamColors.green, this.size = CamType.sizeSm});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(label, style: CamType.style(size: size, weight: FontWeight.w600, color: color)),
      ),
    );
  }
}

/// `.cam-home-head`: the page title and its lede.
class CamHomeHead extends StatelessWidget {
  final String title;
  final String? lede;

  /// The space under the head; 0 when the head sits in a row with an
  /// action that carries it instead.
  final double bottom;
  const CamHomeHead({super.key, required this.title, this.lede, this.bottom = CamSpace.s6});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title,
                style: CamType.style(
                    size: CamType.size2xl, weight: FontWeight.w700, height: CamType.lineTitle)),
          ),
          if (lede != null && lede!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: CamSpace.s1),
              child: Text(lede!,
                  style: CamType.style(size: CamType.sizeSm, height: 1.5, color: CamColors.textMuted)),
            ),
        ],
      ),
    );
  }
}

/// A phone-width screen (below 600px), where respondent sections become
/// cards (owner's decision, 2026-11-28: cards on phones; desktop and the
/// statistical tables stay flat).
bool camPhone(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// `.cam-home-section`: a hairline on top, then the content. On a phone,
/// a white card on the grey page ground instead, the national tricolour
/// across its top when [flag] is set (the campaign card).
class CamHomeSection extends StatelessWidget {
  final List<Widget> children;

  /// Right under the page's tabs: no hairline of its own, less space
  /// (`.cam-home-tabs + .cam-home-section`).
  final bool afterTabs;

  /// The tricolour stripe across the top of the card (phones only).
  final bool flag;
  const CamHomeSection({super.key, required this.children, this.afterTabs = false, this.flag = false});

  @override
  Widget build(BuildContext context) {
    if (camPhone(context)) {
      return Container(
        margin: EdgeInsets.only(top: afterTabs ? CamSpace.s1 : 0, bottom: CamSpace.s4),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: CamColors.surface,
          borderRadius: BorderRadius.circular(CamSpace.radiusLg),
          border: Border.all(color: CamColors.border),
          boxShadow: const [
            BoxShadow(color: Color(0x0A101828), blurRadius: 3, offset: Offset(0, 1)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (flag) const CamFlagStripe(),
          Padding(
            padding: const EdgeInsets.fromLTRB(CamSpace.s4, CamSpace.s4, CamSpace.s4, CamSpace.s3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ]),
      );
    }
    return Container(
      padding: EdgeInsets.only(top: afterTabs ? CamSpace.s3 : CamSpace.s5, bottom: CamSpace.s6),
      decoration: afterTabs
          ? null
          : const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/// The national tricolour, green, red, yellow, as a 4px stripe.
class CamFlagStripe extends StatelessWidget {
  const CamFlagStripe({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 4,
        child: Row(children: [
          Expanded(child: Container(color: CamColors.flagGreen)),
          Expanded(child: Container(color: CamColors.flagRed)),
          Expanded(child: Container(color: CamColors.flagYellow)),
        ]),
      ),
    );
  }
}

/// `.cam-home-h2`, alone or in a `.cam-home-section-head` with a link.
class CamHomeH2 extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const CamHomeH2(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final h = Semantics(
      header: true,
      child: Text(text,
          style: CamType.style(size: CamType.sizeLg, weight: FontWeight.w700, height: CamType.lineTitle)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: CamSpace.s3),
      child: trailing == null
          ? h
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: CamSpace.s3,
              runSpacing: CamSpace.s1,
              children: [h, trailing!],
            ),
    );
  }
}

TextStyle camHomeBody() => CamType.style(size: CamType.sizeSm, height: 1.5);
TextStyle camHomeMeta() => CamType.style(size: CamType.sizeXs, height: 1.5, color: CamColors.textMuted);

/// `.cam-home-row`: one line of a list, under a hairline.
class CamHomeRow extends StatelessWidget {
  final Widget main;
  final Widget? side;
  final bool stacked;
  final VoidCallback? onTap;
  const CamHomeRow({super.key, required this.main, this.side, this.stacked = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final content = stacked || side == null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [main, if (side != null) ...[const SizedBox(height: CamSpace.s1), side!]],
          )
        : Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CamSpace.s3,
            runSpacing: CamSpace.s2,
            children: [main, side!],
          );
    // In a CamCardList the list draws the hairlines between rows itself.
    final inList = context.dependOnInheritedWidgetOfExactType<_CardListScope>() != null;
    final row = Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: inList ? CamSpace.s4 : CamSpace.s3),
      decoration: inList
          ? null
          : const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: content,
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// A list of CamHomeRows: on a phone, one white card with hairlines
/// between its rows; wider, the rows as they are, each under a hairline.
class CamCardList extends StatelessWidget {
  final List<Widget> children;
  const CamCardList({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    if (!camPhone(context)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: CamSpace.s4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: CamColors.surface,
        borderRadius: BorderRadius.circular(CamSpace.radiusLg),
        border: Border.all(color: CamColors.border),
        boxShadow: const [BoxShadow(color: Color(0x0A101828), blurRadius: 3, offset: Offset(0, 1))],
      ),
      // A Material of its own, so a row's tap ripple shows on the card.
      child: Material(
        color: CamColors.surface,
        child: _CardListScope(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: CamColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CamSpace.s4),
              child: children[i],
            ),
          ],
        ]),
        ),
      ),
    );
  }
}

class _CardListScope extends InheritedWidget {
  const _CardListScope({required super.child});
  @override
  bool updateShouldNotify(_CardListScope oldWidget) => false;
}

/// The four steps of a campaign's survey (react-web SurveyTrack): four in a
/// row from 561px; below that, on a phone, one under the other as a
/// vertical stepper, read top to bottom.
enum SurveyTrackState { none, draft, correction, pending, approved, rejected }

class CamSurveyTrack extends StatelessWidget {
  final SurveyTrackState state;
  final List<String> stepNames; // Inscription, Saisie, Dépôt, Visa de l'ONEFOP
  final Map<String, String> stateLabels; // done, ready, current, todo, correction, rejected
  final String groupLabel;
  const CamSurveyTrack({
    super.key,
    required this.state,
    required this.stepNames,
    required this.stateLabels,
    required this.groupLabel,
  });

  static List<String> _steps(SurveyTrackState s) => switch (s) {
        SurveyTrackState.none => ['done', 'ready', 'todo', 'todo'],
        SurveyTrackState.draft => ['done', 'current', 'todo', 'todo'],
        SurveyTrackState.correction => ['done', 'correction', 'todo', 'todo'],
        SurveyTrackState.pending => ['done', 'done', 'done', 'current'],
        SurveyTrackState.approved => ['done', 'done', 'done', 'done'],
        SurveyTrackState.rejected => ['done', 'done', 'done', 'rejected'],
      };

  /// The phone's stepper: a disc per step joined by a rail, the step's name
  /// and its state beside it.
  Widget _verticalTrack(List<String> steps) {
    Widget disc(int i, String st) {
      final (Color fill, Color line, Color ink) = switch (st) {
        'done' => (CamColors.green, CamColors.green, CamColors.surface),
        'current' || 'ready' => (CamColors.primaryTint, CamColors.green, CamColors.greenDark),
        'correction' => (CamColors.warningBg, CamHomeColors.warning, CamColors.amberText),
        'rejected' => (CamColors.errorBg, CamColors.error, CamColors.error),
        _ => (CamColors.surface, CamColors.slate300, CamColors.textMuted),
      };
      return Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: Border.all(color: line, width: st == 'todo' ? 1.5 : 2),
        ),
        child: switch (st) {
          'done' => const Icon(Icons.check, size: 16, color: CamColors.surface),
          'rejected' => const Icon(Icons.close, size: 16, color: CamColors.error),
          'correction' => const Icon(Icons.priority_high, size: 16, color: CamColors.amberText),
          _ => Text('${i + 1}',
              style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w600, color: ink)),
        },
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < 4; i++) {
      final st = steps[i];
      final now = st == 'current' || st == 'ready' || st == 'correction';
      final last = i == 3;
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Column(children: [
            disc(i, st),
            if (!last)
              Expanded(
                child: Container(
                  width: 2,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  color: st == 'done' ? CamColors.green : CamColors.border,
                ),
              ),
          ]),
          const SizedBox(width: CamSpace.s3),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 3, bottom: last ? 0 : CamSpace.s4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(stepNames[i],
                    style: CamType.style(
                        size: CamType.sizeBase,
                        weight: now ? FontWeight.w700 : FontWeight.w600,
                        color: st == 'todo' ? CamColors.textMuted : CamColors.text)),
                const SizedBox(height: 2),
                Text(stateLabels[st] ?? st,
                    style: CamType.style(
                        size: CamType.sizeXs,
                        weight: now ? FontWeight.w600 : FontWeight.w400,
                        color: switch (st) {
                          'current' || 'ready' => CamColors.greenDark,
                          'correction' => CamColors.amberText,
                          'rejected' => CamColors.error,
                          _ => CamColors.textMuted,
                        })),
              ]),
            ),
          ),
        ]),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps(state);
    Widget step(int i) {
      final st = steps[i];
      final Widget bar = switch (st) {
        'done' => Container(color: CamColors.green),
        'current' => Row(children: [
            Expanded(child: Container(color: CamColors.green)),
            Expanded(child: Container(color: CamColors.border)),
          ]),
        'correction' => Container(color: CamHomeColors.warning),
        'rejected' => Container(color: CamColors.error),
        _ => Container(color: CamColors.border),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(CamSpace.radiusSm),
            child: SizedBox(height: 6, width: double.infinity, child: bar),
          ),
          const SizedBox(height: CamSpace.s1 + CamSpace.s1),
          Text(stepNames[i],
              style: CamType.style(
                  size: CamType.sizeSm,
                  weight: FontWeight.w600,
                  color: st == 'todo' ? CamColors.textMuted : CamColors.text)),
          const SizedBox(height: CamSpace.s1),
          Text(stateLabels[st] ?? st,
              style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
        ],
      );
    }

    return Semantics(
      label: groupLabel,
      container: true,
      child: Padding(
        padding: const EdgeInsets.only(top: CamSpace.s4, bottom: CamSpace.s3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: LayoutBuilder(builder: (context, c) {
            if (c.maxWidth <= 560 - 32) return _verticalTrack(steps);
            const perRow = 4;
            final rows = <Widget>[];
            for (var r = 0; r < 4; r += perRow) {
              rows.add(Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = r; i < r + perRow; i++) ...[
                    if (i > r) const SizedBox(width: CamSpace.s3),
                    Expanded(child: step(i)),
                  ],
                ],
              ));
              if (r + perRow < 4) rows.add(const SizedBox(height: CamSpace.s4));
            }
            return Column(children: rows);
          }),
        ),
      ),
    );
  }
}
