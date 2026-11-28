// The Modern Jobs wizard (react-web ModernJobsWizard), stage 1: the rail
// gate and section names as pure rules, then the shell itself on the
// enterprise and project forms, on a laptop and a phone.
//
//   flutter test test/modern_jobs_shell_test.dart
//   flutter test test/modern_jobs_shell_test.dart --update-goldens   (screenshots)
//
// Screenshots land in test/goldens/modern_jobs/.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dsmo_app/l10n/generated/app_localizations.dart';
import 'package:dsmo_app/screens/onefop/modern_jobs/mj_navigation.dart';
import 'package:dsmo_app/screens/onefop/modern_jobs/modern_jobs_shell.dart';
import 'package:dsmo_app/screens/onefop/onefop_form_constants.dart';
import 'package:dsmo_app/screens/onefop/onefop_unified_form_screen_v4.dart';

const _laptop = Size(1280, 900);

/// The employer quiz answered « Oui » with every choice (as phone_audit_test).
const _allYesScope = <String, dynamic>{
  '_scopeConfig': {
    'applications': true,
    'application_csp': ['cadres', 'maitrise', 'execution'],
    'application_age': ['15_24', '25_34', '35_plus'],
    'recruit': true,
    'recruit_types': ['permanent', 'temporaire'],
    'recruit_csp': ['cadres', 'maitrise', 'execution'],
    'recruit_age': ['15_24', '25_34', '35_plus'],
    'recruit_diploma': ['cep', 'bepc', 'probatoire', 'bac', 'bts', 'licence',
        'maitrise', 'master', 'dqp', 'cqp', 'autres', 'sans_diplome'],
    'disability': true,
    'vulnerable': true,
    'primo_seekers': true,
    'primo_seekers_csp': ['cadres', 'maitrise', 'execution'],
    'primo_seekers_age': ['15_24', '25_34', '35_plus'],
    'primo_workers': true,
    'primo_workers_types': ['permanent', 'temporaire'],
    'primo_workers_csp': ['cadres', 'maitrise', 'execution'],
    'primo_workers_age': ['15_24', '25_34', '35_plus'],
    'departures': true,
    'departure_reasons': ['licenciement', 'demission', 'retraite', 'autre'],
    'dismissal_technical': true,
    'interns': true,
    'intern_types': ['vacance', 'academique', 'professionnel', 'preemploi'],
    'skills_needs': true,
    'training_needs': true,
  },
};

/// The project quiz confirmed with every answer « Oui ».
const _ppAllYesScope = <String, dynamic>{
  '_scopeConfig': {
    'projectProgram': {
      'completedAt': '2026-11-27T10:00:00Z',
      'noOutcomes': false,
      'outcomes': ['employed', 'self_employed', 'jobs_created', 'trained'],
      'hasPermanentStaff': true,
      'hasTemporaryStaff': true,
      'hasRecruitment': true,
      'recruitmentTypes': ['permanent', 'temporary', 'disability', 'vulnerable'],
    },
  },
};
const _phone = Size(360, 1400);

Future<void> _pump(WidgetTester tester, EntityType type, Size size,
    {String lang = 'fr',
    Map<String, dynamic> initialData = const {},
    bool wizardChosen = true}) async {
  SharedPreferences.setMockInitialValues(
      wizardChosen ? {'onefop_view_mode': 'wizard'} : <String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnefopUnifiedFormScreenV4(
          entityType: type,
          initialData: {
            '__meta_establishment_name': 'Brasseries du Littoral SA',
            '__meta_establishment_id': 'EN26000412',
            ...initialData,
          },
          quarterCode: 'QUARTERLY_2026_T4_001',
          campaignPeriodStart: DateTime(2026, 10, 1),
          campaignPeriodEnd: DateTime(2026, 12, 31),
          onSave: (_) {},
        ),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    tester.takeException();
  }
}

Future<void> _flush(WidgetTester tester) async {
  // The controller's autosave timer, before teardown.
  await tester.pump(const Duration(seconds: 4));
}

Future<void> _shot(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp), matchesGoldenFile('goldens/modern_jobs/$name.png'));

