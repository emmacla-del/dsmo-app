// lib/screens/onefop/onefop_unified_form_screen_v4.dart
// ══════════════════════════════════════════════════════════════
// PIXEL-PERFECT UNIFIED FORM RENDERER  (v9.0 — refactored)
//
// Architecture: Controller + Widgets + Engine + Constants
//  - onefop_form_controller.dart  → all state & business logic
//  - onefop_form_widgets.dart     → all UI widgets
//  - onefop_table_engine.dart     → cell ID generation & recalc dispatch
//  - onefop_form_constants.dart   → enums, maps, helpers
//
// USAGE in other files:
//   import 'onefop_unified_form_screen_v4.dart' show OnefopUnifiedFormScreenV4;
//   import 'onefop_form_constants.dart' show EntityType;
// ══════════════════════════════════════════════════════════════

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

// ── Core schema imports ──────────────────────────────────────
import '../../core/i18n/l10n_ext.dart';
import '../../core/i18n/localized_text.dart';
import '../../core/focus/schema/field_schema.dart';
import '../../core/focus/schema/section_schema.dart';
import '../../core/focus/renderers/guided_table_entry.dart';
import '../../core/focus/renderers/onefop_layout_constants.dart';
import '../../core/focus/renderers/table_renderer.dart';
import '../../core/focus/utils/table_response_status.dart';
import '../../core/focus/renderers/onefop_section_renderer.dart';
import '../../core/focus/renderers/vt_routing.dart';
import '../../core/focus/renderers/vt_row_editor.dart';
import '../../core/focus/renderers/vt_table_defs.dart';

// ── App-wide widgets ─────────────────────────────────────────
import '../../data/api_client.dart';
import '../../services/draft_service.dart';
import '../../services/sync_queue_service.dart';
import '../../widgets/pdf_viewer_screen.dart';
import '../../widgets/drafts_drawer.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/sync_queue_provider.dart';
import '../../providers/auth_provider.dart';
import '../dashboards/company_workspace_dashboard.dart'
    show companyWorkspaceProvider;

// ── Screen-local modules ─────────────────────────────────────
import '../../providers/onefop_mode_provider.dart';
import 'employer_scope_quiz.dart';
import 'project_program_scope_quiz.dart';
import 'onefop_form_constants.dart';
import 'onefop_form_controller.dart';
import 'onefop_form_widgets.dart';
import 'onefop_section_units.dart';
import 'onefop_table_engine.dart';
import 'excel/onefop_excel_shell.dart';
import 'simple_mode_shell.dart';
import 'wizard/vt_wizard_shell.dart';
import 'modern_jobs/modern_jobs_shell.dart';
import 'wizard/vt_wizard_fields.dart' show vtWizardBuildField;
import 'widgets/sovereign_masthead.dart';
import 'widgets/gds_task_list.dart';

class OnefopUnifiedFormScreenV4 extends StatefulWidget {
  final EntityType entityType;
  final Map<String, dynamic> initialData;
  final String? establishmentId;
  final String? companyId;
  final String? quarterCode;
  // The active campaign's data-collection window — see
  // OnefopFormController.campaignPeriodStart/End for how S21Q01 consumes
  // these instead of a hard-coded date.
  final DateTime? campaignPeriodStart;
  final DateTime? campaignPeriodEnd;
  final void Function(Map<String, dynamic>) onSave;
  final VoidCallback? onCancel;
  final String? userId;
  final VoidCallback? onSubmitSuccess;
  final bool forceSimpleMode;

  /// True when the "is the submission period open" check that gated entry
  /// to this screen (home_screen.dart) had to fall back to a cached/stale
  /// result instead of a live one — surfaced so the user knows the real
  /// check happens server-side at submit, not now.
  final bool periodCheckedOffline;

  const OnefopUnifiedFormScreenV4({
    super.key,
    required this.entityType,
    required this.initialData,
    this.establishmentId,
    this.companyId,
    this.quarterCode,
    this.campaignPeriodStart,
    this.campaignPeriodEnd,
    required this.onSave,
    this.onCancel,
    this.userId,
    this.onSubmitSuccess,
    this.forceSimpleMode = false,
    this.periodCheckedOffline = false,
  });

  @override
  State<OnefopUnifiedFormScreenV4> createState() => _State();
}

// Entities whose Section 0 (Respondent) / Section 1 (identity) fields get
// VT Wizard's Figma-matched field widgets (vtWizardBuildField) instead of
// Simple Mode's default ones — see _buildField below. VT itself is excluded
// since it already has a full Wizard mode; administration/projectProgram
// are unimplemented placeholders. Scoped to entity type only (not e.g.
// section id) because vtWizardBuildField is entity-agnostic — the actual
// section gating happens via isSimple in _buildField.
const _kPolishedSimpleFieldEntities = {
  EntityType.enterprise,
  EntityType.cooperative,
  EntityType.ctd,
  EntityType.ong,
};

/// The controller of the most recently built form screen, so a test can
/// jump straight to any page (`goto`) without filling every required
/// field first. Test-only; never read from app code.
@visibleForTesting
OnefopFormController? debugLastOnefopFormController;

