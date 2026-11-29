// The registration wizard ported from react-web /register
// (design/homepage-redesign): the frame and all six steps at phone width.
// Captured into test/goldens/register/.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:dsmo_app/l10n/generated/app_localizations.dart';
import 'package:dsmo_app/screens/register2/register_rules.dart' show RegForm, RegRespondent;
import 'package:dsmo_app/screens/register2/register_summary.dart'
    show RegNames, RegisterDraft, clearStoredDraft, saveStoredDraft;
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
  // The screen asks for the branch list through the reference cache, which
  // needs a folder; the bundled list is what the tests see.
  late Directory hiveDir;
  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('register_wizard_test');
    Hive.init(hiveDir.path);
  });
  tearDownAll(() async {
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the box file; the temp folder is cleaned later.
    }
  });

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

  testWidgets('step 3: the organisation, required groups then the optional ones', (tester) async {
    // A draft that has reached step 3 with the type chosen; the step list
    // opens it without typing the respondent (and without the email check).
    await saveStoredDraft(const RegisterDraft(2, RegForm(entityType: 'enterprise'), RegNames()));
    await _pump(tester, size: const Size(360, 2300));
    await tester.tap(find.textContaining('Sommaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Organisation').last);
    await tester.pumpAndSettle();
    expect(find.text('ÉTAPE 3 SUR 6'), findsOneWidget);
    expect(find.text('Raison sociale'), findsOneWidget);
    expect(find.text("Branche d'activité"), findsOneWidget);
    expect(find.text('Informations facultatives'), findsOneWidget);
    expect(find.textContaining('Maison mère'), findsNothing);

    await tester.tap(find.text('Continuer vers Localisation →'));
    await tester.pumpAndSettle();
    expect(find.text('Renseignez ce champ.'), findsWidgets);
    expect(find.text('Choisissez une réponse.'), findsWidgets);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step3_fr.png'));

    // The disclosure opens on the optional fields.
    await tester.tap(find.text('Informations facultatives'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Maison mère (facultatif)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('step 4: the location, region then department then arrondissement', (tester) async {
    await saveStoredDraft(const RegisterDraft(3, RegForm(entityType: 'enterprise'), RegNames()));
    await _pump(tester, size: const Size(360, 1400));
    await tester.tap(find.textContaining('Sommaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Localisation').last);
    await tester.pumpAndSettle();
    expect(find.text('ÉTAPE 4 SUR 6'), findsOneWidget);
    expect(find.text('Région'), findsOneWidget);
    expect(find.text('Urbain'), findsOneWidget);

    await tester.tap(find.text('Continuer vers Sécurité →'));
    await tester.pumpAndSettle();
    expect(find.text('Choisissez une réponse.'), findsWidgets);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step4_fr.png'));

    // The bundled lists answer before the API: Littoral, then Wouri.
    final selects = find.byType(DropdownButtonFormField<String>);
    await tester.tap(selects.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Littoral').last);
    await tester.pumpAndSettle();
    await tester.tap(selects.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wouri').last);
    await tester.pumpAndSettle();
    await tester.tap(selects.at(2));
    await tester.pumpAndSettle();
    expect(find.text('Douala 1'), findsWidgets);
    await tester.tap(find.text('Douala 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rural'));
    await tester.pumpAndSettle();
    expect(find.text('Choisissez une réponse.'), findsNothing);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step4_filled_fr.png'));
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('step 5: the password, with its strength and the match', (tester) async {
    await saveStoredDraft(const RegisterDraft(4, RegForm(entityType: 'enterprise'), RegNames()));
    await _pump(tester, size: const Size(360, 1200));
    await tester.tap(find.textContaining('Sommaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sécurité').last);
    await tester.pumpAndSettle();
    expect(find.text('ÉTAPE 5 SUR 6'), findsOneWidget);
    // A restored draft never holds the password; the subtitle says so.
    expect(find.textContaining('jamais enregistré'), findsOneWidget);

    await tester.tap(find.text('Continuer vers Récapitulatif →'));
    await tester.pumpAndSettle();
    expect(find.text('Renseignez ce champ.'), findsNWidgets(2));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'abc');
    await tester.pumpAndSettle();
    expect(find.text('Utilisez au moins 8 caractères.'), findsOneWidget);
    expect(find.textContaining('Faible'), findsOneWidget);

    await tester.enterText(fields.at(0), 'Example-test9!');
    await tester.enterText(fields.at(1), 'Example-test9');
    await tester.pumpAndSettle();
    expect(find.text('⚠ Les mots de passe ne correspondent pas'), findsOneWidget);
    await tester.enterText(fields.at(1), 'Example-test9!');
    await tester.pumpAndSettle();
    expect(find.text('✓ Les mots de passe correspondent'), findsOneWidget);
    expect(find.textContaining('Très fort'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step5_fr.png'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('step 6: the review, and Soumettre asks for the certification', (tester) async {
    // Every answer but the password, which a draft never keeps.
    await saveStoredDraft(const RegisterDraft(
      5,
      RegForm(
        entityType: 'enterprise',
        respondent: RegRespondent(
          firstName: 'Awa',
          lastName: 'Ngono',
          function: 'Directeur Général',
          email: 'contact@exemple.cm',
          phone1: '655000000',
        ),
        entityData: {
          'companyName': 'Exemple SARL',
          'legalStatus': 'SARL',
          'taxNumber': 'M000000000000A',
          'cnpsNumber': '000-0000000-000-0',
          'mainActivity': 'Commerce de détail',
          'activitySector': 'Tertiaire/ Tertiary',
          'branchId': 'ec1b554a-91a5-4413-9566-ced775a7a8bd',
          'address': 'Rue de la Joie, Akwa',
          'phone': '677000000',
        },
        regionId: '20a54ba4-1ef5-467e-924f-02d09af36f78',
        departmentId: '34d54bc4-a967-46f4-b284-014738f71a61',
        subdivisionId: '9bf2bd55-b42f-43c8-82f0-2a54fd070246',
        area: 'Urbain',
      ),
      RegNames(regionName: 'Littoral', departmentName: 'Wouri', subdivisionName: 'Douala 1',
          branchName: 'Commerce de gros et de détail'),
    ));
    await _pump(tester, size: const Size(360, 3200));
    expect(find.text('ÉTAPE 5 SUR 6'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Example-test9!');
    await tester.enterText(fields.at(1), 'Example-test9!');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer vers Récapitulatif →'));
    await tester.pumpAndSettle();
    expect(find.text('ÉTAPE 6 SUR 6'), findsOneWidget);
    expect(find.text('Exemple SARL'), findsOneWidget);
    expect(find.text('Douala 1'), findsOneWidget);
    expect(find.text('Modifier'), findsNWidgets(5));

    await tester.tap(find.text('Soumettre'));
    await tester.pumpAndSettle();
    expect(find.text('Cochez cette case pour soumettre votre inscription.'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/register/step6_fr.png'));
    await tester.pump(const Duration(seconds: 1));
  });
}
