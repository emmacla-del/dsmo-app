// lib/screens/onefop/modern_jobs/modern_jobs_shell.dart
// ══════════════════════════════════════════════════════════════
// The Modern Jobs wizard, ported from react-web ModernJobsWizard.tsx: the
// one declaration wizard of the seven non-VT entity types (Administration,
// CTD, Coopérative, Entreprise, ONG, Projet/Programme).
//
//   masthead (ModernJobsHeader)
//   ┌ « Sommaire » rail ┬ the step in hand ───────────────────────┐
//   │ (≥ 1024px; a sheet │ a section, the preliminary quiz, or      │
//   │  opened by a       │ « Récapitulatif et dépôt »               │
//   │  button below)     │                                          │
//   └────────────────────┴──────────────────────────────────────────┘
//   Précédent ……………………………………………………………… Continuer → (not on the quiz,
//                                       which has its own, nor the review)
//
// Steps: Section 0 → Section 1 → the preliminary quiz → Section 2 → … →
// the review. The rail is gated like Continue (mj_navigation.dart): back is
// always open, forward stops at the first incomplete step.
//
// Stage 1 of the port: the frame, the rail, the steps and the review. The
// section body is still the app's own (one table or question group at a
// time, onefop_section_units.dart); SectionRenderer's body comes next.
// Data, validation, autosave and submission are the controller's, shared
// with the other layouts.
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../../../core/focus/compiler/section_title_lookup.dart';
import '../../../core/focus/renderers/guided_table_entry.dart' show GuidedHandle;
import '../../../core/focus/schema/field_schema.dart';
import '../../../core/focus/schema/section_schema.dart';
import '../../../core/focus/utils/table_response_status.dart';
import '../../../ui/cam/cam_home_widgets.dart' show CamButton;
import '../../../ui/cam/cam_tokens.dart';
import '../../../ui/cam/cam_wizard_rail.dart';
import '../onefop_form_controller.dart';
import '../onefop_section_units.dart';
import 'modern_jobs_header.dart';
import 'mj_navigation.dart';
import 'mj_text.dart';

enum _MjStage { section, quiz, review }

/// react-web SectionProgressStatus.
enum MjSectionStatus { complete, hasErrors, inProgress, notStarted }

class ModernJobsShell extends StatefulWidget {
  final OnefopFormController ctrl;

  /// react-web entityType: enterprise, cooperative, ctd, ong,
  /// administration, projectProgram.
  final String entityTypeName;
  final String? establishmentName;
  final String? establishmentId;
  final String? quarterCode;

  /// The section's tables and question groups, one shown at a time.
  final List<SectionUnit> Function(SectionSchema section) buildUnits;

  /// One question, as the rest of the app draws it (Sections 0 and 1).
  final Widget Function(FieldSchema field) buildField;

  /// Mode Guidé's own Suivant / Précédent for the unit shown, if any.
  final GuidedHandle? Function(SectionUnit unit)? guidedHandleFor;

  /// Whether this form has the preliminary quiz (employer or project form).
  final bool quizApplies;
  final bool Function() quizComplete;
  final Widget Function(VoidCallback onComplete, VoidCallback onBack) buildQuiz;

  /// « Soumettre la déclaration »: opens the official copy, where
  /// « Confirmer et soumettre » sends it.
  final Future<void> Function() onPreviewSubmit;
  final VoidCallback? onExit;
  final VoidCallback? onRetrySave;
  final bool canSubmit;
  final String? quarterStatusMessage;

  /// The app's Simple / Tableur choice, kept in the masthead while the
  /// wizard is offered beside them (wide screens only).
  final Widget? modeSwitch;

  const ModernJobsShell({
    super.key,
    required this.ctrl,
    required this.entityTypeName,
    required this.buildUnits,
    required this.buildField,
    required this.quizApplies,
    required this.quizComplete,
    required this.buildQuiz,
    required this.onPreviewSubmit,
    this.guidedHandleFor,
    this.establishmentName,
    this.establishmentId,
    this.quarterCode,
    this.onExit,
    this.onRetrySave,
    this.canSubmit = true,
    this.quarterStatusMessage,
    this.modeSwitch,
  });

  @override
  State<ModernJobsShell> createState() => _ModernJobsShellState();
}

class _ModernJobsShellState extends State<ModernJobsShell> with WidgetsBindingObserver {
  _MjStage _stage = _MjStage.section;

  /// Whether the on-screen keyboard is up. Read from the window, not from
  /// MediaQuery: the host Scaffold takes the keyboard's inset out of its
  /// body's MediaQuery, so this shell would never see it there.
  bool _keyboardUp = false;

