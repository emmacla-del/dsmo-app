// The respondent's space, ported from react-web app/home
// (design/homepage-redesign), at phone width with sample data: the home
// page, the menu, Messages and Aide. Captured into
// test/goldens/respondent/ to compare with the React pages.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dsmo_app/l10n/generated/app_localizations.dart';
import 'package:dsmo_app/models/user.dart';
import 'package:dsmo_app/screens/respondent/respondent_data.dart';
import 'package:dsmo_app/screens/respondent/respondent_shell.dart';
import 'package:dsmo_app/ui/cam/cam_masthead.dart' show kCamleapWordmarkAsset;

const _data = RespondentData(
  company: {
    'name': 'ACME SARL',
    'entityType': 'ENTERPRISE',
    'establishmentId': 'EN26000112',
    'region': 'Centre',
    'department': 'Mfoundi',
    'subdivision': 'Yaoundé 1',
    'taxNumber': 'M012345678901A',
    'mainActivity': 'Conseil',
    'address': 'Rue 1.234, Bastos',
    'phone': '677123456',
  },
  quarter: {
    'code': 'QUARTERLY_2026_T4_001',
    'isOpen': true,
    'deadline': '2026-12-31T12:00:00Z',
  },
  onefop: [
    {
      'id': 'o1',
      'status': 'DRAFT',
      'quarterCode': 'QUARTERLY_2026_T4_001',
      'updatedAt': '2026-11-20T09:30:00Z',
      'entityType': 'ENTREPRISE',
    },
    {
      'id': 'o0',
      'status': 'APPROVED',
      'quarterCode': 'QUARTERLY_2026_T3_001',
      'submittedAt': '2026-09-15T10:00:00Z',
    },
  ],
  notifications: [
    {
      'id': 'n1',
      'subject': 'Ouverture de la campagne du 4e trimestre 2026',
      'body': "La campagne de collecte est ouverte jusqu'au 31 décembre 2026.",
      'createdAt': '2026-10-01T08:00:00Z',
    },
    {
      'id': 'n2',
      'subject': 'Inscription approuvée',
      'body': "Votre inscription a été approuvée par l'ONEFOP.",
      'createdAt': '2026-09-01T08:00:00Z',
      'readAt': '2026-09-02T08:00:00Z',
    },
  ],
  unreadCount: 1,
);

final _user = User.fromJson(const {
  'id': 'u1',
  'email': 'contact@acme.cm',
  'role': 'COMPANY',
  'status': 'ACTIVE',
});

Future<void> _pump(WidgetTester tester, {String lang = 'fr'}) async {
  tester.view.physicalSize = const Size(360, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  Future<void> noop() async {}
  await tester.pumpWidget(ProviderScope(
    overrides: [respondentDataProvider.overrideWith((ref) async => _data)],
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RespondentShell(
        user: _user,
        host: RespondentHost(
          openOnefop: noop,
          openDsmo: noop,
          openChooser: noop,
          openPdf: (_, __) async {},
          logout: noop,
        ),
      ),
    ),
  ));
  await tester.runAsync(() => precacheImage(
      const AssetImage(kCamleapWordmarkAsset), tester.element(find.byType(RespondentShell))));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home on a phone: identity, the survey and its track, earlier, messages',
      (tester) async {
    await _pump(tester);
    expect(find.text('ACME SARL'), findsOneWidget);
    expect(find.text('Entreprise · EN26000112 · Yaoundé 1, Mfoundi, Centre'), findsOneWidget);
    expect(find.text('Campagne du 4e trimestre 2026'), findsOneWidget);
    expect(find.text('Brouillon'), findsOneWidget);
    expect(find.text('Saisie'), findsOneWidget);
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('Échéance : 31/12/2026'), findsOneWidget);
    expect(find.text('Reprendre la saisie →'), findsOneWidget);
    expect(find.text('Déclarations précédentes', skipOffstage: false), findsOneWidget);
    expect(find.text('3e trimestre 2026', skipOffstage: false), findsOneWidget);
    expect(find.text('Derniers messages', skipOffstage: false), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/home_fr.png'));
  });

  testWidgets('the menu: the five destinations, counts, establishment, sign-out',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    for (final label in [
      'Accueil',
      'Mes enquêtes',
      'Messages',
      'Établissement & Paramètres',
      'Aide',
      'Se déconnecter',
    ]) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('T4 2026 · clôture 31/12'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/menu_fr.png'));
  });

  testWidgets('Messages and Aide', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Messages').last);
    await tester.pumpAndSettle();
    expect(find.text('Tous (2)'), findsOneWidget);
    expect(find.text('Non lus (1)'), findsOneWidget);
    expect(find.text('Marquer comme lu'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/messages_fr.png'));

    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aide'));
    await tester.pumpAndSettle();
    expect(find.text('Aide & Assistance'), findsOneWidget);
    expect(find.text('camleap@minefop.cm'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/help_fr.png'));
  });

  testWidgets('Mes enquêtes: tabs, rows, actions', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes enquêtes'));
    await tester.pumpAndSettle();
    expect(find.text('Toutes (2)'), findsOneWidget);
    expect(find.text('À traiter (1)'), findsOneWidget);
    expect(find.text('Visées (1)'), findsOneWidget);
    expect(find.text('Enquête ONEFOP · Entreprise · 4e trimestre 2026'), findsOneWidget);
    expect(find.text('Continuer →'), findsOneWidget);
    expect(find.text('PDF ↓'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/surveys_fr.png'));
  });

  testWidgets('Établissement & Paramètres: the record, then settings', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Établissement & Paramètres'));
    await tester.pumpAndSettle();
    expect(find.text("Fiche d'immatriculation"), findsOneWidget);
    expect(find.text('Télécharger mon attestation (PDF)'), findsOneWidget);
    expect(find.text('Raison sociale'), findsOneWidget);
    expect(find.text('M012345678901A', skipOffstage: false), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/establishment_fr.png'));
    await tester.tap(find.text('Paramètres & Sécurité'));
    await tester.pumpAndSettle();
    expect(find.text('Changer le mot de passe'), findsOneWidget);
    expect(find.text('Actif', skipOffstage: false), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/respondent/settings_fr.png'));
  });
}
