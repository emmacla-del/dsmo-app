// The registration wizard ported from react-web /register
// (design/homepage-redesign): the frame and steps 1–2 at phone width.
// Captured into test/goldens/register/.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dsmo_app/l10n/generated/app_localizations.dart';
import 'package:dsmo_app/screens/register2/register_summary.dart' show clearStoredDraft;
import 'package:dsmo_app/screens/register2/register_wizard_screen.dart';
import 'package:dsmo_app/ui/cam/cam_masthead.dart' show kCamleapWordmarkAsset;

Future<void> _pump(WidgetTester tester, {Size size = const Size(360, 1200)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RegisterWizardScreen(onNavigate: (_) {}),
    ),
  ));
  await tester.runAsync(() => precacheImage(
      const AssetImage(kCamleapWordmarkAsset), tester.element(find.byType(RegisterWizardScreen))));
  await tester.pumpAndSettle();
}

void main() {
  // The draft lives as long as the app does; each test starts a fresh one.
  setUp(clearStoredDraft);

  testWidgets('step 1: the type of organisation', (tester) async {
    await _pump(tester);
    expect(find.text('Inscrire une organisation'), findsOneWidget);
    expect(find.text('ÉTAPE 1 SUR 6'), findsOneWidget);
    expect(find.text("Type d'organisation"), findsOneWidget);
    expect(find.text('Entreprise'), findsOneWidget);
    expect(find.text('Centre de formation professionnelle'), findsOneWidget);
    expect(find.text('Continuer vers Répondant →'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step1_fr.png'));

    // Continuer with nothing chosen names the missing answer.
    await tester.tap(find.text('Continuer vers Répondant →'));
    await tester.pumpAndSettle();
    expect(find.text('Choisissez une réponse.'), findsOneWidget);
  });

  testWidgets('step 2: the respondent, with missing fields named', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Entreprise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer vers Répondant →'));
    await tester.pumpAndSettle();
    expect(find.text('ÉTAPE 2 SUR 6'), findsOneWidget);
    expect(find.text('Prénom'), findsOneWidget);
    expect(find.text('Sélectionnez votre fonction'), findsOneWidget);
    expect(find.text('+237'), findsNWidgets(2));
    await tester.tap(find.text('Continuer vers Organisation →'));
    await tester.pumpAndSettle();
    expect(find.text('Renseignez ce champ.'), findsWidgets);
    expect(find.text('Choisissez une réponse.'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step2_fr.png'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Sommaire: the steps and the progress in a sheet', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Entreprise'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Sommaire'));
    await tester.pumpAndSettle();
    expect(find.text('Progression'), findsOneWidget);
    expect(find.text('1 sur 6 terminées'), findsOneWidget);
    expect(find.text('Récapitulatif'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/steps_sheet_fr.png'));
    await tester.pump(const Duration(seconds: 1));
  });
}
