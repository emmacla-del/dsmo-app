// lib/ui/cam/cam_wizard_rail.dart
// ══════════════════════════════════════════════════════════════
// The side panel and step list of every respondent wizard, ported from
// react-web WizardRail.tsx and WizardStepList.tsx (globals.css "Wizard
// rail"). One meaning per state:
//   done             green circle, check mark    -- complete
//   current          gold ring                   -- the step in hand
//   currentComplete  gold ring on a green fill   -- in hand, and complete
//   inProgress       dashed gold ring            -- started, not finished
//   todo             grey ring, number           -- open, not started
//   error            red ring, "!"               -- answers to correct
//   locked           grey fill                   -- not open yet
// Gold, not green, marks "you are here": green means "answered", and the
// step in hand is usually the one that is not.
// ══════════════════════════════════════════════════════════════

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cam_tokens.dart';

enum CamStepState { done, current, currentComplete, inProgress, todo, error, locked }

/// react-web tokens the rail uses that the rest of the app does not.
abstract final class CamRailColors {
  static const gold = Color(0xFFE8A020);
  static const goldDark = Color(0xFFB87C14);
  static const upcoming = Color(0xFF687789); // --cam-rail-upcoming
  static const borderSoft = Color(0xFFEEF2F6); // --cam-border-soft
}

/// One step of the list (react-web WizardStep).
class CamWizardStep {
  final String key;

  /// What the circle shows when the step is not done: a number, or "?".
  final String marker;
  final String name;
  final CamStepState state;

  /// The state in words, for the accessible name (« terminée, modifier »).
  final String stateLabel;

  /// One line under the name, e.g. « 6 tableaux » or « À corriger ».
  final String? detail;

  /// Why the step cannot be opened yet; it stays focusable and says so.
  final String? lockReason;

  /// Null: the step does nothing on tap.
  final VoidCallback? onSelect;

  const CamWizardStep({
    required this.key,
    required this.marker,
    required this.name,
    required this.state,
    required this.stateLabel,
    this.detail,
    this.lockReason,
    this.onSelect,
  });
}

/// « Sommaire », « n sur N sections terminées » and its bar, then the steps
/// (react-web WizardRail). [sheet] drops the panel's own frame inside the
/// phone drawer, whose sheet is the frame, and its title, which the sheet
/// carries.
class CamWizardRail extends StatelessWidget {
  final String title;
  final String? progressLabel;
  final String progressBarLabel;
  final int done;
  final int total;
  final String navLabel;
  final List<CamWizardStep> steps;
  final bool sheet;
  final double width;

  const CamWizardRail({
    super.key,
    required this.title,
    required this.progressLabel,
    required this.progressBarLabel,
    required this.done,
    required this.total,
    required this.navLabel,
    required this.steps,
    this.sheet = false,
    this.width = 280,
  });