class _State extends State<OnefopUnifiedFormScreenV4> {
  late final OnefopFormController _ctrl;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  // Reset per section build; staggers each table field's reveal so a
  // heavy page (many big tables) doesn't build them all in one frame.
  int _tableStagger = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = OnefopFormController(
      entityType: widget.entityType,
      initialData: widget.initialData,
      establishmentId: widget.establishmentId,
      companyId: widget.companyId,
      quarterCode: widget.quarterCode,
      campaignPeriodStart: widget.campaignPeriodStart,
      campaignPeriodEnd: widget.campaignPeriodEnd,
      onSave: widget.onSave,
      onCancel: widget.onCancel,
      userId: widget.userId,
      onSubmitSuccess: widget.onSubmitSuccess,
    );
    debugLastOnefopFormController = _ctrl;
    _ctrl.initialize();
    _ctrl.addListener(_onControllerChange);
    if (_ctrl.resumedFromSavedPosition) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResumeToast());
    }
  }

  @override
  void dispose() {
    _ctrl.flushPendingSave();
    _ctrl.removeListener(_onControllerChange);
    _ctrl.dispose();
    super.dispose();
  }

  void _onControllerChange() {
    if (mounted) setState(() {});
  }

  /// The current quarter's draft comes from local storage first (instant,
  /// works offline). When online, other quarters' server-side drafts are
  /// merged in too, so the drawer doubles as cleanup for drafts left behind
  /// from earlier, now-closed submission rounds.
  Future<List<DraftSummary>> _fetchDraftSummaries() async {
    final result = <DraftSummary>[];
    final establishmentId = widget.establishmentId;
    final quarterCode = widget.quarterCode;

    if (establishmentId != null && quarterCode != null) {
      final local = await DraftService.loadDraft(
          establishmentId: establishmentId, quarterCode: quarterCode);
      if (local != null) {
        final updatedAt = await DraftService.getSavedAt(
                establishmentId: establishmentId, quarterCode: quarterCode) ??
            DateTime.now();
        result.add(DraftSummary(
          key: quarterCode,
          label: '$quarterCode · ${entityTypeString(widget.entityType)}',
          updatedAt: updatedAt,
        ));
      }
    }

    final hasLocalForCurrentQuarter = result.isNotEmpty;
    try {
      final serverDrafts = await ApiClient().getOnefopDrafts();
      for (final d in serverDrafts) {
        final code = d['quarterCode'] as String? ?? '';
        if (hasLocalForCurrentQuarter && code == quarterCode) continue;
        final entityType = d['entityType'] as String? ?? '';
        final updatedAt =
            DateTime.tryParse(d['lastSavedAt'] as String? ?? '') ??
                DateTime.now();
        result.add(DraftSummary(
          key: code,
          label: '$code · $entityType',
          updatedAt: updatedAt,
        ));
      }
    } catch (_) {
      // Offline — only the local entry (if any) is shown.
    }
    return result;
  }

  Future<void> _deleteDraft(String quarterCode) async {
    final establishmentId = widget.establishmentId;
    if (establishmentId != null) {
      await DraftService.clearDraft(
          establishmentId: establishmentId, quarterCode: quarterCode);
    }
    final api = ApiClient();
    try {
      await api.deleteOnefopDraft(quarterCode);
    } on ApiException catch (e) {
      // No connectivity — queue the delete so a stale draft doesn't linger
      // server-side forever; the local copy is already gone either way.
      if (e.statusCode == null) {
        await SyncQueueService(api).enqueue(
          method: 'delete',
          path: '/onefop/draft/$quarterCode',
          payload: const {},
          label: 'Suppression brouillon ONEFOP $quarterCode',
        );
      }
    } catch (_) {
      // Best-effort — the local copy is already gone.
    }
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final locale = context.loc;
    final title = 'ONEFOP — ${entityTypeTitle(widget.entityType).of(locale)}';
    final desktop = MediaQuery.of(context).size.width >= OL.pageWidth;

    if (_ctrl.loading) {
      return Scaffold(
        backgroundColor: kCanvas,
        appBar: OnefopAppBar(
          title: title,
          loading: true,
          saving: false,
          dirty: false,
          onCancel: widget.onCancel,
        ),
        body: const SkeletonScreen(),
      );
    }

    if (_ctrl.error != null || _ctrl.schema == null) {
      return Scaffold(
        backgroundColor: kCanvas,
        appBar: OnefopAppBar(
          title: title,
          loading: false,
          saving: false,
          dirty: false,
          onCancel: widget.onCancel,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 56, color: kDanger),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text('${context.l10n.errorLabel} : ${_ctrl.error}',
                    style: const TextStyle(color: kDanger, fontSize: 14),
                    textAlign: TextAlign.center),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _ctrl.initialize,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAccent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(kRadiusSm)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: Text(context.l10n.retry,
                    style: const TextStyle(color: Colors.white, fontSize: 14)),
              ),
            ],
          ),
        ),
      );
    }

    // Consumer rather than converting the whole State to ConsumerState —
    // this is the only spot that needs ref, to push the local draft to the
    // server as soon as connectivity returns (local writes always succeed
    // via _ctrl's autosave; this is just the best-effort sync half).
    return Consumer(
      builder: (context, ref, _) {
        ref.listen<bool>(isOnlineProvider, (previous, next) {
          if (previous == false && next == true) _ctrl.flushPendingSave();
        });
        final rawMode = widget.forceSimpleMode
            ? OnefopViewMode.simple
            : ref.watch(onefopModeProvider);
        // onefopModeProvider is device-global (see onefop_mode_provider.dart),
        // not entity-aware — Wizard can still be the persisted value here
        // after it was used on a VT entity, even though this entity doesn't
        // offer it. Coerce the *displayed* mode to this entity's available
        // modes (without writing back to the provider, so the persisted
        // preference is untouched for next time a VT entity is opened)
        // instead of threading the raw value straight into the title bar.
        final mode = _availableModes.contains(rawMode)
            ? rawMode
            : OnefopViewMode.spreadsheet;
        void onModeChanged(OnefopViewMode m) {
          if (!widget.forceSimpleMode) {
            ref.read(onefopModeProvider.notifier).setMode(m);
          }
        }
        // The Modern Jobs wizard (react-web ModernJobsWizard) carries its own
        // masthead, rail and bar, on a phone as on a wide screen. A phone has
        // no mode menu: there it is the questionnaire of the seven non-VT
        // entity types, as on the site (forceSimpleMode keeps the old one).
        final modernJobs = _isModernJobsWizard(mode) ||
            (!desktop &&
                !widget.forceSimpleMode &&
                widget.entityType != EntityType.vocationalTraining);

        // Both desktop modes now carry their own single title bar
        // (OnefopShellTitleBar — title, save status, mode switch, drafts,
        // dashboard — see OnefopExcelShell and SimpleModeShell), sitting
        // next to the Sidebar's own logo header, so the outer white app bar
        // here would just repeat that chrome one level up. Only mobile,
        // which has no bar of its own, keeps it.
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: kCanvas,
          drawer: _ctrl.schema != null
              ? Drawer(
                  width: 440,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: GdsTaskList(
                        ctrl: _ctrl,
                        sections: _ctrl.schema!.sections,
                        onSelectSection: (idx) {
                          Navigator.of(context).pop();
                          _ctrl.goto(idx);
                        },
                      ),
                    ),
                  ),
                )
              : null,
          endDrawer: DraftsDrawer(
            title: 'Brouillon / Draft',
            fetchDrafts: _fetchDraftSummaries,
            onSaveNow: () async => _ctrl.flushPendingSave(),
            onDelete: (draft) => _deleteDraft(draft.key),
          ),
          appBar: desktop || modernJobs
              ? null
              : OnefopAppBar(
                  title: title,
                  loading: false,
                  saving: _ctrl.saving,
                  dirty: _ctrl.dirty,
                  onCancel: widget.onCancel,
                  onOpenDrafts: () =>
                      _scaffoldKey.currentState?.openEndDrawer(),
                ),
          body: Column(
            children: [
              if (desktop && !modernJobs)
                SovereignMasthead(
                  metadata: widget.initialData,
                  entityTypeName: entityTypeString(widget.entityType),
                  establishmentName:
                      (widget.initialData['__meta_establishment_name'] ??
                              widget.initialData['name'] ??
                              widget.initialData['enterpriseName'] ??
                              widget.initialData['VT1_2'])
                          ?.toString(),
                  quarterCode: widget.quarterCode ??
                      widget.initialData['__meta_quarter_code'] as String?,
                ),
              if (widget.periodCheckedOffline) _offlinePeriodBanner(),
              Expanded(
                child: modernJobs
                    ? _modernJobsShell(mode, onModeChanged, desktop: desktop)
                    : desktop
                        ? _desktopLayout(mode, onModeChanged)
                        : _mobileLayout(),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Shown when the entry-point period check (home_screen.dart) had to
  /// fall back to a cached result instead of a live one.
  Widget _offlinePeriodBanner() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: kAccent.withValues(alpha: 0.08),
        child: Row(
          children: [
            const Icon(Icons.wifi_off, color: kAccent, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                const LocalizedText(
                  fr: 'Période vérifiée hors ligne — sera revalidée lors de l\'envoi.',
                  en: 'Period checked offline — will be re-verified on submit.',
                ).of(context.loc),
                style: const TextStyle(fontSize: 12.5, color: kAccent),
              ),
            ),
          ],
        ),
      );

  // ═══════════════════════════════════════════════════════════
  // LAYOUTS
  // ═══════════════════════════════════════════════════════════

  // The card-based Sidebar+CustomScrollView tree this replaced is now only
  // used on mobile (_mobileLayout below) — desktop renders either the
  // Excel/spreadsheet-style sheet (Spreadsheet Mode) or the guided
  // SimpleModeShell (Simple Mode), per the desktop-only mode toggle in the
  // app bar (see onefop_mode_provider.dart). Both this and mobile share
  // the same OnefopFormController, so autosave/validation/submit are
  // identical across all three; only the visual chrome differs. See
  // lib/screens/onefop/excel/ for the spreadsheet shell + row widgets.
  // Wizard mode (the Figma "MINEFOP Collect" redesign) is VT-only — every
  // other entity keeps exactly the same Simple/Spreadsheet choice it had
  // before this mode existed. Shared by build() (to coerce the raw,
  // device-global onefopModeProvider value before it's displayed) and
  // _desktopLayout (to build the dropdown's option list).
  // The seven other entity types offer the Modern Jobs wizard (react-web
  // ModernJobsWizard) under the same Wizard value — see _modernJobsShell.
  List<OnefopViewMode> get _availableModes => OnefopViewMode.values;

  bool _isModernJobsWizard(OnefopViewMode mode) =>
      mode == OnefopViewMode.wizard &&
      widget.entityType != EntityType.vocationalTraining;

  /// react-web's entityType names, which the wizard's wording keys on.
  String get _reactEntityType => switch (widget.entityType) {
        EntityType.enterprise => 'enterprise',
        EntityType.cooperative => 'cooperative',
        EntityType.ctd => 'ctd',
        EntityType.ong => 'ong',
        EntityType.administration => 'administration',
        EntityType.projectProgram => 'projectProgram',
        EntityType.vocationalTraining => 'vocationalTraining',
      };

  Widget _modernJobsShell(
      OnefopViewMode mode, void Function(OnefopViewMode) onModeChanged,
      {required bool desktop}) {
    final meta = widget.initialData;
    return ModernJobsShell(
      ctrl: _ctrl,
      entityTypeName: _reactEntityType,
      establishmentName: (meta['__meta_establishment_name'] ??
              meta['name'] ??
              meta['enterpriseName'] ??
              _ctrl.data['S1Q02'] ??
              _ctrl.data['S0Q01'])
          ?.toString(),
      establishmentId: (widget.establishmentId ?? meta['__meta_establishment_id'])?.toString(),
      quarterCode: widget.quarterCode ?? meta['__meta_quarter_code'] as String?,
      buildUnits: _unitsFor,
      buildField: _buildField,
      guidedHandleFor: _guidedHandle,
      quizApplies: _quizSlotPage() != null,
      quizComplete: () =>
          _isProjectProgram ? isPpQuizComplete(_ctrl) : isEmployerQuizComplete(_ctrl),
      buildQuiz: (onComplete, onBack) => _isProjectProgram
          ? ProjectProgramScopeQuiz(
              key: const ValueKey('project_program_scope_quiz'),
              ctrl: _ctrl,
              onComplete: onComplete,
              onBack: onBack,
            )
          : EmployerScopeQuiz(
              key: const ValueKey('employer_scope_quiz'),
              ctrl: _ctrl,
              onComplete: onComplete,
              onBack: onBack,
            ),
      onPreviewSubmit: _previewSubmit,
      onExit: widget.onCancel,
      onRetrySave: _ctrl.saveNow,
      // While the wizard is offered beside Simple and Tableur, the choice
      // stays reachable on a wide screen.
      modeSwitch: desktop && !widget.forceSimpleMode
          ? OnefopModeDropdown(
              mode: mode,
              onChanged: onModeChanged,
              availableModes: _availableModes,
            )
          : null,
    );
  }

  Widget _desktopLayout(
      OnefopViewMode mode, void Function(OnefopViewMode) onModeChanged) {
    final title =
        'ONEFOP — ${entityTypeTitle(widget.entityType).of(context.loc)}';
    final availableModes = _availableModes;
    if (mode == OnefopViewMode.wizard &&
        widget.entityType == EntityType.vocationalTraining) {
      return VtWizardShell(
        ctrl: _ctrl,
        entityType: widget.entityType,
        buildField: _buildField,
        onPreviewSubmit: _previewSubmit,
        title: title,
        dirty: _ctrl.dirty,
        saving: _ctrl.saving,
        saveFailed: _ctrl.saveFailed,
        lastSavedAt: _ctrl.lastSavedAt,
        onSaveNow: _ctrl.saveNow,
        onOpenDrafts: () => _scaffoldKey.currentState?.openEndDrawer(),
        onCancel: widget.onCancel,
        mode: mode,
        onModeChanged: onModeChanged,
        availableModes: availableModes,
      );
    }
    if (mode == OnefopViewMode.simple) {
      // The vertical section nav (Sidebar) is desktop-only chrome, shared
      // with OnefopExcelShell below rather than duplicated — mobile is the
      // only layout that should ever lack it. SimpleModeShell itself stays
      // sidebar-less (see its own doc comment) since Spreadsheet Mode wraps
      // it the same way, one level up, instead of owning it internally.
      return Column(
        children: [
          const SimpleModeGovernmentHeader(),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SimpleModeSidebar(ctrl: _ctrl, entityType: widget.entityType),
                Container(width: 1, color: kFigmaSimpleBorder),
                Expanded(
                  child: SimpleModeShell(
                    ctrl: _ctrl,
                    entityType: widget.entityType,
                    buildField: _buildField,
                    onPreviewSubmit: _previewSubmit,
                    title: title,
                    dirty: _ctrl.dirty,
                    saving: _ctrl.saving,
                    onSaveNow: _ctrl.saveNow,
                    onOpenDrafts: () =>
                        _scaffoldKey.currentState?.openEndDrawer(),
                    onCancel: widget.onCancel,
                    mode: mode,
                    onModeChanged: onModeChanged,
                    availableModes: availableModes,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return OnefopExcelShell(
      ctrl: _ctrl,
      entityType: widget.entityType,
      title: title,
      onPreviewSubmit: _previewSubmit,
      onOpenDrafts: () => _scaffoldKey.currentState?.openEndDrawer(),
      onCancel: widget.onCancel,
      mode: mode,
      onModeChanged: onModeChanged,
      availableModes: availableModes,
    );
  }

  /// Reopened from the first table (Précédent), as React's quiz step.
  bool _quizReopened = false;

  bool get _isProjectProgram => widget.entityType == EntityType.projectProgram;

  /// The page the preliminary quiz stands before: the first one after
  /// Section 1 (react-web preliminaryQuizSlot), or null when this form has
  /// no such quiz. Employer forms have the employer quiz, Projects /
  /// Programmes their own (react-web ProjectProgramScopeQuiz).
  int? _quizSlotPage() {
    if (!_isProjectProgram && !isEmployerQuizGoverned(_ctrl)) return null;
    for (var p = 0; p < _ctrl.pageCount; p++) {
      final id = _ctrl.primarySection(p)?.id ?? '';
      if (id != 'section0' && !id.startsWith('section1_')) return p;
    }
    return null;
  }

  /// The tables after the quiz stay closed until it is answered (React's
  /// gated quiz step).
  bool _showQuiz() {
    final slot = _quizSlotPage();
    if (slot == null || _ctrl.currentPage < slot) return false;
    return _quizReopened ||
        !(_isProjectProgram ? isPpQuizComplete(_ctrl) : isEmployerQuizComplete(_ctrl));
  }

  Widget _quizStage() {
    final slot = _quizSlotPage()!;
    void onComplete() {
      setState(() => _quizReopened = false);
      final sec = _ctrl.primarySection(_ctrl.currentPage);
      if (sec != null) _ctrl.setUnitCursor(sec.id, 0);
    }

    void onBack() {
      setState(() => _quizReopened = false);
      _ctrl.goto(slot - 1, focus: false);
      final prev = _ctrl.primarySection(slot - 1);
      if (prev != null) _ctrl.setUnitCursor(prev.id, 1 << 30);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          kOnefopMobilePagePadding, 20, kOnefopMobilePagePadding, 40),
      child: _isProjectProgram
          ? ProjectProgramScopeQuiz(
              key: const ValueKey('project_program_scope_quiz'),
              ctrl: _ctrl,
              onComplete: onComplete,
              onBack: onBack,
            )
          : EmployerScopeQuiz(
              key: const ValueKey('employer_scope_quiz'),
              ctrl: _ctrl,
              onComplete: onComplete,
              onBack: onBack,
            ),
    );
  }

  Widget _mobileLayout() {
    if (_showQuiz()) {
      return Column(children: [
        Container(
          decoration: const BoxDecoration(
            color: kSurface,
            border: Border(bottom: BorderSide(color: kBorder, width: 1)),
          ),
          child: MobileContextHeader(ctrl: _ctrl),
        ),
        Expanded(child: _quizStage()),
      ]);
    }
    return Column(children: [
      Container(
        decoration: const BoxDecoration(
          color: kSurface,
          border: Border(bottom: BorderSide(color: kBorder, width: 1)),
        ),
        child: MobileContextHeader(ctrl: _ctrl),
      ),
      Expanded(
        child: CustomScrollView(
          controller: _ctrl.mainScroll,
          slivers: [
            ..._sectionSlivers(),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    ]);
  }

  // ═══════════════════════════════════════════════════════════
  // SECTION SLIVERS
  // ═══════════════════════════════════════════════════════════

  // Non-blocking coherence hints (e.g. recruitments re-partitioned by
  // diploma not matching the permanent+temporary total) — see
  // onefop_coherence_checker.dart. Shown regardless of which section is
  // currently open since the mismatched tables are often a section apart.
  Widget _coherenceBanner() {
    final flags = _ctrl.coherenceFlags;
    return SliverToBoxAdapter(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kScrollChildWidth),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: kWarning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(kRadiusSm),
              border: Border.all(color: kWarning.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.rule_outlined, size: 16, color: kWarning),
                    const SizedBox(width: 8),
                    Text(
                      flags.length == 1
                          ? context.l10n.inconsistencyDetectedTitle
                          : context.l10n
                              .inconsistenciesDetectedTitle(flags.length),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: kWarning,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final flag in flags)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '• ${flag.message.of(context.loc)}',
                      style: const TextStyle(fontSize: 12, color: kInkSoft),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Mobile only: the desktop sidebar's "N missing" chip
  // (_SidebarPageItem) doesn't exist on mobile, so a user who fails to
  // advance would otherwise only see pass/fail on the stepper dot with
  // no indication of *what's* still missing. Mirrors the sidebar chip's
  // own data source (ctrl.missingLabels) so the two never disagree.
  Widget _validationBanner(SectionSchema sec) {
    final missing = _ctrl.missingLabels(sec, context.loc);
    return SliverToBoxAdapter(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kScrollChildWidth),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: kDangerSoft,
              borderRadius: BorderRadius.circular(kRadiusSm),
              border: Border.all(color: kDanger.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.error_outline, size: 16, color: kDanger),
                    const SizedBox(width: 8),
                    Text(
                      missing.length == 1
                          ? context.l10n.missingFieldTitle
                          : context.l10n.missingFieldsTitle(missing.length),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: kDanger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final label in missing)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('• $label',
                        style: const TextStyle(fontSize: 12, color: kInkSoft)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // One table/question-group at a time, mirroring the desktop excel
  // shell's ExcelSectionBody — see onefop_section_units.dart for the
  // shared unit model + advance/retreat/scroll-into-view logic.
  List<SectionUnit> _unitsFor(SectionSchema sec) {
    final locale = context.loc;
    final quizGoverned = _quizSlotPage() != null;
    return buildTableGroupUnits(
      _ctrl,
      sec,
      locale,
      entityType: widget.entityType,
      simpleFieldsBuilder: (fields, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final f in fields) ...[
            if (_ctrl.dividerLabel(f.id, locale) != null)
              OnefopDividerLabel(label: _ctrl.dividerLabel(f.id, locale)!),
            _buildField(f),
          ],
        ],
      ),
      mobile: true,
      skipTable: quizGoverned
          ? (f) =>
              f.paperCode != null &&
              TableResponseStatus.isClosed(
                  _ctrl.data[TableResponseStatus.fieldId(f.paperCode!)]?.toString())
          : null,
      hideStatusFields: quizGoverned,
    );
  }

  Widget _sectionUnitBody(SectionSchema sec) {
    final quizGoverned = _quizSlotPage() != null;
    final units = _unitsFor(sec);
    if (units.isEmpty) {
      // Every table of this section recorded as nothing to report by the
      // quiz: the section has nothing to show but its Précédent / Suivant.
      if (!quizGoverned) return const SizedBox.shrink();
      final isFormEnd = _ctrl.currentPage == _ctrl.pageCount - 1;
      return UnitNavRow(
        showBack: true,
        onBack: () => _ctrl.currentPage == _quizSlotPage()
            ? setState(() => _quizReopened = true)
            : retreatToPreviousSection(_ctrl),
        showNext: true,
        isSubmit: isFormEnd,
        nextEnabled: isFormEnd ? _ctrl.validateAllPages() : true,
        onNext: () =>
            isFormEnd ? _previewSubmit() : advanceToNextSection(_ctrl),
      );
    }

    final currentIdx =
        (_ctrl.unitCursor(sec.id) ?? currentUnitIndex(_ctrl, units))
            .clamp(0, units.length - 1);
    final unit = units[currentIdx];
    final isFirst = currentIdx == 0;
    final isLast = currentIdx == units.length - 1;
    // True end of the whole form — see UnitNavRow.isSubmit doc comment for
    // why this is the only place left to offer Submit on mobile now that
    // the page-level NavBar (which duplicated this same Précédent/Suivant
    // pair everywhere else) is gone.
    final isFormEnd = isLast && _ctrl.currentPage == _ctrl.pageCount - 1;

    _ctrl.setRevealedFieldIds(unit.fieldIds);
    _ctrl.setRevealBoundaryActions(
      forward: isFormEnd
          ? () => _previewSubmit()
          : isLast
              ? () => advanceToNextSection(_ctrl)
              : () => advanceToUnit(_ctrl, sec, units, currentIdx),
      backward: isFirst
          ? () => retreatToPreviousSection(_ctrl)
          : () => retreatToUnit(_ctrl, sec, units, currentIdx),
    );

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // VT gets VtSectionOutline — one integrated glyph+full-text row
          // per subsection — instead of OnefopSectionMap's separate
          // caption-then-chip-row, live-reported as a "floating isolated
          // code" once VT's own subsection data was complete; every other
          // entity keeps OnefopSectionMap exactly as before (see
          // simple_mode_shell.dart's identical branch for the same reason
          // on desktop Simple Mode).
          _ctrl.entityType == EntityType.vocationalTraining
              ? VtSectionOutline(
                  ctrl: _ctrl,
                  units: units,
                  currentIndex: currentIdx,
                  onJump: (i) => jumpToUnit(_ctrl, sec, units, i),
                )
              : OnefopSectionMap(
                  ctrl: _ctrl,
                  units: units,
                  currentIndex: currentIdx,
                  onJump: (i) => jumpToUnit(_ctrl, sec, units, i),
                  onJumpToLocation: (i) => jumpToLocation(_ctrl, sec, units, i),
                ),
          KeyedSubtree(
            key: _ctrl.keyForUnit(unit.key),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                UnitTransition(
                  child: KeyedSubtree(
                      key: ValueKey(unit.key), child: unit.content()),
                ),
                // showNext is unconditional now — this row is the only
                // Précédent/Suivant/Soumettre control left on mobile (the
                // page-level NavBar that used to duplicate it is gone), so
                // it has to keep rendering all the way through the very
                // last unit of the very last section instead of hiding
                // once this section's own units run out.
                // Mode Guidé (phone): Suivant / Précédent step through the
                // table's questions first, as React's GuidedReviewGate, and
                // Suivant stays available there — the table itself says
                // what is missing on the question shown.
                UnitNavRow(
                  showBack: !isFirst || _ctrl.currentPage > 0,
                  onBack: () {
                    if (_guidedHandle(unit)?.retreat() ?? false) return;
                    // Précédent from the first table goes back to the quiz.
                    if (isFirst && _ctrl.currentPage == _quizSlotPage()) {
                      setState(() => _quizReopened = true);
                      return;
                    }
                    isFirst
                        ? retreatToPreviousSection(_ctrl)
                        : retreatToUnit(_ctrl, sec, units, currentIdx);
                  },
                  showNext: true,
                  isSubmit: isFormEnd,
                  nextEnabled: _hasGuided(unit, context) ||
                      (isFormEnd
                          ? _ctrl.validateAllPages()
                          : unit.canAdvance(_ctrl)),
                  onNext: () {
                    if (_guidedHandle(unit)?.advance() ?? false) return;
                    isFormEnd
                        ? _previewSubmit()
                        : isLast
                            ? advanceToNextSection(_ctrl)
                            : advanceToUnit(_ctrl, sec, units, currentIdx);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The guided table shown in [unit], if any (Mode Guidé, phone).
  GuidedHandle? _guidedHandle(SectionUnit unit) {
    for (final id in unit.fieldIds) {
      final f = _ctrl.schema!.getField(id);
      if (f == null || f.type != 'table' || f.tableSpec == null) continue;
      final prefix = ((f.tableSpec!['prefix'] as String?) ?? f.id).toLowerCase();
      final h = GuidedRegistry.handles[prefix];
      if (h != null) return h;
    }
    return null;
  }

  bool _hasGuided(SectionUnit unit, BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    for (final id in unit.fieldIds) {
      final f = _ctrl.schema!.getField(id);
      if (f == null || f.type != 'table') continue;
      final status = f.paperCode != null
          ? _ctrl.data[TableResponseStatus.fieldId(f.paperCode!)]?.toString()
          : null;
      if (TableResponseStatus.isClosed(status)) continue;
      if (TableRenderer.isGuided(f, context.loc, width)) return true;
    }
    return false;
  }

  List<Widget> _sectionSlivers() {
    final idxs = _ctrl.sectionIndicesForPage(_ctrl.currentPage);
    if (idxs.isEmpty) return const <Widget>[];
    final sec = _ctrl.schema!.sections[idxs.first];
    debugPrint(
        'Page ${_ctrl.currentPage} → ${sec.id} → fields: ${sec.fieldIds.length} → visible: ${_ctrl.computeVisibleFieldIds().length}');
    final isSection1 = sec.id.startsWith('section1_');
    final showValidationBanner =
        _ctrl.advanceBlockedPage == _ctrl.currentPage &&
            !_ctrl.validatePage(_ctrl.currentPage);
    _tableStagger = 0;

    return [
      if (showValidationBanner) _validationBanner(sec),
      if (_ctrl.coherenceFlags.isNotEmpty) _coherenceBanner(),
      if (isSection1 && widget.establishmentId != null)
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kScrollChildWidth),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: kAccentSoft,
                  borderRadius: BorderRadius.circular(kRadiusSm),
                  border: Border.all(color: kAccent.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_outlined,
                        size: 16, color: kAccent),
                    const SizedBox(width: 8),
                    Text(
                      context.l10n
                          .establishmentIdInline(widget.establishmentId!),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kAccent,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const Spacer(),
                    Text(
                      entityTypeTitle(widget.entityType).of(context.loc),
                      style: TextStyle(
                        fontSize: 11,
                        color: kAccent.withValues(alpha: 0.75),
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.only(bottom: OL.sectionBodyPaddingH),
        sliver: SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: kScrollChildWidth),
              child: Container(
                decoration: BoxDecoration(
                  color: kSurface,
                  borderRadius: BorderRadius.circular(kRadiusMd),
                  border: Border.all(color: kBorder, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kOnefopMobilePagePadding,
                    vertical: 16,
                  ),
                  child: _sectionUnitBody(sec),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  // ═══════════════════════════════════════════════════════════
  // FIELD BUILDER
  // ═══════════════════════════════════════════════════════════

  Widget _buildField(FieldSchema f) {
    if (!_ctrl.isFieldVisible(f) || kHybridAstIds.contains(f.id)) {
      return const SizedBox.shrink();
    }
    final currentSectionId = _ctrl.primarySection(_ctrl.currentPage)?.id ?? '';
    final isSimple = _ctrl.isSimpleSection(currentSectionId);

    // questionText is always sourced from f.label (see the l10n-debt note on
    // FormSchemaCompiler.compile()), so a secondary subLabel is never shown —
    // matches prior behavior, where the two were always the same value.
    //
    // Only 'repeating_table' (ActivitiesTableFieldWidget) has no label of
    // its own — every other non-table type built below (RadioField,
    // SelectField, CheckboxGroupField, SimpleField's default case) already
    // renders its own OnefopFieldLabel(buildFieldLabel(...)) internally.
    // This used to read `f.type != 'table'`, so every one of those
    // self-labelling fields got a *second*, redundant OnefopQuestionHeader
    // stacked on top of its own label in any non-"simple" section (section0/
    // section1_* only) — live-reported: administration/enterprise rarely
    // exposed it (their non-section0/1 sections are almost entirely tables),
    // but VT's sections 2-9 are mostly individual Oui/Non and text
    // questions outside a table, so nearly every VT field outside section1
    // showed its own question twice.
    final Widget? qh = (f.type == 'repeating_table' && !isSimple)
        ? OnefopQuestionHeader(
            paperCode: f.paperCode,
            questionText: f.label?.of(context.loc),
          )
        : null;

    // Vocational Training's grid fields (Sections 4/5/8) use their own
    // tap-a-row-to-edit widget (see vt_row_editor.dart) instead of the
    // GridRenderSpec/TableSpecBuilder/ActivitiesTable machinery below —
    // intercepted here, before the type switch, since VT reuses both
    // 'table' and 'repeating_table' as its field.type depending on the
    // grid's shape (fixed vs. repeating rows), and neither of those
    // existing branches knows about VT's tableSpec templates.
    final vtTemplate = f.tableSpec?['template'] as String?;
    if (isVtTableTemplate(vtTemplate)) {
      Widget field = VtTableFieldWidget(ctrl: _ctrl, field: f);
      return HighlightBlock(
        key: _ctrl.blockKeys[f.id],
        fieldId: f.id,
        fm: _ctrl.fm,
        isTable: f.type == 'table',
        child: field,
      );
    }

    // §7.1.3 — five separate `checkbox`-typed AST fields (VT7_7..VT7_11),
    // one per stakeholder, each with no tableSpec (only 'table'/
    // 'repeating_table' fields carry one) — so the interception above
    // never sees them. Rendered instead as one consolidated 5-row
    // VtRowEditor anchored on VT7_7; the other four are visually folded
    // into that same widget and render nothing of their own here. See
    // vt713CommsInformedTableDef's doc comment for why this is a plain
    // Oui/Non per row rather than a channel checkbox.
    if (f.id == 'VT7_7') {
      return HighlightBlock(
        key: _ctrl.blockKeys[f.id],
        fieldId: f.id,
        fm: _ctrl.fm,
        isTable: false,
        child: VtRowEditor(ctrl: _ctrl, def: vt713CommsInformedTableDef),
      );
    }
    if (f.id == 'VT7_8' ||
        f.id == 'VT7_9' ||
        f.id == 'VT7_10' ||
        f.id == 'VT7_11') {
      return const SizedBox.shrink();
    }

    // Section 0/1 (isSimple) of Enterprise/Cooperative/CTD/ONG get VT
    // Wizard's Figma-matched field widgets instead of the defaults below —
    // those sections are flat (no tables), so this never competes with the
    // 'table'/'repeating_table' cases. See _kPolishedSimpleFieldEntities'
    // own doc comment for why this is scoped by entity type only.
    final wantsPolishedSimpleFields =
        isSimple && _kPolishedSimpleFieldEntities.contains(widget.entityType);

    Widget field;
    if (wantsPolishedSimpleFields) {
      // Manrope ships with the app (pubspec fonts, 2026-11-27): it used to
      // be fetched from Google at runtime here, which failed offline.
      field = vtWizardBuildField(_ctrl, f);
    } else {
      switch (f.type) {
        case 'radio':
          field = RadioField(ctrl: _ctrl, field: f);
          break;
        case 'select':
          field = SelectField(ctrl: _ctrl, field: f);
          break;
        case 'checkbox':
          field = CheckboxGroupField(ctrl: _ctrl, field: f);
          break;
        case 'table':
          final delay = Duration(milliseconds: 40 * _tableStagger);
          _tableStagger++;
          field = RepaintBoundary(
            child: DeferredReveal(
              delay: delay,
              placeholder: TableSkeleton(height: _estimateTableHeight(f)),
              builder: (_) => TableFieldWidget(ctrl: _ctrl, field: f),
            ),
          );
          break;
        case 'repeating_table':
          field = ActivitiesTableFieldWidget(ctrl: _ctrl, field: f);
          break;
        default:
          field = SimpleField(ctrl: _ctrl, field: f);
      }
    }

    final content = qh == null
        ? field
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [qh, field]);

    return HighlightBlock(
      key: _ctrl.blockKeys[f.id],
      fieldId: f.id,
      fm: _ctrl.fm,
      isTable: f.type == 'table',
      child: content,
    );
  }

  // Cheap (no widget construction) — just derives a rough row count from
  // the table's cell-id list so the placeholder is close enough in size
  // to avoid a big layout jump when the real table swaps in.
  double _estimateTableHeight(FieldSchema f) {
    final cellCount = TableCellEngine.cellIds(f).length;
    final approxRows = (cellCount / 3).ceil().clamp(1, 40);
    return 56 + approxRows * 40.0;
  }

  // ═══════════════════════════════════════════════════════════
  // REMOTE ACTIONS
  // ═══════════════════════════════════════════════════════════

  Future<void> _previewSubmit() async {
    if (!_ctrl.validateAllPages()) {
      _ctrl.touchAllRequired();
      final failPage = _ctrl.firstFailingPage;
      if (failPage != null) {
        // Set before goto() so the jump doesn't clear the flag — goto()
        // only clears it when landing somewhere other than the blocked
        // page, and here we're landing exactly on it.
        _ctrl.flagBlockedPage(failPage);
        _ctrl.goto(failPage);
      }
      _snack(context.l10n.fillRequiredFields);
      return;
    }

    final l10n = context.l10n;
    _showProgress(l10n.generatingPdfPreview);
    final result = await _ctrl.preview(l10n);

    if (!mounted) return;
    Navigator.of(context).pop();

    if (result.success) {
      final fn = result.fileName!;
      if (kIsWeb) {
        PdfCache.currentPdfBytes = result.bytes;
        PdfCache.currentPdfName = fn;
        Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PdfViewerScreen(
                pdfPath: fn,
                onConfirm: _submitForm,
              ),
            ));
      } else {
        final td = await getTemporaryDirectory();
        final ff = File('${td.path}/$fn');
        await ff.writeAsBytes(result.bytes!);
        if (!mounted) return;
        Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PdfViewerScreen(
                pdfPath: ff.path,
                onConfirm: _submitForm,
              ),
            ));
      }
    } else if (result.offline) {
      // The preview is rendered by the server, so with no connection the
      // respondent could never reach the send button — and so never the
      // outbox submit() already falls back to. Offer to send without it.
      _confirmOfflineSubmit();
    } else {
      _snack(result.error!);
    }
  }

  /// Offline, the form can still be sent: it waits in the phone's outbox
  /// (SyncQueueService) and goes out when the connection returns.
  Future<void> _confirmOfflineSubmit() async {
    final loc = context.loc;
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        icon: const Icon(Icons.cloud_off, color: kWarning, size: 32),
        title: Text(
          const LocalizedText(
            fr: 'Pas de connexion',
            en: 'No connection',
          ).of(loc),
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w700, color: kInk),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Text(
            const LocalizedText(
              fr: 'L\'aperçu PDF a besoin d\'Internet. Vous pouvez envoyer '
                  'le questionnaire maintenant : il reste sur ce téléphone et '
                  'part automatiquement dès le retour de la connexion.',
              en: 'The PDF preview needs the internet. You can send the '
                  'questionnaire now: it stays on this phone and goes out '
                  'automatically as soon as the connection returns.',
            ).of(loc),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: kInkSoft, height: 1.45),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actionsOverflowDirection: VerticalDirection.up,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(const LocalizedText(
              fr: 'Plus tard',
              en: 'Not now',
            ).of(loc)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: kAccent,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kRadiusSm)),
            ),
            child: Text(const LocalizedText(
              fr: 'Envoyer dès la reconnexion',
              en: 'Send when back online',
            ).of(loc)),
          ),
        ],
      ),
    );
    if (send == true && mounted) await _submitForm(fromViewer: false);
  }

  /// [fromViewer] is false when sent offline without a preview: there is
  /// then no PdfViewerScreen above the form to close first.
  Future<void> _submitForm({bool fromViewer = true}) async {
    final l10n = context.l10n;
    _showProgress(l10n.submittingInProgress);
    final result = await _ctrl.submit(l10n);

    if (!mounted) return;
    Navigator.of(context).pop(); // dismiss loading dialog

    if (result.success) {
      // OnefopFormController has no Riverpod ref of its own, so
      // post-submit state refreshes happen here instead.
      final container = ProviderScope.containerOf(context, listen: false);
      if (result.wasQueued) {
        // Queued offline — nothing changed server-side yet, so just
        // refresh the pending-sync banner's count.
        final count =
            await container.read(syncQueueServiceProvider).pendingCount();
        if (!mounted) return;
        container.read(pendingSubmissionCountProvider.notifier).state = count;
      } else {
        // The cached auth user (and the company dashboard's "ONEFOP
        // $year" stat tile, which reads onefopSubmissionStatus off of
        // it) otherwise stays stuck showing "Non soumis" until the next
        // login, since nothing else re-fetches /auth/me mid-session.
        await container.read(authProvider.notifier).refreshUser();
        if (!mounted) return;
        container.invalidate(companyWorkspaceProvider);
      }
      // Pop the PdfViewerScreen before showing the dialog — on Flutter Web,
      // HtmlElementView renders above the Flutter canvas so the iframe would
      // intercept all taps on the dialog if the viewer screen stays alive.
      if (fromViewer) Navigator.of(context).pop();
      _successDialog(wasQueued: result.wasQueued);
    } else {
      _snack(result.error!);
    }
  }

  // ═══════════════════════════════════════════════════════════
  // DIALOGS / SNACKS
  // ═══════════════════════════════════════════════════════════

  void _snack(String m, {Color color = kDanger}) {
    // Bilingual copy runs long — give it enough time to actually be read,
    // scaling past the default 4s for longer messages.
    final duration = Duration(seconds: m.length > 60 ? 6 : 4);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      // Bounded so an unexpectedly long/raw error string (e.g. an
      // unmapped exception) can never balloon into a screen-filling toast.
      content: Text(m,
          style: const TextStyle(fontSize: 14),
          maxLines: 4,
          overflow: TextOverflow.ellipsis),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kRadiusSm)),
      duration: duration,
      // Capped and centered instead of stretching edge-to-edge on wide
      // desktop viewports (SnackBar's default floating width) — a toast
      // this short reads better sized to its message than as a bar
      // spanning the whole screen. width and margin are mutually
      // exclusive on SnackBar, so this replaces the old fixed margin.
      width: (MediaQuery.sizeOf(context).width - 32).clamp(0.0, 480.0),
    ));
  }

  /// One-time toast for a resumed draft — tells the user where they left
  /// off last time instead of silently landing them there. Fired once
  /// from initState() (see _ctrl.resumedFromSavedPosition), not on every
  /// rebuild.
  void _showResumeToast() {
    if (!mounted) return;
    final locale = context.loc;
    final label = _ctrl.pageLabel(_ctrl.currentPage, locale);
    _snack(
      LocalizedText(
        fr: 'Vous avez repris là où vous vous étiez arrêté : $label',
        en: 'Resumed where you left off: $label',
      ).of(locale),
      color: kAccent,
    );
  }

  void _showProgress(String msg) => showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
          child: Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: kAccent),
                  const SizedBox(height: 16),
                  Text(msg, style: const TextStyle(fontSize: 14)),
                ],
              ),
            ),
          ),
        ),
      );

  void _successDialog({bool wasQueued = false}) {
    final accentColor = wasQueued ? kWarning : kSuccess;
    final icon = wasQueued ? Icons.cloud_off : Icons.check_circle;
    final l10n = context.l10n;
    final title = wasQueued
        ? l10n.connectionUnavailableTitle
        : l10n.submissionSuccessTitle;
    final subtitle =
        wasQueued ? l10n.queuedOfflineSubtitle : l10n.submissionSuccessSubtitle;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                builder: (context, value, child) => Transform.scale(
                  scale: value,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.1),
                        shape: BoxShape.circle),
                    child: Icon(icon, color: accentColor, size: 40),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: kInk)),
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: kInkSoft)),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(kRadiusSm)),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(l10n.doneButton,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