  bool _readKeyboard() => View.of(context).viewInsets.bottom > 0;

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final up = _readKeyboard();
    if (up != _keyboardUp) setState(() => _keyboardUp = up);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keyboardUp = _readKeyboard();
  }
  final ScrollController _scroll = ScrollController();

  /// The page this shell last showed or opened itself; a different page
  /// on the controller was set from outside (a failed submission sending
  /// the respondent to the first incomplete page, say).
  int? _lastPage;

  OnefopFormController get _ctrl => widget.ctrl;
  List<SectionSchema> get _sections => _ctrl.schema!.sections;
  int get _index => _ctrl.currentPage.clamp(0, _sections.length - 1);

  ({int previous, int next})? get _quizSlot => widget.quizApplies
      ? mjPreliminaryQuizSlot([for (final s in _sections) s.id])
      : null;

  /// Sections after the quiz are the statistical-table sections (wide).
  int get _tableSectionsStart => _quizSlot?.next ?? 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl.addListener(_onCtrl);
    // N3: the controller restores the page it was left on; a page now past
    // an incomplete step (the quiz unanswered, say) lands on that step.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _ctrl.schema == null) return;
      final landed = mjGatedStep(_gate(), MjStep.section(_index), null);
      if (landed != MjStep.section(_index)) _openStep(landed);
    });
  }

  @override
  void didUpdateWidget(covariant ModernJobsShell old) {
    super.didUpdateWidget(old);
    if (old.ctrl != widget.ctrl) {
      old.ctrl.removeListener(_onCtrl);
      widget.ctrl.addListener(_onCtrl);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.removeListener(_onCtrl);
    _scroll.dispose();
    super.dispose();
  }

  void _onCtrl() {
    if (!mounted || _ctrl.schema == null) return;
    final page = _ctrl.currentPage;
    if (_lastPage != null && page != _lastPage) {
      // A page opened from outside the shell is a section to show — but
      // never a table section before the preliminary quiz is answered: the
      // tables stay closed until then, as Continue and the rail keep them.
      final slot = _quizSlot;
      _stage = slot != null && page >= slot.next && !widget.quizComplete()
          ? _MjStage.quiz
          : _MjStage.section;
    }
    _lastPage = page;
    setState(() {});
  }

  // ── Section state ─────────────────────────────────────────────

  List<FieldSchema> _visibleFields(SectionSchema s) => [
        for (final id in s.fieldIds)
          if (_ctrl.schema!.getField(id) case final f? when _ctrl.isFieldVisible(f)) f,
      ];

  bool _isTable(FieldSchema f) => f.type == 'table' || f.tableSpec != null;

  bool _filled(Object? v) =>
      v != null && v.toString().trim().isNotEmpty && !(v is List && v.isEmpty);

  /// A field holds an answer: its own value, a table's cell, or a table
  /// recorded as having nothing to report (react-web isFieldAnswered).
  bool _answered(FieldSchema f) {
    final data = _ctrl.data;
    if (_isTable(f)) {
      if (f.paperCode != null &&
          TableResponseStatus.isClosed(
              data[TableResponseStatus.fieldId(f.paperCode!)]?.toString())) {
        return true;
      }
      final prefixes = <String>{
        if (f.tableSpec?['prefix'] is String) (f.tableSpec!['prefix'] as String).toLowerCase(),
        if (f.paperCode != null) f.paperCode!.toLowerCase(),
        f.id.toLowerCase(),
      }.map((p) => '${p}_');
      return data.entries.any((e) =>
          !TableResponseStatus.isFieldId(e.key) &&
          _filled(e.value) &&
          prefixes.any(e.key.toLowerCase().startsWith));
    }
    return _filled(data[f.id]);
  }

  /// react-web getSectionProgressSummary().status, read off the app's own
  /// validation: started or not, a value that breaks its format, every
  /// required answer in or not. On the review stage a missing required
  /// answer counts as one to correct.
  MjSectionStatus _status(SectionSchema s, {bool review = false}) {
    final fields = _visibleFields(s);
    if (fields.isEmpty) return MjSectionStatus.complete;
    if (!fields.any(_answered)) return MjSectionStatus.notStarted;
    final formatError = fields.any(
        (f) => !_isTable(f) && _filled(_ctrl.data[f.id]) && !_ctrl.isFieldFilled(f));
    if (formatError) return MjSectionStatus.hasErrors;
    final complete = _ctrl.validateSection(s);
    if (review && !complete) return MjSectionStatus.hasErrors;
    return complete ? MjSectionStatus.complete : MjSectionStatus.inProgress;
  }

  MjGateModel _gate() => MjGateModel(
        sectionComplete: [for (final s in _sections) _ctrl.validateSection(s)],
        quizAfterIndex: _quizSlot?.previous,
        quizComplete: widget.quizComplete(),
      );

  MjStep? get _currentStep => switch (_stage) {
        _MjStage.review => null,
        _MjStage.quiz => const MjStep.quiz(),
        _MjStage.section => MjStep.section(_index),
      };

  String? _lockReason(MjText t, MjGateModel gate, MjStep target) {
    final lock = mjRailLock(gate, target, _currentStep);
    if (lock == null) return null;
    // The rail numbers sections from 0, as the paper form does.
    return lock.isQuiz ? t.railLockedQuiz : t.railLockedSection(lock.index);
  }

  // ── Moving between steps ──────────────────────────────────────

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openSection(int index, {bool lastUnit = false}) {
    setState(() => _stage = _MjStage.section);
    _lastPage = index;
    if (index != _ctrl.currentPage) _ctrl.goto(index, focus: false);
    _ctrl.setUnitCursor(_sections[index].id, lastUnit ? 1 << 30 : 0);
    _toTop();
  }

  void _openQuiz() {
    setState(() => _stage = _MjStage.quiz);
    _toTop();
  }

  void _openReview() {
    setState(() => _stage = _MjStage.review);
    _toTop();
  }

  void _openStep(MjStep step) => step.isQuiz ? _openQuiz() : _openSection(step.index);

  /// N2: a jump from the rail, the sheet, the review screen or « Corriger ».
  void _selectSection(int index) {
    final clamped = index.clamp(0, _sections.length - 1);
    _openStep(mjGatedStep(_gate(), MjStep.section(clamped), _currentStep));
  }

  void _selectQuiz() => _openStep(mjGatedStep(_gate(), const MjStep.quiz(), _currentStep));

  /// Sections 0 and 1 are one screen of cards (react-web SectionRenderer's
  /// section0 branch and Section1ThematicRenderer); the table sections
  /// show one table or topic at a time, as Guidé does.
  bool _ownsBody(SectionSchema s) => s.id == 'section0' || s.id.startsWith('section1_');

  List<SectionUnit> _unitsOf(SectionSchema s) =>
      _ownsBody(s) ? const [] : widget.buildUnits(s);

  int _unitIndex(SectionSchema s, List<SectionUnit> units) =>
      (_ctrl.unitCursor(s.id) ?? currentUnitIndex(_ctrl, units)).clamp(0, units.length - 1);

  /// The first field of [s] that keeps Continue from leaving it.
  FieldSchema? _firstBlocking(SectionSchema s) {
    for (final f in _visibleFields(s)) {
      if (!_ctrl.isFieldFilled(f)) return f;
    }
    return null;
  }

  /// Brings the first error of section [s] into view: its unit, then the field.
  void _revealFirstIssue(SectionSchema s) {
    final f = _firstBlocking(s);
    if (f == null) return;
    final units = _unitsOf(s);
    final at = units.indexWhere((u) => u.fieldIds.contains(f.id));
    if (at >= 0) _ctrl.setUnitCursor(s.id, at);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ctrl.focusFieldId(f.id);
    });
  }

  void _next() {
    final sec = _sections[_index];
    final units = _unitsOf(sec);
    if (units.isNotEmpty) {
      final idx = _unitIndex(sec, units);
      // Table-level steps stay free even while the section has errors: the
      // respondent reaches the later tables that fix them by moving forward.
      if (widget.guidedHandleFor?.call(units[idx])?.advance() ?? false) return;
      if (idx < units.length - 1) {
        advanceToUnit(_ctrl, sec, units, idx);
        _toTop();
        return;
      }
    }
    // Leaving the section is blocked while it still has errors; Continue
    // takes the respondent to the first one instead.
    if (!_ctrl.validatePage(_index)) {
      _ctrl.flagBlockedPage(_index);
      _ctrl.touchAllRequired();
      _revealFirstIssue(sec);
      setState(() {});
      return;
    }
    if (_quizSlot != null && _index == _quizSlot!.previous) {
      _openQuiz();
    } else if (_index < _sections.length - 1) {
      _openSection(_index + 1);
    } else {
      _openReview();
    }
  }

  void _prev() {
    final sec = _sections[_index];
    final units = _unitsOf(sec);
    if (units.isNotEmpty) {
      final idx = _unitIndex(sec, units);
      if (widget.guidedHandleFor?.call(units[idx])?.retreat() ?? false) return;
      if (idx > 0) {
        retreatToUnit(_ctrl, sec, units, idx);
        _toTop();
        return;
      }
    }
    if (_quizSlot != null && _index == _quizSlot!.next) {
      _openQuiz();
    } else if (_index > 0) {
      _openSection(_index - 1, lastUnit: true);
    }
  }

  /// V6: the earliest issue in step order — the quiz sitting after its
  /// section — so the rail gate always lets it through.
  void _corriger() {
    final gate = _gate();
    final first = mjFirstIncompleteStep(gate);
    if (first == null) {
      _selectSection(0);
      return;
    }
    if (first.isQuiz) {
      _selectQuiz();
      return;
    }
    _selectSection(first.index);
    _revealFirstIssue(_sections[first.index]);
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final t = MjText.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 1024;
    final railWidth = width < 1400 ? 240.0 : 280.0;
    // While the keyboard is up on a phone or tablet, the masthead and the
    // Précédent / Continuer bar give their height to the questions: with
    // both, a phone kept less than a third of its screen for the field being
    // typed. They come back as soon as the keyboard closes.
    final typing = !desktop && _keyboardUp;

    final Widget stage = switch (_stage) {
      _MjStage.quiz => widget.buildQuiz(
          () => _openSection(_quizSlot?.next ?? _index),
          () => _openSection(_quizSlot?.previous ?? _index, lastUnit: true),
        ),
      _MjStage.review => _review(context, t, width),
      _MjStage.section => _sectionStage(context, t, desktop),
    };

    final double maxWidth = switch (_stage) {
      _MjStage.quiz => 680,
      _MjStage.review => 1100,
      _MjStage.section => _index >= _tableSectionsStart ? 1360 : 760,
    };
    final sidePad = (width * .015).clamp(12.0, 24.0);

    final main = LayoutBuilder(builder: (context, box) {
      return SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(sidePad, CamSpace.s5, sidePad, CamSpace.s5),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              minHeight: _stage == _MjStage.quiz
                  ? (box.maxHeight - 2 * CamSpace.s5).clamp(0.0, double.infinity)
                  : 0),
          child: Align(
            alignment: _stage == _MjStage.quiz ? Alignment.center : Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // On a phone, a section opens under a progress card that also
                  // opens the « Sommaire » sheet.
                  if (!desktop && width < 600 && _stage == _MjStage.section)
                    _phoneProgress(context, t)
                  else if (!desktop)
                    Padding(
                      padding: const EdgeInsets.only(bottom: CamSpace.s4),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: CamButton(
                          key: const ValueKey('mj-sheet-opener'),
                          label: t.railTitle,
                          primary: false,
                          onPressed: () => _openSheet(context, t),
                        ),
                      ),
                    ),
                  stage,
                ],
              ),
            ),
          ),
        ),
      );
    });

    return ColoredBox(
      color: CamColors.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (typing)
            // Keep clear of the status bar the masthead was covering.
            SizedBox(height: MediaQuery.paddingOf(context).top)
          else
            ModernJobsHeader(
              entityType: widget.entityTypeName,
              establishmentName: widget.establishmentName,
              establishmentId: widget.establishmentId,
              quarterCode: widget.quarterCode,
              saveFailed: _ctrl.saveFailed,
              onRetrySave: widget.onRetrySave,
              entryModeSlot: desktop ? widget.modeSwitch : null,
              onExit: widget.onExit,
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (desktop) _rail(t, sheet: false, width: railWidth),
                Expanded(child: main),
              ],
            ),
          ),
          if (_stage == _MjStage.section && !typing)
            _navBar(context, t, desktop: desktop, railWidth: railWidth, width: width),
        ],
      ),
    );
  }

  // ── The rail ──────────────────────────────────────────────────

  Widget _rail(MjText t, {required bool sheet, double width = 280, VoidCallback? after}) {
    final en = t.en;
    final slot = _quizSlot;
    final review = _stage == _MjStage.review;
    final statuses = [for (final s in _sections) _status(s, review: review)];
    final gate = _gate();
    final done = statuses.where((s) => s == MjSectionStatus.complete).length;

    String stateLabel(CamStepState s) => switch (s) {
          CamStepState.done => t.stateDone,
          CamStepState.current || CamStepState.currentComplete => t.stateCurrent,
          CamStepState.inProgress => t.stateInProgress,
          CamStepState.error => t.stateError,
          CamStepState.locked => t.stateLocked,
          CamStepState.todo => t.stateTodo,
        };

    VoidCallback? tap(VoidCallback? f) => f == null
        ? null
        : () {
            after?.call();
            f();
          };

    final steps = <CamWizardStep>[];
    for (var i = 0; i < _sections.length; i++) {
      final sec = _sections[i];
      final isCurrent = _stage == _MjStage.section && i == _index;
      final status = statuses[i];
      final lock = _lockReason(t, gate, MjStep.section(i));
      final state = status == MjSectionStatus.hasErrors
          ? CamStepState.error
          : isCurrent
              ? (status == MjSectionStatus.complete
                  ? CamStepState.currentComplete
                  : CamStepState.current)
              : lock != null
                  ? CamStepState.locked
                  : status == MjSectionStatus.complete
                      ? CamStepState.done
                      : status == MjSectionStatus.inProgress
                          ? CamStepState.inProgress
                          : CamStepState.todo;
      String? detail;
      if (state == CamStepState.error) {
        detail = t.stateError;
      } else if (isCurrent) {
        final tables = _visibleFields(sec).where((f) =>
            _isTable(f) &&
            !(f.paperCode != null &&
                TableResponseStatus.isClosed(
                    _ctrl.data[TableResponseStatus.fieldId(f.paperCode!)]?.toString())));
        if (tables.length > 1) detail = t.tableCount(tables.length);
      }
      steps.add(CamWizardStep(
        key: sec.id,
        marker: '$i',
        name: _navTitle(sec, i, en),
        state: state,
        stateLabel: stateLabel(state),
        detail: detail,
        lockReason: lock,
        onSelect: lock != null ? null : tap(() => _selectSection(i)),
      ));
      if (slot != null && i == slot.previous) {
        final configured = gate.quizComplete;
        final qLock = _lockReason(t, gate, const MjStep.quiz());
        final quizState = _stage == _MjStage.quiz
            ? (configured ? CamStepState.currentComplete : CamStepState.current)
            : qLock != null
                ? CamStepState.locked
                : configured
                    ? CamStepState.done
                    : CamStepState.todo;
        steps.add(CamWizardStep(
          key: 'scope-configuration',
          marker: '?',
          name: t.railQuiz,
          state: quizState,
          stateLabel: stateLabel(quizState),
          lockReason: qLock,
          onSelect: qLock != null ? null : tap(_selectQuiz),
        ));
      }
    }
    final reviewState = review ? CamStepState.current : CamStepState.todo;
    steps.add(CamWizardStep(
      key: 'validation',
      marker: '${_sections.length}',
      name: t.railReview,
      state: reviewState,
      stateLabel: stateLabel(reviewState),
      onSelect: tap(_openReview),
    ));

    return CamWizardRail(
      title: t.railTitle,
      progressLabel: t.railProgress(done, _sections.length),
      progressBarLabel: t.railProgressBar,
      done: done,
      total: _sections.length,
      navLabel: t.railNavLabel,
      steps: steps,
      sheet: sheet,
      width: width,
    );
  }

  String _rawTitle(SectionSchema s, bool en) =>
      SectionTitleLookup.getTitle(s.id, Locale(en ? 'en' : 'fr'));

  String _navTitle(SectionSchema s, int i, bool en) =>
      mjSectionNavTitle(s.id, _rawTitle(s, en), i, en, _ctrl.data);

  int _sectionNumber(SectionSchema s, int fallback) {
    final m = RegExp(r'section(\d+)', caseSensitive: false).firstMatch(s.id);
    return m != null ? int.parse(m.group(1)!) : fallback;
  }

  void _openSheet(BuildContext context, MjText t) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CamColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(CamSpace.radiusLg)),
      ),
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * .82),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(CamSpace.s4, CamSpace.s5, CamSpace.s4, CamSpace.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(t.railTitle,
                          style: CamType.style(
                              size: CamType.sizeLg,
                              weight: FontWeight.w700,
                              height: CamType.lineTitle)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(t.close,
                        style: CamType.style(
                            size: CamType.sizeSm, weight: FontWeight.w600, color: CamColors.green)),
                  ),
                ]),
                const SizedBox(height: CamSpace.s4),
                _rail(t, sheet: true, after: () => Navigator.of(sheetContext).pop()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The phone's progress card: « Étape n sur N », a
  /// segment per section (green: complete, red: answers to correct, dark:
  /// the one in hand) and « Sommaire », which opens the sheet.
  Widget _phoneProgress(BuildContext context, MjText t) {
    final total = _sections.length;
    final statuses = [for (final s in _sections) _status(s)];
    final name = _navTitle(_sections[_index], _index, t.en);
    final radius = BorderRadius.circular(CamSpace.radiusLg);
    return Padding(
      padding: const EdgeInsets.only(bottom: CamSpace.s4),
      child: Material(
        color: CamColors.surface,
        shape: RoundedRectangleBorder(
            borderRadius: radius, side: const BorderSide(color: CamColors.border)),
        child: InkWell(
          key: const ValueKey('mj-sheet-opener'),
          borderRadius: radius,
          onTap: () => _openSheet(context, t),
          child: Semantics(
            button: true,
            label: '${t.sectionOf(_index + 1, total)}, $name. ${t.railTitle}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(CamSpace.s4, CamSpace.s3, CamSpace.s3, CamSpace.s3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // The section's title is the heading just below: not repeated.
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(
                    child: Text(t.sectionOf(_index + 1, total),
                        style: CamType.style(
                            size: CamType.sizeSm, weight: FontWeight.w600, color: CamColors.text)),
                  ),
                  const SizedBox(width: CamSpace.s2),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(t.railTitle,
                        style: CamType.style(
                            size: CamType.sizeSm, weight: FontWeight.w600, color: CamColors.green)),
                    const Icon(Icons.expand_more, size: 20, color: CamColors.green),
                  ]),
                ]),
                const SizedBox(height: CamSpace.s3),
                Row(children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          color: i == _index
                              ? CamColors.greenDark
                              : switch (statuses[i]) {
                                  MjSectionStatus.complete => CamColors.green,
                                  MjSectionStatus.hasErrors => CamColors.error,
                                  MjSectionStatus.inProgress => CamColors.successBorder,
                                  MjSectionStatus.notStarted => CamColors.border,
                                },
                        ),
                      ),
                    ),
                  ],
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ── A section ─────────────────────────────────────────────────

  Widget _sectionStage(BuildContext context, MjText t, bool desktop) {
    final sec = _sections[_index];
    final units = _unitsOf(sec);
    final en = t.en;

    final heading = sec.id == 'section0'
        ? t.section0Heading
        : sec.id == 'section1_projectProgram'
            ? 'Section 1. ${mjPpIdentificationTitle(mjPpNatureKind(_ctrl.data['PP_S1Q01']), en)}'
            : mjFormatSectionTitle(_rawTitle(sec, en), _sectionNumber(sec, _index));
    final multiTable = units.length > 1;
    final String? lede = multiTable
        ? null
        : sec.id == 'section0'
            ? t.section0Intro(widget.entityTypeName, mjPpEntity(_ctrl.data['PP_S1Q01'], en))
            : null;
    final completed = units.where((u) => isUnitDone(_ctrl, u)).length;

    final body = <Widget>[];
    if (sec.id == 'section0') {
      body.add(_card(t, children: _fieldColumn(_section0Fields(sec))));
    } else if (sec.id.startsWith('section1_')) {
      body.addAll(_section1Cards(t, sec));
    } else if (units.isEmpty) {
      if (widget.quizApplies) body.add(_allNoneCard(t));
    } else {
      final idx = _unitIndex(sec, units);
      final unit = units[idx];
      _ctrl.setRevealedFieldIds(unit.fieldIds);
      _ctrl.setRevealBoundaryActions(forward: _next, backward: _prev);
      body.add(KeyedSubtree(
        key: _ctrl.keyForUnit(unit.key),
        child: UnitTransition(
          child: KeyedSubtree(key: ValueKey(unit.key), child: unit.content()),
        ),
      ));
    }

    return Column(
      key: ValueKey('mj-section-${sec.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _sectionMasthead(t,
            heading: heading,
            showHeading: !desktop,
            count: multiTable ? t.topicsSummary(units.length, completed) : null,
            lede: lede),
        ...body,
      ],
    );
  }

  /// The section's title, its table count or opening line, and the note on
  /// required questions. The rail names the section on a wide screen, so
  /// the title is kept there for the screen reader only (.cam-rail-named);
  /// the note stays either way.
  Widget _sectionMasthead(MjText t,
      {required String heading, required bool showHeading, String? count, String? lede}) {
    final info = Tooltip(
      message: t.requiredQuestionsNote,
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: t.requiredQuestionsNote,
        button: true,
        excludeSemantics: true,
        child: const SizedBox(
          width: 32,
          height: 32,
          child: Icon(Icons.info_outline, size: 18, color: CamColors.textMuted),
        ),
      ),
    );
    if (!showHeading) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, label: heading, child: const SizedBox.shrink()),
        Align(alignment: Alignment.centerRight, child: info),
        const SizedBox(height: CamSpace.s2),
      ]);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: CamSpace.s4),
      padding: const EdgeInsets.only(bottom: CamSpace.s3),
      decoration:
          const BoxDecoration(border: Border(bottom: BorderSide(color: CamColors.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(
              header: true,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: heading,
                      style: CamType.style(
                          size: CamType.sizeXl, weight: FontWeight.w700, height: 1.25)),
                  if (count != null)
                    TextSpan(
                        text: '  ($count)',
                        style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
                ]),
                key: const ValueKey('mj-section-heading'),
              ),
            ),
            if (lede != null)
              Padding(
                padding: const EdgeInsets.only(top: CamSpace.s1),
                child: Text(lede,
                    style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
              ),
          ]),
        ),
        const SizedBox(width: CamSpace.s2),
        info,
      ]),
    );
  }

  List<FieldSchema> _section0Fields(SectionSchema sec) {
    final byId = {
      for (final f in _visibleFields(sec))
        if (!TableResponseStatus.isFieldId(f.id)) f.id: f,
    };
    return [for (final id in mjSection0Order(byId.keys.toList())) byId[id]!];
  }

  List<Widget> _fieldColumn(List<FieldSchema> fields) => [
        for (var i = 0; i < fields.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          KeyedSubtree(key: ValueKey('mj-field-${fields[i].id}'), child: widget.buildField(fields[i])),
        ],
      ];

  /// Section1ThematicRenderer: identity, location, contact, activity; each a
  /// card with its title, description and status. PP_S1Q01 was answered at
  /// registration and is not asked again.
  List<Widget> _section1Cards(MjText t, SectionSchema sec) {
    final entity = sec.id.substring('section1_'.length);
    final all = [
      for (final id in sec.fieldIds)
        if (id != 'PP_S1Q01' && !TableResponseStatus.isFieldId(id))
          if (_ctrl.schema!.getField(id) case final f?) f,
    ];
    final out = <Widget>[];
    for (final card in mjSection1Cards) {
      final fields = all.where((f) => mjSection1Card(f.id) == card).toList();
      if (fields.isEmpty) continue;
      final visible = fields.where(_ctrl.isFieldVisible).toList();
      final required = visible.where((f) => f.required).toList();
      final allRequired = required.isNotEmpty
          ? required.every((f) => _filled(_ctrl.data[f.id]))
          : visible.any((f) => _filled(_ctrl.data[f.id]));
      final anyFilled = fields.any((f) => _filled(_ctrl.data[f.id]));
      final hasErrors = visible.any(_ctrl.hasError);
      final status = hasErrors
          ? 'has-errors'
          : allRequired
              ? 'complete'
              : anyFilled
                  ? 'in-progress'
                  : 'not-started';
      // The project form's identity card sits right under « Section 1.
      // Identification du projet »: no second heading, chip or description.
      final ppIdentity = card == 'identity' && entity == 'projectProgram';
      out.add(_card(
        t,
        key: ValueKey('mj-card-$card'),
        title: ppIdentity ? null : t.cardTitle(card, entity),
        description: ppIdentity ? null : t.cardDescription(card, entity),
        status: ppIdentity ? null : status,
        children: _fieldColumn(visible),
      ));
    }
    return out;
  }

  /// FormSectionCard: white, a hairline, 24px inside, 24px under.
  Widget _card(MjText t,
      {Key? key, String? title, String? description, String? status, required List<Widget> children}) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: CamSpace.s5),
      padding: const EdgeInsets.all(CamSpace.s5),
      decoration: BoxDecoration(
        color: CamColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: CamColors.border),
        boxShadow: const [BoxShadow(color: Color(0x0A141E14), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null || status != null)
            Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: 12,
                runSpacing: 8,
                children: [
                  if (title != null)
                    Semantics(
                      header: true,
                      child: Text(title,
                          style: CamType.style(
                              size: CamType.sizeXl,
                              weight: FontWeight.w700,
                              height: CamType.lineTitle)),
                    ),
                  if (status != null) _statusChip(t, status),
                ],
              ),
            ),
          if (description != null)
            Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s4),
              child: Text(description,
                  style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted, height: 1.4)),
            ),
          ...children,
        ],
      ),
    );
  }

  /// StatusChip: icon and words together, never colour alone; nothing for
  /// a card not started.
  Widget _statusChip(MjText t, String status) {
    if (status == 'not-started') return const SizedBox.shrink();
    final (Color bg, Color border, Color fg, String icon) = switch (status) {
      'has-errors' => (CamColors.errorBg, CamColors.error, CamColors.error, '⚠'),
      'complete' => (CamColors.successBg, CamColors.green, CamColors.green, '✓'),
      _ => (CamColors.bg, CamColors.border, CamColors.textMuted, '●'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CamSpace.radiusSm),
        border: Border.all(color: border),
      ),
      child: Text('$icon ${t.cardStatus(status)}',
          style: CamType.style(size: CamType.size3xs, weight: FontWeight.w600, color: fg)),
    );
  }

  /// Every table of the section answered « nothing to report » in the quiz.
  Widget _allNoneCard(MjText t) {
    return Container(
      key: const ValueKey('mj-all-none'),
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: CamColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: CamColors.border),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(t.allNone,
            textAlign: TextAlign.center,
            style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w700)),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(t.noTablesFromQuiz,
              textAlign: TextAlign.center,
              style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted, height: 1.5)),
        ),
        const SizedBox(height: 20),
        CamButton(label: t.editQuiz, primary: false, small: true, onPressed: _selectQuiz),
      ]),
    );
  }

  // ── The bottom bar (ModernJobsNavigation / WizardNavigation) ──

  Widget _navBar(BuildContext context, MjText t,
      {required bool desktop, required double railWidth, required double width}) {
    final sec = _sections[_index];
    final units = _unitsOf(sec);
    final isLastSection = _index == _sections.length - 1;
    final guided = width < 600;

    String clean(String raw) {
      final s = raw.trim();
      return s.length > 28 ? '${s.substring(0, 27)}…' : s;
    }

    String nextLabel = isLastSection ? t.navReviewSubmit : t.navContinue;
    String prevLabel = t.previous;
    if (units.length > 1) {
      final idx = _unitIndex(sec, units);
      final current = idx + 1;
      final total = units.length;
      if (current < total) {
        final target = clean(units[idx + 1].shortLabel);
        nextLabel = target.isNotEmpty
            ? t.continueTo(target)
            : (guided ? t.nextStep : t.nextTable);
      } else {
        nextLabel = isLastSection ? t.reviewSubmit : t.nextSection;
      }
      if (current > 1) {
        final target = clean(units[idx - 1].shortLabel);
        prevLabel = target.isNotEmpty
            ? t.backTo(target)
            : (guided ? t.previousStep : t.previousTable);
      }
    }
    final previousDisabled = _index == 0;
    final maxW = _index >= _tableSectionsStart ? 1360.0 : 760.0;

    // On a phone the two buttons fill the bar, Continue the wider, both
    // thumb-sized (CamButton block: 48px).
    final phone = width < 600;
    final row = Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Flexible(
        flex: phone ? 2 : 1,
        fit: phone ? FlexFit.tight : FlexFit.loose,
        child: CamButton(
          key: const ValueKey('mj-nav-previous'),
          label: '←  $prevLabel',
          primary: false,
          block: phone,
          onPressed: previousDisabled ? null : _prev,
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        flex: phone ? 3 : 1,
        fit: phone ? FlexFit.tight : FlexFit.loose,
        child: CamButton(
          key: const ValueKey('mj-nav-next'),
          label: '$nextLabel  ${isLastSection ? '✓' : '→'}',
          block: phone,
          onPressed: _next,
        ),
      ),
    ]);

    return Semantics(
      container: true,
      label: t.navLabel,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: CamColors.surface,
          border: Border(top: BorderSide(color: CamColors.border)),
          boxShadow: [BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, -2))],
        ),
        child: SafeArea(
          top: false,
          // The bar sits in a Column, which gives it no height: the rail's
          // spacer is as tall as the buttons, so the row takes theirs.
          child: IntrinsicHeight(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (desktop)
                Container(
                  width: railWidth,
                  constraints: const BoxConstraints(minHeight: 64),
                  decoration: const BoxDecoration(
                      border: Border(right: BorderSide(color: CamColors.border))),
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: (width * .03).clamp(12.0, 24.0), vertical: 12),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxW),
                      child: row,
                    ),
                  ),
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  // ── « Récapitulatif et dépôt » ────────────────────────────────

  Widget _review(BuildContext context, MjText t, double width) {
    final en = t.en;
    final locale = Locale(en ? 'en' : 'fr');
    final gate = _gate();
    final issues = <({String label, int section})>[];
    for (var i = 0; i < _sections.length; i++) {
      for (final label in _ctrl.missingLabels(_sections[i], locale)) {
        issues.add((label: label, section: i));
      }
    }
    final quizMissing = gate.quizAfterIndex != null && !gate.quizComplete;
    final issueCount = issues.length + (quizMissing ? 1 : 0);
    final flags = _ctrl.coherenceFlags;
    final twoColumns = width >= 1100;

    Widget link(String label, VoidCallback onTap, {bool quiet = false, Key? key}) => InkWell(
          key: key,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CamSpace.s2, horizontal: CamSpace.s1),
            child: Text(label,
                style: CamType.style(
                  size: CamType.sizeSm,
                  weight: FontWeight.w600,
                  color: quiet ? CamColors.textMuted : CamColors.green,
                  decoration: quiet ? null : TextDecoration.underline,
                )),
          ),
        );

    final head = Padding(
      padding: const EdgeInsets.only(bottom: CamSpace.s5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          header: true,
          child: Text(t.reviewHeading,
              key: const ValueKey('mj-review-heading'),
              style: CamType.style(
                  size: CamType.sizeXl, weight: FontWeight.w700, height: CamType.lineTitle)),
        ),
        const SizedBox(height: CamSpace.s2),
        Text(t.reviewIntro,
            style: CamType.style(size: CamType.sizeSm, color: CamColors.textMuted, height: 1.5)),
      ]),
    );

    final issueNotice = issueCount == 0
        ? null
        : Container(
            key: const ValueKey('mj-review-issues'),
            margin: const EdgeInsets.only(bottom: CamSpace.s5),
            padding: const EdgeInsets.symmetric(vertical: CamSpace.s4, horizontal: CamSpace.s5),
            decoration: BoxDecoration(
              color: CamColors.errorBg,
              borderRadius: BorderRadius.circular(CamSpace.radiusSm),
              border: Border.all(color: CamColors.errorBorder),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.issuesTitle(issueCount),
                  style: CamType.style(
                      size: CamType.sizeBase, weight: FontWeight.w600, color: CamColors.error)),
              const SizedBox(height: CamSpace.s1),
              Text(t.issuesBody,
                  style: CamType.style(size: CamType.sizeSm, color: CamColors.textMuted, height: 1.5)),
              const SizedBox(height: CamSpace.s3),
              if (quizMissing)
                _bullet(Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(t.railLockedQuiz,
                      style: CamType.style(size: CamType.sizeSm, weight: FontWeight.w600)),
                  const SizedBox(width: CamSpace.s2),
                  link('(${t.railQuiz})', _selectQuiz),
                ])),
              for (final issue in issues)
                _bullet(Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(issue.label,
                      style: CamType.style(size: CamType.sizeSm, weight: FontWeight.w600)),
                  const SizedBox(width: CamSpace.s2),
                  link('(${_navTitle(_sections[issue.section], issue.section, en)})', () {
                    _selectSection(issue.section);
                    _revealFirstIssue(_sections[issue.section]);
                  }),
                ])),
            ]),
          );

    final closedNotice = widget.canSubmit
        ? null
        : Container(
            margin: const EdgeInsets.only(bottom: CamSpace.s5),
            padding: const EdgeInsets.symmetric(vertical: CamSpace.s4, horizontal: CamSpace.s5),
            decoration: BoxDecoration(
              color: CamColors.warningBg,
              borderRadius: BorderRadius.circular(CamSpace.radiusSm),
              border: Border.all(color: CamRailColors.gold),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.periodClosed,
                  style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w600)),
              if (widget.quarterStatusMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: CamSpace.s1),
                  child: Text(widget.quarterStatusMessage!,
                      style: CamType.style(size: CamType.sizeSm, color: CamColors.textMuted)),
                ),
            ]),
          );

    final phone = width <= 640;
    final sectionRows = Container(
      margin: const EdgeInsets.only(bottom: CamSpace.s5),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: CamColors.border))),
      child: Column(children: [
        for (var i = 0; i < _sections.length; i++)
          _reviewRow(t, i, _status(_sections[i], review: true), phone, link),
      ]),
    );

    final coherence = flags.isEmpty
        ? null
        : Container(
            margin: const EdgeInsets.only(bottom: 20),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: const BoxDecoration(
              color: CamColors.warningBg,
              border: Border(
                left: BorderSide(color: CamColors.amberText, width: 4),
                top: BorderSide(color: Color(0xFFF0D999)),
                right: BorderSide(color: Color(0xFFF0D999)),
                bottom: BorderSide(color: Color(0xFFF0D999)),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t.pointsToCheck(flags.length),
                  style: CamType.style(
                      size: CamType.sizeSm, weight: FontWeight.w700, color: CamColors.amberText)),
              const SizedBox(height: 2),
              Text(t.coherenceIntro,
                  style: CamType.style(size: CamType.size3xs, color: CamColors.textMuted)),
              const SizedBox(height: 10),
              for (final flag in flags)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Color(0xFFF0D999)))),
                  child: Text(flag.message.of(locale),
                      style: CamType.style(size: CamType.sizeXs, height: 1.45)),
                ),
            ]),
          );

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        sectionRows,
        if (coherence != null) coherence,
        Padding(
          padding: const EdgeInsets.only(top: CamSpace.s5),
          child: Align(
            alignment: Alignment.centerLeft,
            child: link('← ${t.previous}', () => _selectSection(_sections.length - 1),
                quiet: true, key: const ValueKey('mj-review-back')),
          ),
        ),
      ],
    );

    final aside = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t.depositTitle,
            style: CamType.style(size: CamType.sizeLg, weight: FontWeight.w600)),
        const SizedBox(height: CamSpace.s3),
        Text(t.depositBody,
            style: CamType.style(size: CamType.sizeSm, color: CamColors.textMuted, height: 1.5)),
        const SizedBox(height: CamSpace.s2 + CamSpace.s3),
        CamButton(
          key: const ValueKey('mj-review-submit'),
          label: '${t.submitDeclaration}  →',
          block: true,
          onPressed: widget.canSubmit
              ? () {
                  // With issues left, the list of them at the top is where
                  // the respondent is sent (react-web focusValidationSummary).
                  if (issueCount > 0) {
                    _toTop();
                    return;
                  }
                  widget.onPreviewSubmit();
                }
              : null,
        ),
        if (issueCount > 0) ...[
          const SizedBox(height: CamSpace.s3),
          CamButton(
            key: const ValueKey('mj-review-fix'),
            label: t.fixIssues(issueCount),
            primary: false,
            block: true,
            onPressed: _corriger,
          ),
        ],
      ],
    );

    return Column(
      key: const ValueKey('mj-review'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        head,
        if (issueNotice != null) issueNotice,
        if (closedNotice != null) closedNotice,
        if (twoColumns)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: main),
            const SizedBox(width: CamSpace.s7),
            Container(
              width: 300,
              padding: const EdgeInsets.only(left: CamSpace.s6),
              decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: CamColors.border))),
              child: aside,
            ),
          ])
        else ...[
          main,
          const SizedBox(height: CamSpace.s5),
          Container(
            padding: const EdgeInsets.only(top: CamSpace.s5),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: CamColors.border))),
            child: aside,
          ),
        ],
      ],
    );
  }

  Widget _bullet(Widget child) => Padding(
        padding: const EdgeInsets.only(left: CamSpace.s2, bottom: CamSpace.s2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, right: 10),
            child: Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(color: CamColors.text, shape: BoxShape.circle)),
          ),
          Expanded(child: child),
        ]),
      );

  Widget _reviewRow(MjText t, int i, MjSectionStatus status, bool phone,
      Widget Function(String, VoidCallback, {bool quiet, Key? key}) link) {
    final sec = _sections[i];
    final name = _navTitle(sec, i, t.en);
    final statusLabel = switch (status) {
      MjSectionStatus.complete => t.statusCompleted,
      MjSectionStatus.hasErrors => t.statusToCorrect,
      MjSectionStatus.inProgress => t.statusInProgress,
      MjSectionStatus.notStarted => t.stateTodo,
    };
    final statusText = Text(statusLabel,
        style: CamType.style(
          size: CamType.sizeBase,
          weight: status == MjSectionStatus.complete || status == MjSectionStatus.hasErrors
              ? FontWeight.w600
              : FontWeight.w400,
          color: status == MjSectionStatus.complete
              ? CamColors.green
              : status == MjSectionStatus.hasErrors
                  ? CamColors.error
                  : CamColors.textMuted,
        ));
    final (Color fill, Color ring, Color ink) = switch (status) {
      MjSectionStatus.complete => (CamColors.green, CamColors.green, CamColors.surface),
      MjSectionStatus.hasErrors => (CamColors.surface, CamColors.error, CamColors.error),
      _ => (CamColors.surface, CamColors.border, CamColors.textMuted),
    };
    final marker = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          shape: BoxShape.circle, color: fill, border: Border.all(color: ring, width: 2)),
      child: Text('$i',
          style: CamType.style(size: CamType.size2xs, weight: FontWeight.w600, color: ink)),
    );
    final edit = Semantics(
      label: t.editSectionAria(name),
      button: true,
      excludeSemantics: true,
      child: link(t.edit, () => _selectSection(i), key: ValueKey('mj-review-edit-$i')),
    );
    final nameText = Text(name,
        style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w600));
    return Container(
      key: ValueKey('mj-review-row-$i'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: CamSpace.s3),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: Row(children: [
        marker,
        const SizedBox(width: CamSpace.s3),
        Expanded(
          child: phone
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [nameText, statusText],
                )
              : nameText,
        ),
        if (!phone) ...[const SizedBox(width: CamSpace.s3), statusText],
        const SizedBox(width: CamSpace.s3),
        edit,
      ]),
    );
  }
}
