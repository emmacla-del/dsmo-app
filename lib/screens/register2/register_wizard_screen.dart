// lib/screens/register2/register_wizard_screen.dart
// ══════════════════════════════════════════════════════════════
// « Inscrire une organisation », ported from react-web app/register/page.tsx
// (design/homepage-redesign). Under the CAMLEAP masthead: the page's one
// title and « Sommaire · Étape n sur 6 » (the step list and the progress in
// a sheet below 1024px, a left panel from 1024px), then the step in hand and,
// at its end, « ← Revenir à … » and « Continuer vers … → ».
//
// Moving on follows React: Continuer names what is missing under each
// field (« Renseignez ce champ. », « Choisissez une réponse. ») and focuses
// the first; a format problem (email, phone, password) opens the
// « Il y a un problème » notice; a step not yet reached says
// « Terminez cette étape pour accéder à la suivante. ».
//
// This round: the frame and steps 1–2 (Type d'organisation, Répondant).
// Steps 3–6 come next; until then they show their headers only.
// ══════════════════════════════════════════════════════════════

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../ui/cam/cam_auth_widgets.dart' show CamTextLink;
import '../../ui/cam/cam_masthead.dart';
import '../../ui/cam/cam_tokens.dart';
import 'register_data.dart';
import 'register_rules.dart';
import 'register_summary.dart';
import 'register_text.dart';
import 'register_widgets.dart';

const _entityTypeOptions = [
  ('enterprise', 'entityOptionEnterprise'),
  ('cooperative', 'entityOptionCooperative'),
  ('ong', 'entityOptionOng'),
  ('administration', 'entityOptionAdministration'),
  ('ctd', 'entityOptionCtd'),
  ('projectProgram', 'entityOptionProjectProgram'),
  ('vocationalTraining', 'entityOptionVocationalTraining'),
];

const _stepLabelKeys = {
  'entityType': 'stepEntityType',
  'respondent': 'stepRespondent',
  'entityInfo': 'stepEntityInfo',
  'location': 'stepLocation',
  'security': 'stepSecurity',
  'review': 'stepReview',
};

/// Choice fields, named « Choisissez une réponse. » when missing.
const _choiceIds = {'reg-entity-type', 'reg-function', 'reg-region', 'reg-department', 'reg-subdivision', 'reg-area'};

class RegisterWizardScreen extends ConsumerStatefulWidget {
  /// Where the wordmark, « Se connecter » and the forgotten-password link go.
  final void Function(String route) onNavigate;
  const RegisterWizardScreen({super.key, required this.onNavigate});

  @override
  ConsumerState<RegisterWizardScreen> createState() => _RegisterWizardScreenState();
}

class _RegisterWizardScreenState extends ConsumerState<RegisterWizardScreen> {
  int _reached = 0;
  int _current = 0;

  String? _entityType;
  RegRespondent _respondent = const RegRespondent();
  bool? _emailAvailable;
  bool _emailCheckFailed = false;
  Map<String, String> _entityData = {};
  RegNames _names = const RegNames();
  String _regionId = '', _departmentId = '', _subdivisionId = '', _area = '';
  final String _password = '', _confirmPassword = '';

  // Errors shown under fields, and the format notice.
  Set<String> _flagged = {};
  final Set<String> _left = {};
  String? _formatFlagId;
  int? _draftNoticeIndex;
  String? _snackbar;

  final _scroll = ScrollController();
  final Map<String, TextEditingController> _ctl = {};
  final Map<String, FocusNode> _focus = {};
  Timer? _emailTimer;
  Timer? _saveTimer;

  RegisterText get _t => RegisterText(Localizations.localeOf(context).languageCode == 'en');
  bool get _en => Localizations.localeOf(context).languageCode == 'en';

  TextEditingController _c(String id, String initial) =>
      _ctl.putIfAbsent(id, () => TextEditingController(text: initial));
  FocusNode _f(String id) => _focus.putIfAbsent(id, () {
        final node = FocusNode();
        node.addListener(() {
          if (!node.hasFocus && mounted) setState(() => _left.add(id));
        });
        return node;
      });

