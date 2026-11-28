// lib/screens/onefop/modern_jobs/modern_jobs_header.dart
// ══════════════════════════════════════════════════════════════
// The masthead of the Modern Jobs wizard, ported from react-web
// ModernJobsHeader.tsx (its CAMLEAP version of 2026-11-25), on white:
// CAMLEAP and its full name on the left; who is declaring, in which survey,
// for which round, between them; a save that did not land and « Mon
// espace » on the right; under it the hairline opened by a tricolour.
//
// Two sizes: 18 for who is declaring, 13 for the survey line and the
// buttons. Under 900px the wordmark and the actions share the first line
// and the title block goes below; under 600px the wordmark loses its full
// name and « Mon espace » keeps its house alone.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../../../ui/cam/cam_masthead.dart' show CamFrameText, kCamleapWordmarkAsset;
import '../../../ui/cam/cam_period.dart';
import '../../../ui/cam/cam_tokens.dart';
import 'mj_text.dart';

class ModernJobsHeader extends StatelessWidget {
  final String entityType;
  final String? establishmentName;
  final String? establishmentId;
  final String? quarterCode;

  /// A save that did not land: « Non enregistré — réessayer ».
  final bool saveFailed;
  final VoidCallback? onRetrySave;

  /// The Tableau / Guidé control, when the screen has one (stage 2).
  final Widget? entryModeSlot;
  final VoidCallback? onExit;

  const ModernJobsHeader({
    super.key,
    required this.entityType,
    this.establishmentName,
    this.establishmentId,
    this.quarterCode,
    this.saveFailed = false,
    this.onRetrySave,
    this.entryModeSlot,
    this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final t = MjText.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 900;
    final phone = width < 600;
    final gutter = narrow ? 16.0 : 24.0;

    final entityOf = t.entityOf(entityType);
    final forPeriod = referencePeriodForPhrase(quarterCode, t.en);
    final surveyRest = forPeriod != null
        ? [entityOf, forPeriod].whereType<String>().join(' ')
        : '${entityOf != null ? '$entityOf ' : ''}· ${t.campaign((quarterCode ?? '').isEmpty ? '—' : quarterCode!)}';

    final name = establishmentName?.trim();
    final title = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (name != null && name.isNotEmpty)
          Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: name,
                  style: CamType.style(
                      size: CamType.sizeLg, weight: FontWeight.w600, height: 1.35)),
              if ((establishmentId ?? '').isNotEmpty)
                TextSpan(
                    text: ' · $establishmentId',
                    style: CamType.style(size: CamType.sizeXs, height: 1.35)),
            ]),
            textAlign: TextAlign.center,
          ),
        Text.rich(
          TextSpan(children: [
            TextSpan(
                text: t.surveyTitle,
                style: CamType.style(
                    size: CamType.sizeXs,
                    weight: FontWeight.w600,
                    color: CamColors.greenDark,
                    height: 1.35)),
            TextSpan(
                text: ' $surveyRest',
                style: CamType.style(size: CamType.sizeXs, height: 1.35)),
          ]),
          key: const ValueKey('mj-masthead-survey'),
          textAlign: TextAlign.center,
        ),
      ],
    );

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (entryModeSlot != null) entryModeSlot!,
        if (saveFailed)
          Semantics(
            liveRegion: true,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(t.notSaved, style: CamType.style(size: CamType.sizeXs, color: CamColors.error)),
              const SizedBox(width: 4),
              InkWell(
                onTap: onRetrySave,
                child: Text(t.retrySave,
                    style: CamType.style(
                        size: CamType.sizeXs,
                        weight: FontWeight.w600,
                        color: CamColors.error,
                        decoration: TextDecoration.underline)),
              ),
            ]),
          ),
        _MastheadButton(
          key: const ValueKey('mj-masthead-workspace'),
          icon: Icons.home_outlined,
          label: phone ? null : t.workspace,
          semanticLabel: t.workspace,
          onTap: onExit,
        ),
      ],
    );

    final brand = _CompactMark(phone: phone, stacked: width < 1360);

    final row = narrow
        ? Padding(
            padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  brand,
                  const SizedBox(width: 16),
                  Expanded(child: Align(alignment: Alignment.centerRight, child: actions)),
                ]),
                const SizedBox(height: 8),
                title,
              ],
            ),
          )
        : Padding(
            padding: EdgeInsets.fromLTRB(gutter, 10, gutter, 10),
            child: Row(children: [
              brand,
              const SizedBox(width: 24),
              Expanded(child: title),
              const SizedBox(width: 24),
              actions,
            ]),
          );

    return Material(
      color: CamColors.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [row, _FlushRibbon(gutter: gutter)],
      ),
    );
  }
}

/// CamleapMark `compact shortOnPhone`: a 152px wordmark (128 on a phone);
/// the full name beside it after a thin rule from 1360px, under it below,
/// and none at all under 600px.
class _CompactMark extends StatelessWidget {
  final bool phone;
  final bool stacked;
  const _CompactMark({required this.phone, required this.stacked});

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(kCamleapWordmarkAsset,
        width: phone ? 128 : 152, fit: BoxFit.fitWidth, semanticLabel: 'CAMLEAP');
    if (phone) return logo;
    final nameText = Text(CamFrameText.of(context).platformName,
        style: CamType.style(size: 11, color: CamColors.slate600, height: 1.3));
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          logo,
          const SizedBox(height: 4),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 196), child: nameText),
        ],
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      logo,
      const SizedBox(width: 14),
      Container(
        constraints: const BoxConstraints(maxWidth: 210),
        padding: const EdgeInsets.only(left: 14),
        decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: CamColors.slate300))),
        child: nameText,
      ),
    ]);
  }
}

/// MastheadRibbon `flush`: the hairline across the whole bar, its 120px
/// tricolour starting on the gutter.
class _FlushRibbon extends StatelessWidget {
  final double gutter;
  const _FlushRibbon({required this.gutter});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 5,
      child: Stack(children: [
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(color: CamColors.border, child: SizedBox(height: 1)),
        ),
        Positioned(
          left: gutter,
          top: 0,
          bottom: 0,
          width: 120,
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ColoredBox(color: CamColors.flagGreen)),
              Expanded(child: ColoredBox(color: CamColors.flagRed)),
              Expanded(child: ColoredBox(color: CamColors.flagYellow)),
            ],
          ),
        ),
      ]),
    );
  }
}

/// One 32px masthead control: icon, then its words when there is room.
class _MastheadButton extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String semanticLabel;
  final VoidCallback? onTap;
  const _MastheadButton({
    super.key,
    required this.icon,
    required this.label,
    required this.semanticLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: CamColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: const BorderSide(color: CamColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 15, color: CamColors.text),
                if (label != null) ...[
                  const SizedBox(width: 6),
                  Text(label!,
                      style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w600)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