void main() {
  group('rail gate (wizard-rail-gate.ts)', () {
    // Sections 0 and 1 done, quiz after section 1 unanswered, 2–4 open.
    const model = MjGateModel(
      sectionComplete: [true, true, false, false, false],
      quizAfterIndex: 1,
      quizComplete: false,
    );

    test('back is always open', () {
      expect(mjRailLock(model, const MjStep.section(0), const MjStep.section(3)), isNull);
    });

    test('forward stops at the unanswered quiz', () {
      expect(mjRailLock(model, const MjStep.section(2), const MjStep.section(1)),
          const MjStep.quiz());
      expect(mjGatedStep(model, const MjStep.section(4), const MjStep.section(0)),
          const MjStep.quiz());
      expect(mjRailLock(model, const MjStep.quiz(), const MjStep.section(0)), isNull);
    });

    test('an incomplete section before the quiz locks it', () {
      const m = MjGateModel(
          sectionComplete: [false, true, true], quizAfterIndex: 1, quizComplete: false);
      expect(mjRailLock(m, const MjStep.quiz(), const MjStep.section(0)),
          const MjStep.section(0));
    });

    test('the first incomplete step itself stays reachable', () {
      const m = MjGateModel(
          sectionComplete: [true, true, false, false], quizAfterIndex: 1, quizComplete: true);
      expect(mjRailLock(m, const MjStep.section(2), const MjStep.section(0)), isNull);
      expect(mjRailLock(m, const MjStep.section(3), const MjStep.section(0)),
          const MjStep.section(2));
    });

    test('without a quiz the quiz step is never locked', () {
      const m = MjGateModel(
          sectionComplete: [false, false], quizAfterIndex: null, quizComplete: false);
      expect(mjRailLock(m, const MjStep.quiz(), null), isNull);
    });

    test('the quiz sits after section1_*', () {
      expect(mjPreliminaryQuizSlot(['section0', 'section1_entreprise', 'section2']),
          (previous: 1, next: 2));
      expect(mjPreliminaryQuizSlot(['section0', 'section10']), isNull);
      expect(mjPreliminaryQuizSlot(['section0', 'section1_ong']), isNull);
    });
  });

  group('section names (onefop-section-title.ts)', () {
    test('capitals quietened, acronyms kept', () {
      expect(mjFormatSectionTitle("SECTION 1. IDENTIFICATION DE L'ONG", 1),
          "Section 1. Identification de l'ONG");
      expect(mjSectionTitleWithoutNumber('SECTION 2. EMPLOI ET TRAVAIL', 2),
          'Emploi et travail');
    });

    test('the project form names its body', () {
      expect(
          mjSectionNavTitle('section1_projectProgram', 'SECTION 1. IDENTIFICATION DE LA STRUCTURE',
              1, false, {'PP_S1Q01': 'Programme/ Program'}),
          'Identification du programme');
      expect(mjSectionNavTitle('section4_projectProgram', 'SECTION 4. DETAILS…', 4, true, null),
          'Headcount and recruitment');
    });
  });

  group('shell', () {
    testWidgets('enterprise opens in the wizard, on Section 0', (tester) async {
      await _pump(tester, EntityType.enterprise, _laptop);
      expect(find.byType(ModernJobsShell), findsOneWidget);
      expect(find.text('Sommaire'), findsOneWidget);
      expect(find.text('Quiz préalable'), findsOneWidget);
      expect(find.text('Récapitulatif et dépôt'), findsOneWidget);
      expect(find.textContaining('pour le 4e trimestre 2026'), findsWidgets);
      expect(debugLastOnefopFormController!.currentPage, 0);
      await _flush(tester);
    });

    testWidgets('Continue on an empty Section 0 stays there', (tester) async {
      await _pump(tester, EntityType.enterprise, _laptop);
      await tester.tap(find.byKey(const ValueKey('mj-nav-next')));
      await _settle(tester);
      expect(debugLastOnefopFormController!.currentPage, 0);
      await _flush(tester);
    });

    testWidgets('a locked section in the rail lands on the first incomplete one',
        (tester) async {
      await _pump(tester, EntityType.enterprise, _laptop);
      await tester.tap(find.byKey(const ValueKey('mj-rail-section3')));
      await _settle(tester);
      expect(debugLastOnefopFormController!.currentPage, 0);
      await _flush(tester);
    });

    testWidgets('the review lists what is left to correct', (tester) async {
      await _pump(tester, EntityType.enterprise, _laptop);
      await tester.tap(find.byKey(const ValueKey('mj-rail-validation')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mj-review-heading')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-review-issues')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-review-fix')), findsOneWidget);
      // « Précédent » goes back to the last section, through the gate.
      await tester.ensureVisible(find.byKey(const ValueKey('mj-review-back')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mj-review-back')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mj-review-heading')), findsNothing);
      await _flush(tester);
    });

    testWidgets('Section 2 with the quiz unanswered is the quiz', (tester) async {
      await _pump(tester, EntityType.enterprise, _laptop);
      debugLastOnefopFormController!.goto(2, focus: false);
      await _settle(tester);
      expect(find.byKey(const ValueKey('employer_scope_quiz')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-nav-next')), findsNothing);
      await _flush(tester);
    });

    testWidgets('a phone opens in the wizard with no setting', (tester) async {
      await _pump(tester, EntityType.cooperative, _phone, wizardChosen: false);
      expect(find.byType(ModernJobsShell), findsOneWidget);
      expect(find.text('Section 0 : Identification du répondant'), findsOneWidget);
      await _flush(tester);
    });

    testWidgets('Section 1 is four cards', (tester) async {
      await _pump(tester, EntityType.enterprise, _phone);
      debugLastOnefopFormController!.goto(1, focus: false);
      await _settle(tester);
      expect(find.text('Identité légale'), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-card-location')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-card-contact')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-card-activity')), findsOneWidget);
      await _flush(tester);
    });

    testWidgets('on a phone the keyboard gets the masthead and the bar back for the questions',
        (tester) async {
      await _pump(tester, EntityType.enterprise, _phone);
      expect(find.byKey(const ValueKey('mj-masthead-workspace')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-nav-next')), findsOneWidget);

      // The keyboard opens.
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await _settle(tester);
      expect(find.byKey(const ValueKey('mj-masthead-workspace')), findsNothing);
      expect(find.byKey(const ValueKey('mj-nav-next')), findsNothing);
      expect(find.byKey(const ValueKey('mj-section-heading')), findsOneWidget);

      // And closes: both come back.
      tester.view.resetViewInsets();
      await _settle(tester);
      expect(find.byKey(const ValueKey('mj-masthead-workspace')), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-nav-next')), findsOneWidget);
      await _flush(tester);
    });

    testWidgets('on a phone the rail is a sheet', (tester) async {
      await _pump(tester, EntityType.enterprise, _phone);
      expect(find.byType(ModernJobsShell), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-section-heading')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mj-sheet-opener')));
      await _settle(tester);
      expect(find.text('Fermer'), findsOneWidget);
      expect(find.byKey(const ValueKey('mj-rail-section0')), findsOneWidget);
      await _flush(tester);
    });
  });

  group('screenshots', () {
    Future<void> sections(WidgetTester tester, String name, EntityType type, Size size,
        {String lang = 'fr'}) async {
      // The quiz answered « Oui » throughout, so every table opens.
      await _pump(tester, type, size,
          lang: lang,
          initialData: type == EntityType.projectProgram ? _ppAllYesScope : _allYesScope);
      final ctrl = debugLastOnefopFormController!;
      for (var p = 0; p < ctrl.pageCount; p++) {
        ctrl.goto(p, focus: false);
        await _settle(tester);
        await _shot(tester, '${name}_p$p');
      }
      // Back to Section 0, so the next goto is a page change.
      ctrl.goto(0, focus: false);
      await _settle(tester);
      // On a phone the rail is in the sheet.
      if (find.byKey(const ValueKey('mj-rail-validation')).evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey('mj-sheet-opener')));
        await _settle(tester);
        await _shot(tester, '${name}_sheet');
      }
      await tester.tap(find.byKey(const ValueKey('mj-rail-validation')));
      await _settle(tester);
      await _shot(tester, '${name}_review');
      // Précédent from Section 2's first table reopens the quiz.
      ctrl.goto(2, focus: false);
      await _settle(tester);
      ctrl.setUnitCursor(ctrl.primarySection(2)!.id, 0);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mj-nav-previous')));
      await _settle(tester);
      await _shot(tester, '${name}_quiz');
      await _flush(tester);
    }

    testWidgets('enterprise, laptop', (t) => sections(t, 'enterprise_laptop', EntityType.enterprise, _laptop));
    testWidgets('enterprise, phone', (t) => sections(t, 'enterprise_phone', EntityType.enterprise, _phone));
    testWidgets('project, laptop, English',
        (t) => sections(t, 'project_laptop_en', EntityType.projectProgram, _laptop, lang: 'en'));
    testWidgets('administration, phone',
        (t) => sections(t, 'administration_phone', EntityType.administration, _phone));
  });
}
