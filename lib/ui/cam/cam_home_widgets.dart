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
          constraints: BoxConstraints(minHeight: small ? 32 : 40),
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

/// `.cam-home-section`: a hairline on top, then the content.
class CamHomeSection extends StatelessWidget {
  final List<Widget> children;

  /// Right under the page's tabs: no hairline of its own, less space
  /// (`.cam-home-tabs + .cam-home-section`).
  final bool afterTabs;
  const CamHomeSection({super.key, required this.children, this.afterTabs = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(top: afterTabs ? CamSpace.s3 : CamSpace.s5, bottom: CamSpace.s6),
      decoration: afterTabs
          ? null
          : const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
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
    final row = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: content,
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

/// The four steps of a campaign's survey (react-web SurveyTrack): two per
/// row below 561px, four in a row above.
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
            final perRow = c.maxWidth <= 560 - 32 ? 2 : 4;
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