  RegForm get _form => RegForm(
        entityType: _entityType,
        respondent: _respondent,
        emailAvailable: _emailAvailable,
        entityData: _entityData,
        regionId: _regionId,
        departmentId: _departmentId,
        subdivisionId: _subdivisionId,
        area: _area,
        password: _password,
        confirmPassword: _confirmPassword,
      );

  String get _step => kRegistrationSteps[_current];
  int get _last => kRegistrationSteps.length - 1;

  @override
  void initState() {
    super.initState();
    _restoreDraft();
  }

  @override
  void dispose() {
    _emailTimer?.cancel();
    _saveTimer?.cancel();
    _scroll.dispose();
    for (final c in _ctl.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  // ── Draft ──

  Future<void> _restoreDraft() async {
    final d = await loadStoredDraft();
    if (d == null || !mounted) return;
    setState(() {
      _entityType = d.form.entityType;
      _respondent = d.form.respondent;
      _entityData = Map.of(d.form.entityData);
      _regionId = d.form.regionId;
      _departmentId = d.form.departmentId;
      _subdivisionId = d.form.subdivisionId;
      _area = d.form.area;
      _names = d.names;
      _reached = restoredReached(d.step, _form);
      _current = firstIncompleteWithin(_reached, (s) => isSectionComplete(s, _form));
      _draftNoticeIndex = _current;
      for (final e in _respondent.toJson().entries) {
        _ctl[_respondentId(e.key)]?.text = e.value;
      }
    });
    _checkEmailSoon();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), () {
      if (draftHasData(_form)) saveStoredDraft(RegisterDraft(_reached, _form, _names));
    });
  }

  Future<void> _clearDraft() async {
    final ok = await _confirm(
      _t.t('draftClearTitle'),
      _t.t('draftClearBody'),
      _t.t('draftClearCancel'),
      _t.t('draftClearConfirm'),
    );
    if (ok != true) return;
    await clearStoredDraft();
    if (!mounted) return;
    setState(() {
      _reached = 0;
      _current = 0;
      _entityType = null;
      _respondent = const RegRespondent();
      _emailAvailable = null;
      _entityData = {};
      _names = const RegNames();
      _regionId = _departmentId = _subdivisionId = _area = '';
      _draftNoticeIndex = null;
      _flagged = {};
      _left.clear();
      _formatFlagId = null;
      for (final c in _ctl.values) {
        c.clear();
      }
    });
    _scrollTop();
  }

  // ── Respondent and email availability ──

  static String _respondentId(String key) => switch (key) {
        'firstName' => 'reg-first-name',
        'lastName' => 'reg-last-name',
        'functionOther' => 'reg-function-other',
        'email' => 'reg-email',
        'phone1' => 'reg-phone1',
        'phone2' => 'reg-phone2',
        _ => 'reg-$key',
      };

  void _setRespondent(RegRespondent next) {
    final emailChanged = next.email != _respondent.email;
    setState(() {
      _respondent = next;
      _flagged = _flagged.where((id) => !_filledNow(id)).toSet();
    });
    if (emailChanged) _checkEmailSoon();
    _scheduleSave();
  }

  bool _filledNow(String id) => requiredFieldsFor(_step, _form, _t.t, (f) => f.label.of(_en))
      .any((r) => r.id == id && r.filled);

  void _checkEmailSoon() {
    _emailTimer?.cancel();
    _emailTimer = Timer(const Duration(milliseconds: 400), () async {
      final email = _respondent.email.trim();
      setState(() => _emailCheckFailed = false);
      if (!isPlausibleEmail(email)) {
        setState(() => _emailAvailable = null);
        return;
      }
      try {
        final r = await ref
            .read(apiClientProvider)
            .get('/auth/check-email', queryParameters: {'email': email});
        final data = r.data;
        final available = data is Map && data['available'] is Map && data['available']['available'] == true;
        if (mounted && _respondent.email.trim() == email) setState(() => _emailAvailable = available);
      } catch (_) {
        if (mounted) {
          setState(() {
            _emailAvailable = null;
            _emailCheckFailed = true;
          });
        }
      }
    });
  }

