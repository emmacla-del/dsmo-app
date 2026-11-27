// lib/ui/cam/cam_masthead.dart
// ══════════════════════════════════════════════════════════════
// The white CAMLEAP masthead and the sign-in family's frame, ported from
// react-web: AppMasthead.tsx, CamleapMark.tsx, MastheadRibbon.tsx
// (app-masthead.module.css), LanguageLink.tsx and AuthFrame.tsx.
//
// The wordmark and CAMLEAP's full name on the left (the name beside it
// after a thin rule; under it on a phone), the other language on the
// right, and under the row a hairline that opens with a short tricolour.
// The frame puts « Une plateforme de l'ONEFOP » at the foot of the page.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/locale_provider.dart';
import 'cam_tokens.dart';

const kCamleapWordmarkAsset = 'assets/images/camleap_wordmark.png';

/// react-web's own words for the frame (site.platformName,
/// landingPage.endorsement, common.languageLinkAria).
class CamFrameText {
  final bool en;
  const CamFrameText(this.en);
  factory CamFrameText.of(BuildContext context) =>
      CamFrameText(Localizations.localeOf(context).languageCode == 'en');

  String get platformName => en
      ? 'Cameroon Labour and Employment Analytical Platform'
      : "Plateforme camerounaise d'analyse de l'emploi et du travail";
  String get endorsement => en ? 'A platform of ONEFOP' : "Une plateforme de l'ONEFOP";
  String get languageLinkAria => en ? 'Read in French' : 'Lire en anglais';
}

/// The masthead's measures by width (app-masthead.module.css).
class _MastheadMetrics {
  final double gutter;
  final bool phone;
  const _MastheadMetrics(this.gutter, this.phone);
  factory _MastheadMetrics.of(double width, {bool workspace = false}) {
    if (width <= 640) return const _MastheadMetrics(CamSpace.s4, true);
    if (width <= 1023) return const _MastheadMetrics(CamSpace.s5, false);
    // Over the respondent's rail the logo starts on the rail's own padding.
    return _MastheadMetrics(workspace ? CamSpace.s4 : CamSpace.s8, false);
  }
}

/// CAMLEAP and its full name (react-web CamleapMark).
class CamleapMark extends StatelessWidget {
  final bool phone;
  const CamleapMark({super.key, required this.phone});

  @override
  Widget build(BuildContext context) {
    final t = CamFrameText.of(context);
    final logo = Image.asset(
      kCamleapWordmarkAsset,
      width: phone ? 178 : 204,
      fit: BoxFit.fitWidth,
      semanticLabel: 'CAMLEAP',
    );
    if (phone) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          logo,
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 205),
            child: Text(t.platformName,
                style: CamType.style(size: 12, color: CamColors.slate600, height: 1.35)),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        logo,
        const SizedBox(width: 18),
        Container(
          constraints: const BoxConstraints(maxWidth: 260),
          padding: const EdgeInsets.only(left: 18),
          decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: CamColors.slate300))),
          child: Text(t.platformName,
              style: CamType.style(size: 13, color: CamColors.slate600, height: 1.35)),
        ),
      ],
    );
  }
}

/// The hairline under the masthead, opened by a 120px tricolour
/// (react-web MastheadRibbon).
class MastheadRibbon extends StatelessWidget {
  final double gutter;
  const MastheadRibbon({super.key, required this.gutter});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: const SizedBox(
        height: 5,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ColoredBox(color: CamColors.border, child: SizedBox(height: 1)),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: ColoredBox(color: CamColors.flagGreen)),
                  Expanded(child: ColoredBox(color: CamColors.flagRed)),
                  Expanded(child: ColoredBox(color: CamColors.flagYellow)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The other official language, as one quiet text link (react-web
/// LanguageLink, compact: the two-letter code on a phone).
class CamLanguageLink extends ConsumerWidget {
  final bool compact;
  const CamLanguageLink({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = Localizations.localeOf(context).languageCode;
    final other = current == 'en' ? 'fr' : 'en';
    final name = other == 'en' ? 'English' : 'Français';
    return Semantics(
      button: true,
      label: CamFrameText.of(context).languageLinkAria,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => ref.read(localeProvider.notifier).setLocale(Locale(other)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            child: Text(
              compact ? other.toUpperCase() : name,
              style: CamType.style(
                size: 16,
                weight: FontWeight.w500,
                color: CamColors.official,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white masthead (react-web AppMasthead). [onHomeTap] is the
/// wordmark's link home.
class AppMasthead extends StatelessWidget {
  final VoidCallback? onHomeTap;
  final List<Widget> tools;

  /// Over the respondent's rail (react-web AppMasthead `workspace`).
  final bool workspace;
  const AppMasthead({super.key, this.onHomeTap, this.tools = const [], this.workspace = false});

  @override
  Widget build(BuildContext context) {
    final m = _MastheadMetrics.of(MediaQuery.sizeOf(context).width, workspace: workspace);
    return Material(
      color: CamColors.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: m.phone ? 84 : 73,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: m.gutter),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: InkWell(
                          onTap: onHomeTap,
                          child: CamleapMark(phone: m.phone),
                        ),
                      ),
                    ),
                    const SizedBox(width: CamSpace.s4),
                    CamLanguageLink(compact: m.phone),
                    for (final w in tools) ...[const SizedBox(width: CamSpace.s4), w],
                  ],
                ),
              ),
            ),
            MastheadRibbon(gutter: m.gutter),
          ],
        ),
      ),
    );
  }
}

/// What every page of the sign-in family opens and closes with (react-web
/// AuthFrame): the masthead, the page, and ONEFOP in words at the foot.
/// The page scrolls as one document.
class CamAuthFrame extends StatelessWidget {
  final Widget child;
  final VoidCallback? onHomeTap;
  final Color background;
  const CamAuthFrame({
    super.key,
    required this.child,
    this.onHomeTap,
    this.background = CamColors.bg,
  });

  @override
  Widget build(BuildContext context) {
    final t = CamFrameText.of(context);
    return Scaffold(
      backgroundColor: background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: AppMasthead(onHomeTap: onHomeTap)),
          SliverToBoxAdapter(child: child),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(CamSpace.s4),
                  child: Text(
                    t.endorsement,
                    textAlign: TextAlign.center,
                    style: CamType.style(
                        size: CamType.sizeXs,
                        color: CamColors.textMuted,
                        height: CamType.lineUi),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