  @override
  Widget build(BuildContext context) {
    final percent = total > 0 ? (done / total).clamp(0.0, 1.0) : 0.0;
    // One rhythm by screen height (globals.css): 48px rows with room to
    // spare, 40px from 800px, 32px as the last resort, 56px when tall.
    final h = MediaQuery.sizeOf(context).height;
    final rowPad = sheet
        ? CamSpace.s2
        : h >= 960
            ? CamSpace.s4
            : h > 800
                ? CamSpace.s3
                : h > 620
                    ? CamSpace.s2
                    : CamSpace.s1;
    final gap = sheet
        ? CamSpace.s5
        : h > 800
            ? CamSpace.s6
            : h > 620
                ? CamSpace.s5
                : CamSpace.s4;

    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!sheet)
          Semantics(
            header: true,
            child: Text(title,
                style: CamType.style(
                    size: CamType.sizeBase, weight: FontWeight.w700, height: CamType.lineTitle)),
          ),
        if (progressLabel != null) ...[
          const SizedBox(height: CamSpace.s1),
          Text(progressLabel!,
              style: CamType.style(
                  size: CamType.sizeXs, color: CamColors.textMuted, height: CamType.lineUi)),
          const SizedBox(height: CamSpace.s2),
          Semantics(
            label: progressBarLabel,
            value: '${(percent * 100).round()}%',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: percent,
                minHeight: 6,
                backgroundColor: CamRailColors.borderSoft,
                color: CamColors.green,
              ),
            ),
          ),
        ],
      ],
    );

    final list = Semantics(
      label: navLabel,
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < steps.length; i++)
            _StepRow(
              step: steps[i],
              rowPad: rowPad,
              wide: !sheet,
              connector: i < steps.length - 1,
            ),
        ],
      ),
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [head, SizedBox(height: gap), list],
    );

    if (sheet) return body;
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: CamColors.surface,
        border: Border(right: BorderSide(color: CamColors.border)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(CamSpace.s4, gap, CamSpace.s4, CamSpace.s4),
        child: body,
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final CamWizardStep step;
  final double rowPad;
  final bool wide;
  final bool connector;
  const _StepRow({
    required this.step,
    required this.rowPad,
    required this.wide,
    required this.connector,
  });

  static const _marker = 28.0;

  @override
  Widget build(BuildContext context) {
    final s = step.state;
    final current = s == CamStepState.current || s == CamStepState.currentComplete;

    final Color nameColor = switch (s) {
      CamStepState.current || CamStepState.currentComplete => CamColors.green,
      CamStepState.inProgress => CamColors.textMuted,
      CamStepState.error => CamColors.error,
      CamStepState.locked => CamRailColors.upcoming,
      _ => CamColors.text,
    };
    final FontWeight nameWeight = current
        ? FontWeight.w700
        : s == CamStepState.locked
            ? FontWeight.w500
            : FontWeight.w600;
    final double nameSize = wide
        ? (current ? CamType.sizeLg : CamType.sizeBase)
        : CamType.sizeSm;

    final row = Padding(
      padding: EdgeInsets.symmetric(vertical: rowPad),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _StepMarker(step: step, size: _marker),
          SizedBox(width: wide ? CamSpace.s4 : CamSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(step.name,
                    style: CamType.style(
                      size: nameSize,
                      weight: nameWeight,
                      color: nameColor,
                      height: current && wide ? CamType.lineTitle : CamType.lineUi,
                    )),
                if (step.detail != null && step.detail!.isNotEmpty)
                  Text(step.detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CamType.style(
                        size: CamType.sizeXs,
                        height: CamType.lineUi,
                        color: s == CamStepState.error ? CamColors.error : CamColors.textMuted,
                      )),
              ],
            ),
          ),
        ],
      ),
    );

    final label = [step.name, step.stateLabel, step.detail, step.lockReason]
        .whereType<String>()
        .where((e) => e.isNotEmpty)
        .join(' — ');

    final tappable = Semantics(
      button: true,
      enabled: step.onSelect != null,
      selected: current,
      label: label,
      excludeSemantics: true,
      child: _maybeTooltip(
        step.lockReason,
        InkWell(
          key: ValueKey('mj-rail-${step.key}'),
          onTap: step.onSelect,
          mouseCursor:
              step.onSelect == null ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(4),
          child: row,
        ),
      ),
    );

    if (!connector) return tappable;
    // The connector, from just under one circle to just above the next.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: _marker / 2 - 1,
          top: rowPad + _marker + 2,
          bottom: 2 - rowPad,
          width: 2,
          child: ColoredBox(color: s == CamStepState.done ? CamColors.green : CamColors.border),
        ),
        tappable,
      ],
    );
  }
}

/// The lock's reason on hover and long press (react-web `title`).
Widget _maybeTooltip(String? message, Widget child) =>
    message == null ? child : Tooltip(message: message, child: child);

class _StepMarker extends StatelessWidget {
  final CamWizardStep step;
  final double size;
  const _StepMarker({required this.step, required this.size});

  @override
  Widget build(BuildContext context) {
    final s = step.state;
    final (Color fill, Color ring, Color ink) = switch (s) {
      CamStepState.done => (CamColors.green, CamColors.green, CamColors.surface),
      CamStepState.current => (CamColors.surface, CamRailColors.gold, CamRailColors.goldDark),
      CamStepState.currentComplete =>
        (CamColors.successBg, CamRailColors.gold, CamColors.greenDark),
      CamStepState.inProgress => (CamColors.surface, CamRailColors.gold, CamRailColors.goldDark),
      CamStepState.error => (CamColors.errorBg, CamColors.error, CamColors.error),
      CamStepState.locked => (CamColors.surfaceSubtle, CamColors.border, CamColors.borderStrong),
      CamStepState.todo => (CamColors.surface, CamColors.border, CamColors.textMuted),
    };
    final current = s == CamStepState.current || s == CamStepState.currentComplete;
    final Widget glyph = s == CamStepState.done
        ? Icon(Icons.check, size: 13, color: ink)
        : Text(s == CamStepState.error ? '!' : step.marker,
            style: CamType.style(size: CamType.size2xs, weight: FontWeight.w700, color: ink));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: s == CamStepState.inProgress ? null : Border.all(color: ring, width: 2),
        boxShadow: current
            ? [BoxShadow(color: CamRailColors.gold.withValues(alpha: .18), spreadRadius: 3)]
            : null,
      ),
      foregroundDecoration: s == CamStepState.inProgress
          ? _DashedCircleDecoration(color: ring)
          : null,
      alignment: Alignment.center,
      child: glyph,
    );
  }
}

/// The dashed ring of a step started but not finished.
class _DashedCircleDecoration extends Decoration {
  final Color color;
  const _DashedCircleDecoration({required this.color});
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _DashedPainter(color);
}

class _DashedPainter extends BoxPainter {
  final Color color;
  _DashedPainter(this.color);
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size!;
    final rect = (offset & size).deflate(1);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    const dashes = 12;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * sweep, sweep * .55, false, paint);
    }
  }
}