  // ── Type of organisation ──

  Future<void> _requestEntityType(String next) async {
    if (next == _entityType) return;
    final answered = _entityData.values.any((v) => v.trim().isNotEmpty);
    if (!answered) {
      _applyEntityType(next, false);
      return;
    }
    final ok = await _confirm(
      _t.t('entityChangeTitle'),
      _t.t('entityChangeBody'),
      _t.t('entityChangeCancel'),
      _t.t('entityChangeConfirm'),
    );
    if (ok == true) _applyEntityType(next, true);
  }

  void _applyEntityType(String next, bool clear) {
    setState(() {
      if (clear) {
        _entityData = {};
        final info = kRegistrationSteps.indexOf('entityInfo');
        _reached = _reached > info ? _reached : info;
        _current = info;
        _snackbar = _t.t('entityChangeSnackbar', {'step': _t.t('stepEntityInfo')});
      } else {
        _entityData = pruneEntityDataForType(_entityData, next);
      }
      _entityType = next;
      // A function the new type does not offer is cleared.
      final fn = _respondent.function;
      final fits = fn.isEmpty ||
          fn == kRespondentFunctionOther ||
          respondentFunctionOptions(next).any((o) => o.value == fn);
      if (!fits) {
        _respondent = _respondent.copyWith(function: '', functionOther: '');
      }
      _flagged = _flagged.where((id) => id != 'reg-entity-type').toSet();
    });
    _scheduleSave();
  }

  // ── Moving between steps (goToSection / advanceFrom / tryContinue) ──

  String _stepName(int i) => _t.t(_stepLabelKeys[kRegistrationSteps[i]]!);

  void _clearFlags() {
    _flagged = {};
    _formatFlagId = null;
    _left.clear();
  }

  void _scrollTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _goTo(int index) {
    if (index > _reached) {
      if (!_promptMissing()) setState(() => _snackbar = _t.t('lockedStepNotice'));
      return;
    }
    setState(() {
      _clearFlags();
      _current = index;
    });
    _scrollTop();
  }

  void _advance() {
    setState(() {
      _clearFlags();
      final next = _current + 1 > _last ? _last : _current + 1;
      if (next > _reached) _reached = next;
      _current = next;
    });
    _scheduleSave();
    _scrollTop();
  }

  bool _promptMissing() {
    final missing = missingFieldsToReport(_step, _form, _t.t, (f) => entityFieldLabel(f, _entityData).of(_en));
    if (missing.isEmpty) return false;
    setState(() => _flagged = missing.map((m) => m.id).toSet());
    _focus[missing.first.id]?.requestFocus();
    return true;
  }

  /// The step's first format problem (react-web formatFailure).
  (String message, String focusId)? _formatFailure() {
    switch (_step) {
      case 'respondent':
        if (_emailAvailable == false) return (_t.t('errorEmailInUse'), 'reg-email');
        if (_respondent.email.trim().isNotEmpty && !isPlausibleEmail(_respondent.email)) {
          return (_t.t('errorEmailFormat'), 'reg-email');
        }
        for (final (id, v) in [('reg-phone1', _respondent.phone1), ('reg-phone2', _respondent.phone2)]) {
          if (v.trim().isNotEmpty && !isValidCameroonPhone(v)) return (_t.t('errorPhoneFormat'), id);
        }
        return null;
    }
    return null;
  }

  void _tryContinue() {
    if (_promptMissing()) return;
    final failure = _formatFailure();
    if (failure != null && !isSectionComplete(_step, _form)) {
      setState(() => _formatFlagId = failure.$2);
      _focus[failure.$2]?.requestFocus();
      return;
    }
    if (_current == _reached) {
      _advance();
    } else {
      _goTo(_current + 1);
    }
  }

  // ── Errors under fields (fieldError) ──

  String? _fieldFormatError(String id) {
    if (id == 'reg-email') {
      final e = _respondent.email.trim();
      return e.isNotEmpty && !isPlausibleEmail(e) ? _t.t('errorEmailFormat') : null;
    }
    final phone = id == 'reg-phone1'
        ? _respondent.phone1
        : id == 'reg-phone2'
            ? _respondent.phone2
            : null;
    if (phone == null || phone.trim().isEmpty) return null;
    return isValidCameroonPhone(phone) ? null : _t.t('errorPhoneFormat');
  }

