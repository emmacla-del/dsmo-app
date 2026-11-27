// The sign-in family, ported from react-web (design/homepage-redesign):
// the white CAMLEAP masthead, « Portail CAMLEAP », the two tabs and the
// way in for an organisation with no account. Captured at phone width
// into test/goldens/auth/ to compare with the React pages.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dsmo_app/l10n/generated/app_localizations.dart';
import 'package:dsmo_app/models/user.dart';
import 'package:dsmo_app/providers/auth_provider.dart';
import 'package:dsmo_app/screens/login_portal_screen.dart';
import 'package:dsmo_app/ui/cam/cam_masthead.dart' show kCamleapWordmarkAsset;

/// Signed out, with no server call (AuthNotifier restores a session from
/// storage and the network on construction).
class _SignedOut extends StateNotifier<AsyncValue<User?>> implements AuthNotifier {
  _SignedOut() : super(const AsyncValue.data(null));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, {String lang = 'fr', Size size = const Size(360, 1100)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    overrides: [authProvider.overrideWith((ref) => _SignedOut())],
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LoginPortalScreen(),
    ),
  ));
  // Decode the wordmark before capturing, so no shot lands before it.
  await tester.runAsync(() => precacheImage(
      const AssetImage(kCamleapWordmarkAsset), tester.element(find.byType(LoginPortalScreen))));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sign-in on a phone, in French', (tester) async {
    await _pump(tester);
    expect(find.text('Portail CAMLEAP'), findsOneWidget);
    expect(find.text("Plateforme camerounaise d'analyse de l'emploi et du travail"),
        findsOneWidget);
    expect(find.text('EN'), findsOneWidget); // the other language, as a code
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Retrouver mon identifiant'), findsOneWidget);
    expect(find.text('Identifiant'), findsOneWidget);
    expect(find.text('Rester connecté'), findsOneWidget);
    expect(find.text('Mot de passe oublié ?'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text("Votre organisation n'est pas encore inscrite ?"), findsOneWidget);
    expect(find.text('Inscrire mon organisation'), findsOneWidget);
    // The foot of the page, below the fold here.
    expect(find.text("Une plateforme de l'ONEFOP", skipOffstage: false), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/auth/login_fr.png'));
  });

  testWidgets('sign-in on a phone, in English', (tester) async {
    await _pump(tester, lang: 'en');
    expect(find.text('CAMLEAP Portal'), findsOneWidget);
    expect(find.text('FR'), findsOneWidget);
    expect(find.text('Email or identifier'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/auth/login_en.png'));
  });

  testWidgets('« Retrouver mon identifiant » tab', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Retrouver mon identifiant'));
    await tester.pumpAndSettle();
    expect(find.text("Dénomination de l'établissement *"), findsOneWidget);
    expect(find.text('N° contribuable (NIU) *'), findsOneWidget);
    expect(find.text('Téléphone *'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/auth/login_forgot_fr.png'));
  });

  testWidgets('wide screen: card and aside side by side', (tester) async {
    await _pump(tester, size: const Size(1280, 900));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/auth/login_desktop_fr.png'));
  });
}