  String? _fieldError(String id) {
    if (_flagged.contains(id)) {
      return _t.t(_choiceIds.contains(id) ? 'missingChoiceError' : 'missingEntryError');
    }
    return _left.contains(id) ? _fieldFormatError(id) : null;
  }

  bool _invalid(String id) => _fieldError(id) != null || _formatFlagId == id;

  // ── Dialogs ──

  Future<bool?> _confirm(String title, String body, String cancel, String confirm) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title, style: CamType.style(size: 18, weight: FontWeight.w700)),
          content: Text(body, style: CamType.style(size: CamType.sizeSm, height: CamType.lineCopy)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: CamColors.green),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirm),
            ),
          ],
        ),
      );

  void _openSteps(Widget list) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CamColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.82),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              CamSpace.s4, CamSpace.s5, CamSpace.s4, CamSpace.s5 + MediaQuery.paddingOf(ctx).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(_t.rail('title'),
                      style: CamType.style(size: CamType.sizeLg, weight: FontWeight.w700)),
                ),
                CamTextLink(
                  label: _t.t('stepsSheetClose'),
                  onTap: () => Navigator.pop(ctx),
                  style: CamType.style(size: CamType.sizeSm, weight: FontWeight.w600, color: CamColors.green),
                ),
              ]),
              const SizedBox(height: CamSpace.s4),
              list,
            ],
          ),
        ),
      ),
    );
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1024;
    final phone = width <= 640;
    final form = _form;
    final completed = [for (final s in kRegistrationSteps) isSectionComplete(s, form)];
    final done = completed.where((c) => c).length;

    void openHelp() => launchUrl(Uri.parse('https://wa.me/237651965905'), mode: LaunchMode.externalApplication);
    final help = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('${t.t('helpPrefix')} ', style: CamType.style(size: CamType.sizeSm, color: CamColors.textMuted)),
        Semantics(
          link: true,
          label: t.t('helpLinkAria'),
          excludeSemantics: true,
          child: InkWell(
            onTap: openHelp,
            // loginPage.needHelpText.
            child: Text(_en ? 'Need help?' : "Besoin d'aide ?",
                style: CamType.style(
                    size: CamType.sizeSm,
                    weight: FontWeight.w700,
                    color: CamColors.green,
                    decoration: TextDecoration.underline)),
          ),
        ),
      ],
    );

    Widget stepList(VoidCallback? afterSelect) => RegStepList(
          progressLabel: t.t('progressLabel'),
          progressCount: t.t('progressCount', {'done': done, 'total': kRegistrationSteps.length}),
          progress: done / kRegistrationSteps.length,
          foot: help,
          steps: [
            for (var i = 0; i < kRegistrationSteps.length; i++)
              () {
                final st = railItemState(i, _current, _reached, completed);
                final summary = st == 'done'
                    ? sectionSummary(summaryRows(kRegistrationSteps[i], form, _names, t.t, _en))
                    : null;
                return RegRailStep(
                  i + 1,
                  _stepName(i),
                  st == 'revealed' ? 'inProgress' : st,
                  t.t(switch (st) {
                    'done' => 'railStateDone',
                    'current' || 'currentComplete' => 'railStateCurrent',
                    'revealed' => 'railStateInProgress',
                    _ => 'railStateLocked',
                  }),
                  summary,
                  () {
                    afterSelect?.call();
                    _goTo(i);
                  },
                );
              }(),
          ],
        );

    final title = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: CamSpace.s4,
      runSpacing: CamSpace.s2,
      children: [
        Semantics(
          header: true,
          child: Text(t.t('formTitle'),
              style: CamType.style(
                  size: 20, weight: FontWeight.w700, height: CamType.lineTitle, color: CamColors.official)),
        ),
        if (!wide)
          OutlinedButton(
            onPressed: () => _openSteps(stepList(() => Navigator.pop(context))),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              side: const BorderSide(color: CamColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CamSpace.radiusControl)),
              foregroundColor: CamColors.text,
            ),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${t.rail('title')}  ', style: const TextStyle(fontWeight: FontWeight.w600)),
              TextSpan(
                  text: t.t('stepIndicator', {'current': _current + 1, 'total': kRegistrationSteps.length}),
                  style: const TextStyle(color: CamColors.textMuted)),
            ]), style: CamType.style(size: CamType.sizeBase)),
          ),
      ],
    );

    final frame = Container(
      width: double.infinity,
      padding: phone
          ? const EdgeInsets.only(top: CamSpace.s2)
          : EdgeInsets.all(width >= 1200 ? 40 : CamSpace.s6),
      decoration: phone
          ? null
          : BoxDecoration(
              color: CamColors.surface,
              border: Border.all(color: CamColors.border),
              borderRadius: BorderRadius.circular(CamSpace.radiusControl),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_snackbar != null)
            Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s4),
              child: Semantics(
                liveRegion: true,
                child: Text(_snackbar!, style: CamType.style(size: CamType.sizeSm, color: CamColors.slate600)),
              ),
            ),
          if (_draftNoticeIndex == _current) _draftNotice(),
          if (_formatFlagId != null) _formatNotice(),
          _section(),
          _dock(),
        ],
      ),
    );

    final body = Padding(
      padding: EdgeInsets.fromLTRB(
          phone ? CamSpace.s4 : CamSpace.s5, CamSpace.s5, phone ? CamSpace.s4 : CamSpace.s5, CamSpace.s4),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 1180 : 796),
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: 300,
                    child: Container(
                      padding: const EdgeInsets.all(CamSpace.s5),
                      decoration: BoxDecoration(
                        color: CamColors.surface,
                        border: Border.all(color: CamColors.border),
                        borderRadius: BorderRadius.circular(CamSpace.radiusControl),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        title,
                        const SizedBox(height: CamSpace.s5),
                        stepList(null),
                      ]),
                    ),
                  ),
                  const SizedBox(width: CamSpace.s5),
                  Expanded(child: frame),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  title,
                  const SizedBox(height: CamSpace.s4),
                  frame,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(CamSpace.s4, CamSpace.s5, CamSpace.s4, CamSpace.s2),
                    child: Center(child: help),
                  ),
                ]),
        ),
      ),
    );

    return PopScope(
      canPop: !draftHasData(form),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirm(t.t('leaveTitle'), t.t('leaveBody'), t.t('leaveCancel'), t.t('leaveConfirm'));
        if (ok == true) widget.onNavigate('/login');
      },
      child: Scaffold(
        backgroundColor: phone ? CamColors.surface : CamColors.bg,
        body: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(child: AppMasthead(onHomeTap: () => _leave('/login'))),
            SliverToBoxAdapter(child: body),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(CamSpace.s4),
                    child: Text(CamFrameText.of(context).endorsement,
                        style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Leaving with answers entered asks first (react-web guardLeave).
  Future<void> _leave(String route) async {
    if (!draftHasData(_form)) {
      widget.onNavigate(route);
      return;
    }
    final t = _t;
    final ok = await _confirm(t.t('leaveTitle'), t.t('leaveBody'), t.t('leaveCancel'), t.t('leaveConfirm'));
    if (ok == true) widget.onNavigate(route);
  }

  Widget _draftNotice() => Container(
        margin: const EdgeInsets.only(bottom: CamSpace.s5),
        padding: const EdgeInsets.symmetric(vertical: CamSpace.s2, horizontal: CamSpace.s3),
        decoration: const BoxDecoration(
          color: CamColors.surfaceSubtle,
          border: Border(left: BorderSide(color: CamColors.green, width: 3)),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: CamSpace.s3,
          runSpacing: CamSpace.s1,
          children: [
            const Icon(Icons.check, size: 18, color: CamColors.green),
            Text(_t.t('draftRestoredDetail'), style: CamType.style(size: CamType.sizeSm, height: CamType.lineCopy)),
            CamTextLink(
              label: _t.t('draftClearButton'),
              onTap: _clearDraft,
              style: CamType.style(
                  size: CamType.sizeSm,
                  weight: FontWeight.w500,
                  color: CamColors.green,
                  decoration: TextDecoration.underline),
            ),
          ],
        ),
      );

  Widget _formatNotice() {
    final failure = _formatFailure();
    if (failure == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: CamSpace.s4),
        padding: const EdgeInsets.symmetric(vertical: CamSpace.s3, horizontal: CamSpace.s4),
        decoration: BoxDecoration(
          border: Border.all(color: CamColors.error, width: 2),
          borderRadius: BorderRadius.circular(CamSpace.radiusControl),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_t.t('errorSummaryTitle'),
              style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w700)),
          const SizedBox(height: CamSpace.s2),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('•  ', style: CamType.style(size: CamType.sizeSm, color: CamColors.error)),
            Expanded(
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                InkWell(
                  onTap: () => _focus[failure.$2]?.requestFocus(),
                  child: Text(failure.$1,
                      style: CamType.style(
                          size: CamType.sizeSm,
                          color: CamColors.error,
                          decoration: TextDecoration.underline)),
                ),
                if (failure.$2 == 'reg-email' && _emailAvailable == false) ..._emailInUseActions(),
              ]),
            ),
          ]),
        ]),
      ),
    );
  }

  List<Widget> _emailInUseActions() {
    final style = CamType.style(
        size: CamType.size3xs, weight: FontWeight.w600, decoration: TextDecoration.underline);
    return [
      InkWell(onTap: () => _leave('/login'), child: Text(_t.t('emailInUseSignIn'), style: style)),
      Text('·', style: style.copyWith(decoration: TextDecoration.none)),
      InkWell(onTap: () => _leave('/forgot-password'), child: Text(_t.t('emailInUseReset'), style: style)),
    ];
  }

  Widget _dock() {
    final t = _t;
    final narrow = MediaQuery.sizeOf(context).width < 620 + 32;
    final back = _current > 0
        ? OutlinedButton(
            onPressed: () => _goTo(_current - 1),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 50),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              side: const BorderSide(color: CamColors.slate300, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
              foregroundColor: CamColors.official,
            ),
            child: Text('← ${t.t('backToStep', {'step': _stepName(_current - 1)})}',
                style: CamType.style(size: 16, color: CamColors.official)),
          )
        : null;
    final forward = _current < _last
        ? FilledButton(
            onPressed: _tryContinue,
            style: FilledButton.styleFrom(
              minimumSize: const Size(264, 50),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              backgroundColor: CamColors.green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
            child: Text('${t.t('continueToStep', {'step': _stepName(_current + 1)})} →',
                style: CamType.style(size: 16, weight: FontWeight.w700, color: CamColors.surface)),
          )
        : null;
    return Container(
      margin: EdgeInsets.only(top: MediaQuery.sizeOf(context).width <= 640 ? CamSpace.s6 : CamSpace.s7),
      padding: EdgeInsets.only(top: narrow ? CamSpace.s5 : 28),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (forward != null) forward,
              if (forward != null && back != null) const SizedBox(height: CamSpace.s3),
              if (back != null) back,
            ])
          : Row(children: [
              if (back != null) back,
              const Spacer(),
              if (forward != null) forward,
            ]),
    );
  }

  // ── The sections ──

  Widget _section() {
    final t = _t;
    final step = _step;
    final eyebrow = t.t('stepIndicator', {'current': _current + 1, 'total': kRegistrationSteps.length});
    switch (step) {
      case 'entityType':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RegStepHeader(eyebrow: eyebrow, title: t.t('stepEntityType'), subtitle: t.t('entityTypeSubtitle')),
          Focus(
            focusNode: _f('reg-entity-type'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (type, key) in _entityTypeOptions) ...[
                RegChoiceRow(
                  label: t.t(key),
                  selected: _entityType == type,
                  invalid: _flagged.contains('reg-entity-type'),
                  onTap: () => _requestEntityType(type),
                ),
                const SizedBox(height: CamSpace.s2),
              ],
            ]),
          ),
          if (_fieldError('reg-entity-type') != null)
            Text(_fieldError('reg-entity-type')!,
                style: CamType.style(size: 13, weight: FontWeight.w600, color: CamColors.error)),
        ]);
      case 'respondent':
        return _respondentSection(eyebrow);
      default:
        return RegStepHeader(eyebrow: eyebrow, title: t.t(_stepLabelKeys[step]!));
    }
  }

  Widget _respondentSection(String eyebrow) {
    final t = _t;
    final r = _respondent;
    final two = MediaQuery.sizeOf(context).width >= 570 + 32 + 2 * CamSpace.s6;

    Widget text(String id, String key, String Function(RegRespondent) get,
            RegRespondent Function(String) set,
            {String? hint, String? optional, bool phone = false, TextInputType? keyboard, List<String>? hints, List<Widget> below = const []}) =>
        RegFieldRow(
          label: t.t(key),
          optionalLabel: optional,
          hint: hint,
          error: _fieldError(id),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RegTextInput(
              controller: _c(id, get(r)),
              focusNode: _f(id),
              invalid: _invalid(id),
              phone: phone,
              placeholder: phone ? t.t('phonePlaceholder') : null,
              keyboardType: keyboard,
              autofillHints: hints,
              onChanged: (v) => _setRespondent(set(v)),
            ),
            ...below,
          ]),
        );

    final functionOptions = respondentFunctionOptions(_entityType);
    final emailStatus = <Widget>[
      if (_emailAvailable == false)
        RegFieldStatus(t.t('emailUnavailable'), color: CamColors.error, actions: _emailInUseActions()),
      if (_emailAvailable == true) RegFieldStatus('✓ ${t.t('emailAvailable')}', color: CamColors.green),
      if (_emailCheckFailed) RegFieldStatus(t.t('emailCheckFailed'), color: const Color(0xFF92400E)),
    ];

    final first = text('reg-first-name', 'firstNameLabel', (r) => r.firstName,
        (v) => _respondent.copyWith(firstName: v), hints: [AutofillHints.givenName]);
    final last = text('reg-last-name', 'lastNameLabel', (r) => r.lastName,
        (v) => _respondent.copyWith(lastName: v), hints: [AutofillHints.familyName]);
    final phone1 = text('reg-phone1', 'phone1Label', (r) => r.phone1, (v) => _respondent.copyWith(phone1: v),
        hint: t.t('phoneHint'), phone: true);
    final phone2 = text('reg-phone2', 'phone2Label', (r) => r.phone2, (v) => _respondent.copyWith(phone2: v),
        optional: t.t('optionalLabel'), phone: true);

    Widget pair(Widget a, Widget b) => two
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            const SizedBox(width: 24),
            Expanded(child: b),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 28), b]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RegStepHeader(eyebrow: eyebrow, title: t.t('stepRespondent'), subtitle: t.t('respondentSubtitle')),
      pair(first, last),
      const SizedBox(height: 28),
      RegFieldRow(
        label: t.t('functionLabel'),
        error: _fieldError('reg-function'),
        child: Focus(
          focusNode: _f('reg-function'),
          child: RegSelect(
            value: r.function,
            placeholder: t.t('functionPlaceholder'),
            invalid: _invalid('reg-function'),
            options: [for (final o in functionOptions) (o.value, o.label(_en))],
            onChanged: (v) => _setRespondent(_respondent.copyWith(function: v)),
          ),
        ),
      ),
      if (r.function == kRespondentFunctionOther) ...[
        const SizedBox(height: 28),
        text('reg-function-other', 'functionOtherLabel', (r) => r.functionOther,
            (v) => _respondent.copyWith(functionOther: v)),
      ],
      const SizedBox(height: 28),
      text('reg-email', 'professionalEmailLabel', (r) => r.email, (v) => _respondent.copyWith(email: v),
          hint: t.t('emailHint'),
          keyboard: TextInputType.emailAddress,
          hints: [AutofillHints.email],
          below: emailStatus),
      const SizedBox(height: 28),
      pair(phone1, phone2),
    ]);
  }
}
