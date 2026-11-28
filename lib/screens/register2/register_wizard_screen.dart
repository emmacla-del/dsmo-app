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
// All six steps, then Soumettre and the receipt. Not yet ported: React's
// on-device queue for a registration the server could not confirm (here a
// connection failure says so and keeps the answers on screen).
// ══════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../ui/cam/cam_auth_widgets.dart' show CamAuthMessageBox, CamPasswordToggle, CamTextLink;
import '../../ui/cam/cam_masthead.dart';
import '../../ui/cam/cam_tokens.dart';
import 'register_activity.dart';
import 'register_data.dart';
import 'register_reference.dart';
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

/// What the server answered (react-web `result`).
class _RegResult {
  final String? establishmentId;
  final String companyName;
  final bool active;
  final DateTime registeredAt;
  const _RegResult(this.establishmentId, this.companyName, this.active, this.registeredAt);
}

/// A v4 UUID: the registration's idempotency key (newClientRequestId).
String _newClientRequestId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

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
  String _password = '', _confirmPassword = '';
  bool _obscurePassword = true, _obscureConfirm = true;
  // A restored draft never holds the password: step 5 says so.
  bool _draftRestored = false;

  // The review and the submission.
  bool _certified = false, _certifyFlagged = false, _submitting = false, _idCopied = false;
  String? _submitError;
  Map<String, String> _serverFieldErrors = {};
  _RegResult? _result;

  // « Branche d'activité »: the bundled list until the API answers
  // (react-web register-reference.ts branchList).
  List<RegBranch> _branches = kSectorNomenclature;
  bool _branchesLoading = false, _branchesFailed = false;
  // The optional-fields disclosure: null follows the answers (open once one
  // is given), true/false is the respondent's own choice.
  bool? _optionalOpen;

  // The location cascade: the live answers by parent, the bundled lists
  // until then (register-reference.ts). Keys: 'regions', 'dep:<regionId>',
  // 'sub:<departmentId>'.
  List<RegPlace>? _liveRegions;
  final Map<String, List<RegPlace>> _liveDepartments = {}, _liveSubdivisions = {};
  final Set<String> _placesLoading = {}, _placesFailed = {};
  Timer? _snackbarTimer;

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
        subdivisionsStatus: _subdivisionsStatus,
        password: _password,
        confirmPassword: _confirmPassword,
      );

  String get _step => kRegistrationSteps[_current];
  int get _last => kRegistrationSteps.length - 1;

  @override
  void initState() {
    super.initState();
    _restoreDraft();
    _loadSectors();
    _loadPlaces('regions');
  }

  /// One level of the cascade, asked of the API once per parent.
  Future<void> _loadPlaces(String key) async {
    if (_placesLoading.contains(key)) return;
    setState(() {
      _placesLoading.add(key);
      _placesFailed.remove(key);
    });
    final api = ref.read(apiClientProvider);
    final parent = key.contains(':') ? key.substring(key.indexOf(':') + 1) : '';
    try {
      final raw = key == 'regions'
          ? await api.getRegions()
          : key.startsWith('dep:')
              ? await api.getDepartments(parent)
              : await api.getSubdivisions(parent);
      final list = [
        for (final m in raw.whereType<Map>()) RegPlace.fromJson(Map<String, dynamic>.from(m)),
      ].where((p) => p.id.isNotEmpty).toList();
      if (!mounted) return;
      setState(() {
        _placesLoading.remove(key);
        if (key == 'regions') {
          _liveRegions = list;
        } else if (key.startsWith('dep:')) {
          _liveDepartments[parent] = list;
        } else {
          _liveSubdivisions[parent] = list;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _placesLoading.remove(key);
        _placesFailed.add(key);
      });
    }
  }

  List<RegPlace> get _regions => _liveRegions ?? kRegionNomenclature;
  List<RegPlace> get _departments =>
      _regionId.isEmpty ? const [] : _liveDepartments[_regionId] ?? bundledDepartments(_regionId);
  List<RegPlace> get _subdivisions => _departmentId.isEmpty
      ? const []
      : _liveSubdivisions[_departmentId] ?? bundledSubdivisions(_departmentId);

  /// The arrondissement row's states (subdivisionsStatusOf): « empty » only
  /// when the live answer says this department has none.
  String get _subdivisionsStatus {
    if (_departmentId.isEmpty) return 'idle';
    final live = _liveSubdivisions[_departmentId];
    if (live != null) return live.isEmpty ? 'empty' : 'ready';
    if (bundledSubdivisions(_departmentId).isNotEmpty) return 'ready';
    if (_placesLoading.contains('sub:$_departmentId')) return 'loading';
    if (_placesFailed.contains('sub:$_departmentId')) return 'error';
    return 'empty';
  }

  void _showSnackbar(String message) {
    _snackbarTimer?.cancel();
    _snackbar = message;
    _snackbarTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _snackbar = null);
    });
  }

  Future<void> _loadSectors() async {
    setState(() {
      _branchesLoading = true;
      _branchesFailed = false;
    });
    try {
      final raw = await ref.read(apiClientProvider).getSectors();
      final live = [
        for (final m in raw.whereType<Map>()) RegBranch.fromJson(Map<String, dynamic>.from(m)),
      ].where((b) => b.id.isNotEmpty).toList();
      if (!mounted) return;
      setState(() {
        _branches = live;
        _branchesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _branchesLoading = false;
        _branchesFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _emailTimer?.cancel();
    _saveTimer?.cancel();
    _snackbarTimer?.cancel();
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
      _draftRestored = true;
      for (final e in _respondent.toJson().entries) {
        _ctl[_respondentId(e.key)]?.text = e.value;
      }
      _syncEntityControllers();
    });
    _checkEmailSoon();
    if (_regionId.isNotEmpty) _loadPlaces('dep:$_regionId');
    if (_departmentId.isNotEmpty) _loadPlaces('sub:$_departmentId');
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
      _draftRestored = false;
      _password = _confirmPassword = '';
      _flagged = {};
      _left.clear();
      _formatFlagId = null;
      _optionalOpen = null;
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

  /// An edit clears the submission's message and that field's server error.
  void _edited(String id) {
    _submitError = null;
    _serverFieldErrors.remove(id);
  }

  void _setRespondent(RegRespondent next) {
    final emailChanged = next.email != _respondent.email;
    setState(() {
      final before = _respondent.toJson(), after = next.toJson();
      for (final k in after.keys) {
        if (before[k] != after[k]) _edited(_respondentId(k));
      }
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
      _optionalOpen = null;
      if (clear) {
        _entityData = {};
        final info = kRegistrationSteps.indexOf('entityInfo');
        _reached = _reached > info ? _reached : info;
        _current = info;
        _showSnackbar(_t.t('entityChangeSnackbar', {'step': _t.t('stepEntityInfo')}));
      } else {
        _entityData = dropUnofferedBranch(pruneEntityDataForType(_entityData, next), _branches, next);
      }
      _syncEntityControllers();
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

  // ── The organisation's answers (setEntityField) ──

  void _setEntityField(String key, String value) {
    setState(() {
      _edited('reg-entity-$key');
      // A new sector drops a branch that belongs to another one.
      _entityData = dropUnofferedBranch({..._entityData, key: value}, _branches, _entityType);
      if (key == 'branchId') {
        RegBranch? picked;
        for (final b in _branches) {
          if (b.id == value) picked = b;
        }
        _names = RegNames(
          regionName: _names.regionName,
          departmentName: _names.departmentName,
          subdivisionName: _names.subdivisionName,
          branchName: picked?.name ?? '',
          branchNameEn: picked?.nameEn,
        );
      }
      _flagged = _flagged.where((id) => !_filledNow(id)).toSet();
    });
    _scheduleSave();
  }

  /// The text boxes follow the answers when these change from outside
  /// (a draft, a type change).
  void _syncEntityControllers() {
    for (final e in _ctl.entries) {
      if (!e.key.startsWith('reg-entity-')) continue;
      final v = _entityData[e.key.substring('reg-entity-'.length)] ?? '';
      if (e.value.text != v) e.value.text = v;
    }
  }

  RegField? _entityFieldById(String id) {
    final type = _entityType;
    if (type == null || !id.startsWith('reg-entity-')) return null;
    final key = id.substring('reg-entity-'.length);
    for (final f in kEntityConfigs[type]!.fields) {
      if (f.key == key) return f;
    }
    return null;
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
      if (!_promptMissing()) setState(() => _showSnackbar(_t.t('lockedStepNotice')));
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
  (String message, String focusId)? _formatFailure() => _formatFailureFor(_step);

  (String message, String focusId)? _formatFailureFor(String step) {
    switch (step) {
      case 'respondent':
        if (_emailAvailable == false) return (_t.t('errorEmailInUse'), 'reg-email');
        if (_respondent.email.trim().isNotEmpty && !isPlausibleEmail(_respondent.email)) {
          return (_t.t('errorEmailFormat'), 'reg-email');
        }
        for (final (id, v) in [('reg-phone1', _respondent.phone1), ('reg-phone2', _respondent.phone2)]) {
          if (v.trim().isNotEmpty && !isValidCameroonPhone(v)) return (_t.t('errorPhoneFormat'), id);
        }
        return null;
      case 'security':
        final code = validatePassword(_password);
        if (code != null) {
          return (
            _t.t(switch (code) {
              'tooShort' => 'errorPasswordTooShort',
              'tooWeak' => 'errorPasswordTooWeak',
              _ => 'errorPasswordRequired',
            }),
            'reg-password'
          );
        }
        if (_password != _confirmPassword) return (_t.t('errorPasswordMismatch'), 'reg-confirm-password');
        return null;
      case 'location':
        // The server needs an arrondissement and this department has none;
        // focus goes to the department, the answer that can change.
        if (_departmentId.isNotEmpty && _subdivisionId.isEmpty && _subdivisionsStatus == 'empty') {
          return (_t.t('errorNoSubdivision'), 'reg-department');
        }
        return null;
      case 'entityInfo':
        final type = _entityType;
        if (type == null) return null;
        final fields = kEntityConfigs[type]!.fields;
        for (final f in fields) {
          final v = (_entityData[f.key] ?? '').trim();
          if (v.isEmpty || !isFieldVisible(f, _entityData, fields)) continue;
          if (f.kind == 'tel' && !isValidCameroonPhone(v)) return (_t.t('errorPhoneFormat'), 'reg-entity-${f.key}');
          if (f.key == 'authorizationOrderDate' && !isValidDayMonthYear(v)) {
            return (_t.t('errorAuthorizationDateFormat'), 'reg-entity-${f.key}');
          }
        }
        return null;
    }
    return null;
  }

  void _tryContinue() {
    if (_promptMissing()) return;
    final failure = _formatFailure();
    if (failure != null && !isSectionComplete(_step, _form)) {
      setState(() {
        _formatFlagId = failure.$2;
        // An answer in the closed disclosure is opened to be seen.
        final f = _entityFieldById(failure.$2);
        if (f != null && !f.required) _optionalOpen = true;
      });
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
    final entity = _entityFieldById(id);
    final phone = id == 'reg-phone1'
        ? _respondent.phone1
        : id == 'reg-phone2'
            ? _respondent.phone2
            : entity != null && entity.kind == 'tel'
                ? _entityData[entity.key] ?? ''
                : null;
    if (phone == null || phone.trim().isEmpty) return null;
    return isValidCameroonPhone(phone) ? null : _t.t('errorPhoneFormat');
  }

  String? _fieldError(String id) {
    if (_serverFieldErrors[id] != null) return _serverFieldErrors[id];
    if (_flagged.contains(id)) {
      return _t.t(_isChoice(id) ? 'missingChoiceError' : 'missingEntryError');
    }
    return _left.contains(id) ? _fieldFormatError(id) : null;
  }

  /// Picked, not typed (react-web isChoiceField).
  bool _isChoice(String id) {
    if (_choiceIds.contains(id)) return true;
    final f = _entityFieldById(id);
    return f != null && const ['select', 'radio', 'year', 'branch'].contains(f.kind);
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
    if (_result != null) return _receipt(_result!);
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
          // Above the section: a failure sends the respondent to the
          // section that failed, and the message travels with them.
          if (_submitError != null) CamAuthMessageBox(_submitError!),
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
    final submit = _current == _last
        ? FilledButton(
            onPressed: _submitting ? null : _handleSubmitPress,
            style: FilledButton.styleFrom(
              minimumSize: const Size(264, 50),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              backgroundColor: CamColors.green,
              disabledBackgroundColor: CamColors.green.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
            child: Text(_submitting ? t.t('submittingLabel') : t.t('submitButton'),
                style: CamType.style(size: 16, weight: FontWeight.w700, color: CamColors.surface)),
          )
        : null;
    final primary = forward ?? submit;
    return Container(
      margin: EdgeInsets.only(top: MediaQuery.sizeOf(context).width <= 640 ? CamSpace.s6 : CamSpace.s7),
      padding: EdgeInsets.only(top: narrow ? CamSpace.s5 : 28),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
      child: narrow
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (primary != null) primary,
              if (primary != null && back != null) const SizedBox(height: CamSpace.s3),
              if (back != null) back,
            ])
          : Row(children: [
              if (back != null) back,
              const Spacer(),
              if (primary != null) primary,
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
      case 'entityInfo':
        return _entitySection(eyebrow);
      case 'location':
        return _locationSection(eyebrow);
      case 'security':
        return _securitySection(eyebrow);
      case 'review':
        return _reviewSection(eyebrow);
      default:
        return RegStepHeader(eyebrow: eyebrow, title: t.t(_stepLabelKeys[step]!));
    }
  }

  // ── Step 6: the review, Soumettre and the receipt ──

  static const _summarisedSteps = ['entityType', 'respondent', 'entityInfo', 'location', 'security'];

  /// The chosen names, read from the lists when the draft did not keep them.
  RegNames get _resolvedNames {
    String find(List<RegPlace> items, String id) {
      for (final p in items) {
        if (p.id == id) return p.name;
      }
      return '';
    }

    final branchId = _entityData['branchId'] ?? '';
    RegBranch? picked;
    for (final b in _branches) {
      if (b.id == branchId) picked = b;
    }
    return RegNames(
      regionName: _names.regionName.isNotEmpty ? _names.regionName : find(_regions, _regionId),
      departmentName: _names.departmentName.isNotEmpty ? _names.departmentName : find(_departments, _departmentId),
      subdivisionName:
          _names.subdivisionName.isNotEmpty ? _names.subdivisionName : find(_subdivisions, _subdivisionId),
      branchName: branchId.isEmpty ? '' : (picked?.name ?? _names.branchName),
      branchNameEn: branchId.isEmpty ? null : (picked?.nameEn ?? _names.branchNameEn),
    );
  }

  /// The one validation pass, run on Soumettre (firstFailure).
  (int, String, String?)? _firstFailure() {
    final t = _t;
    int at(String step) => kRegistrationSteps.indexOf(step);
    if (_entityType == null) return (at('entityType'), t.t('errorEntityTypeRequired'), null);

    final r = _respondent;
    for (final (id, v) in [
      ('reg-first-name', r.firstName),
      ('reg-last-name', r.lastName),
      ('reg-function', r.function),
      if (r.function == kRespondentFunctionOther) ('reg-function-other', r.functionOther),
      ('reg-email', r.email),
      ('reg-phone1', r.phone1),
    ]) {
      if (v.trim().isEmpty) return (at('respondent'), t.t('errorRequiredFields'), id);
    }
    final respondentFormat = _formatFailureFor('respondent');
    if (respondentFormat != null) return (at('respondent'), respondentFormat.$1, respondentFormat.$2);

    final fields = kEntityConfigs[_entityType]!.fields;
    for (final f in fields) {
      if (f.required && isFieldVisible(f, _entityData, fields) && (_entityData[f.key] ?? '').trim().isEmpty) {
        return (at('entityInfo'), t.t('errorRequiredFields'), 'reg-entity-${f.key}');
      }
    }
    final entityFormat = _formatFailureFor('entityInfo');
    if (entityFormat != null) return (at('entityInfo'), entityFormat.$1, entityFormat.$2);

    final loc = at('location');
    if (_regionId.isEmpty) return (loc, t.t('errorSelectRegion'), 'reg-region');
    if (_departmentId.isEmpty) return (loc, t.t('errorSelectDepartment'), 'reg-department');
    if (_subdivisionId.isEmpty) {
      final noList = _formatFailureFor('location');
      return noList != null ? (loc, noList.$1, noList.$2) : (loc, t.t('errorSelectSubdivision'), 'reg-subdivision');
    }
    if (_area.isEmpty) return (loc, t.t('errorSelectArea'), 'reg-area');

    final security = _formatFailureFor('security');
    if (security != null) return (at('security'), security.$1, security.$2);
    return null;
  }

  void _focusLater(String? id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (id != null) _focus[id]?.requestFocus();
    });
  }

  Future<void> _handleSubmitPress() async {
    setState(() => _submitError = null);
    final failure = _firstFailure();
    if (failure != null) {
      final (index, message, focusId) = failure;
      setState(() {
        _flagged = {
          for (final step in kRegistrationSteps)
            for (final m in missingFieldsToReport(step, _form, _t.t, (f) => entityFieldLabel(f, _entityData).of(_en)))
              m.id,
        };
        _formatFlagId = focusId;
        if (focusId != null) _left.add(focusId);
        _submitError = message;
        if (index > _reached) _reached = index;
        _current = index;
        final f = focusId == null ? null : _entityFieldById(focusId);
        if (f != null && !f.required) _optionalOpen = true;
      });
      _scrollTop();
      _focusLater(focusId ?? 'reg-entity-type');
      return;
    }
    if (!_certified) {
      setState(() => _certifyFlagged = true);
      return;
    }
    await _submit();
  }

  /// Maps the server's validation fields to the controls (react-web aliases).
  static const _entityNameField = {
    'enterprise': 'companyName',
    'cooperative': 'cooperativeName',
    'ong': 'ngoName',
    'administration': 'administrationName',
    'ctd': 'ctdName',
    'projectProgram': 'projectProgramName',
    'vocationalTraining': 'centerName',
  };

  bool _controlExists(String id) {
    const fixed = {
      'reg-entity-type', 'reg-first-name', 'reg-last-name', 'reg-function', 'reg-function-other', 'reg-email',
      'reg-phone1', 'reg-phone2', 'reg-region', 'reg-department', 'reg-subdivision', 'reg-area', 'reg-password',
      'reg-confirm-password',
    };
    return fixed.contains(id) || _entityFieldById(id) != null;
  }

  String _stepOfControl(String id) {
    if (id == 'reg-entity-type') return 'entityType';
    if (id.startsWith('reg-entity-')) return 'entityInfo';
    if (const ['reg-region', 'reg-department', 'reg-subdivision', 'reg-area'].contains(id)) return 'location';
    if (id == 'reg-password') return 'security';
    return 'respondent';
  }

  Future<void> _submit() async {
    final t = _t;
    final type = _entityType;
    if (type == null) {
      setState(() => _submitError = t.t('errorEntityTypeMissing'));
      return;
    }
    final names = _resolvedNames;
    if (names.regionName.isEmpty || names.departmentName.isEmpty || names.subdivisionName.isEmpty) {
      setState(() => _submitError = t.t('errorLocationNamesMissing'));
      return;
    }
    setState(() {
      _submitting = true;
      _submitError = null;
      _serverFieldErrors = {};
    });

    // Hidden dependent fields never reach the payload.
    final v = visibleEntityDataForType(_entityData, type);
    final r = _respondent;
    final companyName = resolveCompanyName(v, '${r.firstName} ${r.lastName}');
    String? phone(String? raw) => raw == null || raw.isEmpty ? raw : normalizeCameroonPhone(raw);
    final payload = <String, Object?>{
      'clientRequestId': _newClientRequestId(),
      'email': r.email.trim(),
      'password': _password,
      'firstName': r.firstName.trim(),
      'lastName': r.lastName.trim(),
      'role': 'COMPANY',
      'region': names.regionName,
      'department': names.departmentName,
      'subdivision': names.subdivisionName,
      'regionId': _regionId.isEmpty ? null : _regionId,
      'departmentId': _departmentId.isEmpty ? null : _departmentId,
      'subdivisionId': _subdivisionId.isEmpty ? null : _subdivisionId,
      'area': _area,
      'entityType': entityApiValue(type),
      'companyName': companyName,
      'taxNumber': v['taxNumber'],
      'mainActivity': resolveMainActivity(v, type),
      'address': resolveAddress(v),
      'parentCompany': v['parentCompany'],
      'secondaryActivity': v['secondaryActivity'],
      'cnpsNumber': v['cnpsNumber'],
      'socialCapital': (v['socialCapital'] ?? '').isEmpty ? null : num.tryParse(v['socialCapital']!),
      'legalStatus': v['legalStatus'],
      'cooperativeType': v['cooperativeType'],
      'yearOfCreation': v['yearOfCreation'],
      'ctdType': v['ctdType'],
      'projectNature': v['projectNature'],
      'mainMission': v['mainMission'],
      'registrationNumber': v['registrationNumber'],
      // The branch twice: its id (sectorId) and its French name (branch).
      'branch': (v['branchId'] ?? '').isNotEmpty && names.branchName.isNotEmpty ? names.branchName : null,
      'poBox': v['poBox'],
      'phone': phone(v['phone']),
      'phone2': phone(v['phone2']),
      'sigle': v['sigle'],
      'cfpType': v['cfpType'],
      'educationSystem': v['educationSystem'],
      'functionalStatus': v['functionalStatus'],
      'authorizationStatus': v['authorizationStatus'],
      'authorizationYear': v['authorizationYear'],
      'authorizationOrderNumber': v['authorizationOrderNumber'],
      'authorizationOrderDate': v['authorizationOrderDate'],
      'nonFunctionalReason': v['nonFunctionalReason'],
      'nonFunctionalReasonOther': v['nonFunctionalReasonOther'],
      'promoterName': v['promoterName'],
      'promoterSex': v['promoterSex'],
      'promoterPhone1': phone(v['promoterPhone1']),
      'promoterPhone2': phone(v['promoterPhone2']),
      'sectorId': (v['branchId'] ?? '').isEmpty ? null : v['branchId'],
      'respondentFunction': r.function == kRespondentFunctionOther ? r.functionOther.trim() : r.function,
      'respondentPhone': normalizeCameroonPhone(r.phone1),
      'respondentPhone2': r.phone2.isEmpty ? null : normalizeCameroonPhone(r.phone2),
    }..removeWhere((_, value) => value == null);

    try {
      final response = await ref.read(apiClientProvider).dio.post('/auth/register-company', data: payload);
      final data = response.data is Map ? response.data as Map : const {};
      final company = data['company'] is Map ? data['company'] as Map : const {};
      final user = data['user'] is Map ? data['user'] as Map : const {};
      await clearStoredDraft();
      if (!mounted) return;
      setState(() {
        _result = _RegResult(
          company['establishmentId'] as String?,
          (company['name'] as String?) ?? companyName,
          user['status'] == 'ACTIVE',
          DateTime.now(),
        );
      });
      _scrollTop();
    } on DioException catch (e) {
      if (!mounted) return;
      final status = e.response?.statusCode;
      final body = e.response?.data;
      final code = body is Map ? body['code'] : null;
      setState(() {
        if (status == 400 && code == 'VALIDATION_FAILED') {
          final aliases = {
            'entityType': 'reg-entity-type',
            'companyName': 'reg-entity-${_entityNameField[type] ?? 'companyName'}',
            'address': type == 'cooperative' ? 'reg-entity-cooperativeHeadOffice' : 'reg-entity-address',
            'firstName': 'reg-first-name',
            'lastName': 'reg-last-name',
            'respondentFirstName': 'reg-first-name',
            'respondentLastName': 'reg-last-name',
            'respondentFunction': 'reg-function',
            'respondentPhone': 'reg-phone1',
            'respondentPhone2': 'reg-phone2',
            'phone': 'reg-entity-phone',
            'phone2': 'reg-entity-phone2',
            'promoterPhone1': 'reg-entity-promoterPhone1',
            'promoterPhone2': 'reg-entity-promoterPhone2',
            'region': 'reg-region',
            'regionId': 'reg-region',
            'department': 'reg-department',
            'departmentId': 'reg-department',
            'subdivision': 'reg-subdivision',
            'subdivisionId': 'reg-subdivision',
            'area': 'reg-area',
            'email': 'reg-email',
            'password': 'reg-password',
          };
          final errors = <String, String>{};
          final fields = body is Map && body['fields'] is List ? body['fields'] as List : const [];
          for (final field in fields.whereType<Map>()) {
            final property = field['property'];
            final constraints = field['constraints'];
            if (property is! String || constraints is! List) continue;
            final id = [aliases[property], 'reg-entity-$property', 'reg-$property']
                .whereType<String>()
                .firstWhere(_controlExists, orElse: () => '');
            if (id.isEmpty) continue;
            final lower = constraints.map((c) => '$c'.toLowerCase()).toList();
            final isRequired = lower.contains('isdefined') || lower.contains('isnotempty');
            errors[id] = property.toLowerCase().contains('phone')
                ? t.t(isRequired ? 'errorPhoneRequired' : 'errorPhoneFormat')
                : property == 'email'
                    ? t.t('errorEmailFormat')
                    : property == 'password'
                        ? t.t('errorPasswordRequired')
                        : isRequired
                            ? t.t(_isChoice(id) ? 'missingChoiceError' : 'missingEntryError')
                            : t.t('serverFieldInvalid');
          }
          _serverFieldErrors = errors;
          _submitError = t.t('serverValidationSummary');
          if (errors.isNotEmpty) {
            final first = errors.keys.first;
            _current = kRegistrationSteps.indexOf(_stepOfControl(first));
            _focusLater(first);
          }
        } else if (status == 409 && code == 'EMAIL_EXISTS') {
          _emailAvailable = false;
          _submitError = null;
          _current = kRegistrationSteps.indexOf('respondent');
          _focusLater('reg-email');
        } else if (status != null && status >= 400 && status < 500) {
          final message = body is Map ? body['message'] : null;
          _submitError = message is String
              ? message
              : message is List
                  ? message.join(' ')
                  : t.t('submitConnectionError');
        } else {
          _submitError = t.t('submitConnectionError');
        }
      });
      _scrollTop();
    } catch (_) {
      if (mounted) {
        setState(() => _submitError = t.t('submitConnectionError'));
        _scrollTop();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _reviewSection(String eyebrow) {
    final t = _t;
    final form = _form;
    final names = _resolvedNames;
    final stacked = MediaQuery.sizeOf(context).width <= 480;
    const border = BorderSide(color: CamColors.border);
    final blocks = <Widget>[];
    for (final step in _summarisedSteps) {
      final rows = summaryRows(step, form, names, t.t, _en);
      if (rows.isEmpty) continue;
      final index = kRegistrationSteps.indexOf(step);
      final name = _stepName(index);
      blocks.add(Container(
        margin: EdgeInsets.only(top: blocks.isEmpty ? 0 : CamSpace.s5),
        padding: const EdgeInsets.symmetric(vertical: CamSpace.s2, horizontal: CamSpace.s3),
        decoration: const BoxDecoration(
          color: CamColors.surface,
          border: Border(top: border, right: border, left: BorderSide(color: CamColors.green, width: 3)),
        ),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('${index + 1}. $name',
                  style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: CamSpace.s3),
          Semantics(
            button: true,
            label: '${t.t('editSectionButton')} — $name',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => _goTo(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: CamSpace.s1),
                child: Text(t.t('editSectionButton'),
                    style: CamType.style(
                        size: CamType.sizeSm,
                        weight: FontWeight.w600,
                        color: CamColors.greenDark,
                        decoration: TextDecoration.underline)),
              ),
            ),
          ),
        ]),
      ));
      final labelStyle = CamType.style(size: CamType.sizeSm, weight: FontWeight.w600, height: CamType.lineUi);
      final valueStyle = CamType.style(size: CamType.sizeSm, height: CamType.lineUi);
      const pad = EdgeInsets.symmetric(vertical: CamSpace.s2, horizontal: CamSpace.s3);
      blocks.add(Container(
        decoration: BoxDecoration(color: CamColors.surface, border: Border.all(color: CamColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: border)),
              child: stacked
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(
                        color: CamColors.surfaceSubtle,
                        padding: pad,
                        child: Text(rows[i].label, style: labelStyle),
                      ),
                      Container(
                        decoration: const BoxDecoration(border: Border(top: border)),
                        padding: pad,
                        child: Text(rows[i].value, style: valueStyle),
                      ),
                    ])
                  : IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          flex: 40,
                          child: Container(
                            color: CamColors.surfaceSubtle,
                            padding: pad,
                            child: Text(rows[i].label, style: labelStyle),
                          ),
                        ),
                        const VerticalDivider(width: 1, thickness: 1, color: CamColors.border),
                        Expanded(flex: 60, child: Padding(padding: pad, child: Text(rows[i].value, style: valueStyle))),
                      ]),
                    ),
            ),
        ]),
      ));
    }

    final showCertifyError = _certifyFlagged && !_certified;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RegStepHeader(eyebrow: eyebrow, title: t.t('reviewTitle'), subtitle: t.t('reviewSubtitle')),
      Padding(
        padding: const EdgeInsets.only(top: CamSpace.s3),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks),
      ),
      // The wait, repeated where the respondent certifies and sends.
      Container(
        margin: const EdgeInsets.only(top: CamSpace.s5),
        padding: const EdgeInsets.fromLTRB(CamSpace.s3, CamSpace.s1, 0, CamSpace.s1),
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: CamColors.border, width: 4))),
        child: Text(t.t('approvalWaitNotice'),
            style: CamType.style(size: CamType.sizeSm, height: CamType.lineCopy)),
      ),
      // The certification, made once by ticking the box.
      Padding(
        padding: const EdgeInsets.only(top: CamSpace.s5, bottom: CamSpace.s4),
        child: InkWell(
          onTap: () => setState(() => _certified = !_certified),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: CamSpace.choiceSize,
              height: CamSpace.choiceSize + 4,
              child: Checkbox(
                value: _certified,
                activeColor: CamColors.green,
                side: BorderSide(color: showCertifyError ? CamColors.error : CamColors.slate600, width: 1.5),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => setState(() => _certified = v ?? false),
              ),
            ),
            const SizedBox(width: CamSpace.s3),
            Expanded(
              child: Text(t.t('certifyLabel'),
                  style: CamType.style(size: CamType.sizeBase, height: CamType.lineCopy)),
            ),
          ]),
        ),
      ),
      if (showCertifyError)
        Padding(
          padding: const EdgeInsets.only(left: CamSpace.choiceSize + CamSpace.s3),
          child: Semantics(
            liveRegion: true,
            child: Text(t.t('certifyRequiredError'),
                style: CamType.style(size: 13, weight: FontWeight.w600, color: CamColors.error)),
          ),
        ),
    ]);
  }

  String _dateTimeLabel(DateTime d) {
    final lang = _en ? 'en' : 'fr';
    final date = DateFormat.yMMMMd(lang).format(d);
    final time = _en ? DateFormat.jm('en').format(d) : DateFormat.Hm('fr').format(d);
    return _en ? '$date at $time' : '$date à $time';
  }

  /// « Imprimer cette page »: the receipt as a printable document.
  Future<void> _printReceipt(_RegResult result) async {
    final t = _t;
    final r = _respondent;
    final config = kEntityConfigs[_entityType];
    final rows = <(String, String)>[
      (t.t('receiptCompanyLabel'), '${result.companyName}${config == null ? '' : ' — ${config.title.of(_en)}'}'),
      (t.t('receiptRespondentLabel'), '${r.firstName} ${r.lastName}\n${r.email}'),
      (t.t('receiptDateLabel'), _dateTimeLabel(result.registeredAt)),
      (t.t('receiptStatusLabel'), result.active ? t.t('receiptStatusActive') : t.t('receiptStatusPending')),
    ];
    final title = result.active ? t.t('successTitle') : t.t('pendingTitle');
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Container(
          color: const PdfColor.fromInt(0xFF00766C),
          padding: const pw.EdgeInsets.all(24),
          child: pw.Column(children: [
            pw.Text(title, style: pw.TextStyle(fontSize: 22, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
            if (result.establishmentId != null) ...[
              pw.SizedBox(height: 12),
              pw.Text(t.t('receiptEstablishmentIdLabel'), style: const pw.TextStyle(color: PdfColors.white)),
              pw.SizedBox(height: 4),
              pw.Text(result.establishmentId!,
                  style: pw.TextStyle(fontSize: 26, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
            ],
          ]),
        ),
        pw.SizedBox(height: 20),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400),
          columnWidths: const {0: pw.FixedColumnWidth(150), 1: pw.FlexColumnWidth()},
          children: [
            for (final (l, v) in rows)
              pw.TableRow(children: [
                pw.Container(
                    color: PdfColors.grey100,
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(l, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(v)),
              ]),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text(t.t('receiptNextTitle'), style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.Text(result.active
            ? t.t('receiptActiveAttestationNote')
            : t.t('receiptPendingNote', {'email': r.email.trim()})),
        pw.Spacer(),
        pw.Text(t.t('receiptPrintFooter', {'date': _dateTimeLabel(DateTime.now())}),
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ]),
    ));
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'CAMLEAP-${result.establishmentId ?? 'inscription'}');
  }

  /// The confirmation page (react-web `if (result)`).
  Widget _receipt(_RegResult result) {
    final t = _t;
    final r = _respondent;
    final narrow = MediaQuery.sizeOf(context).width <= 480;
    final config = kEntityConfigs[_entityType];
    final id = result.establishmentId;
    final linkStyle = CamType.style(
        size: CamType.sizeBase, color: CamColors.greenDark, decoration: TextDecoration.underline);

    Widget row(String label, Widget value, bool last) {
      final dt = Container(
        color: CamColors.surfaceSubtle,
        padding: const EdgeInsets.all(CamSpace.s3),
        child: Text(label, style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w600)),
      );
      final dd = Padding(padding: const EdgeInsets.all(CamSpace.s3), child: value);
      return Container(
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: CamColors.border))),
        child: narrow
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                dt,
                const Divider(height: 1, thickness: 1, color: CamColors.border),
                dd,
              ])
            : IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(width: 176, child: dt),
                  const VerticalDivider(width: 1, thickness: 1, color: CamColors.border),
                  Expanded(child: dd),
                ]),
              ),
      );
    }

    final valueStyle = CamType.style(size: CamType.sizeBase);
    final mutedStyle = CamType.style(size: CamType.sizeBase, color: CamColors.textMuted);
    final follow = FilledButton(
      onPressed: () => widget.onNavigate('/login'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(vertical: CamSpace.s3, horizontal: CamSpace.s5),
        backgroundColor: CamColors.green,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      child: Text(result.active ? t.t('signInLink') : t.t('receiptFollowButton'),
          style: CamType.style(size: 16, weight: FontWeight.w700, color: CamColors.surface)),
    );

    return Scaffold(
      backgroundColor: CamColors.surface,
      body: CustomScrollView(controller: _scroll, slivers: [
        SliverToBoxAdapter(child: AppMasthead(onHomeTap: () => widget.onNavigate('/login'))),
        SliverToBoxAdapter(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(CamSpace.s4, CamSpace.s6, CamSpace.s4, CamSpace.s6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // One solid panel: the title and the ID, the value to keep.
                  Container(
                    color: CamColors.green,
                    padding: narrow
                        ? const EdgeInsets.symmetric(vertical: CamSpace.s5, horizontal: CamSpace.s4)
                        : const EdgeInsets.symmetric(vertical: CamSpace.s6, horizontal: CamSpace.s5),
                    child: Column(children: [
                      Semantics(
                        header: true,
                        child: Text(result.active ? t.t('successTitle') : t.t('pendingTitle'),
                            textAlign: TextAlign.center,
                            style: CamType.style(
                                size: narrow ? 20 : 24,
                                weight: FontWeight.w600,
                                height: CamType.lineTitle,
                                color: CamColors.surface)),
                      ),
                      if (id != null) ...[
                        const SizedBox(height: CamSpace.s4),
                        Text(t.t('receiptEstablishmentIdLabel'),
                            textAlign: TextAlign.center,
                            style: CamType.style(size: CamType.sizeBase, color: CamColors.primaryTint)),
                        const SizedBox(height: CamSpace.s1),
                        SelectableText(id,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: narrow ? 20 : 30,
                                fontWeight: FontWeight.w600,
                                letterSpacing: (narrow ? 20 : 30) * 0.06,
                                height: 1.2,
                                color: CamColors.surface)),
                      ],
                    ]),
                  ),
                  if (id != null)
                    Padding(
                      padding: const EdgeInsets.only(top: CamSpace.s3),
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '${t.t('receiptKeepIdNote')} '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: InkWell(
                              onTap: () async {
                                await Clipboard.setData(ClipboardData(text: id));
                                if (!mounted) return;
                                setState(() => _idCopied = true);
                                Timer(const Duration(seconds: 3), () {
                                  if (mounted) setState(() => _idCopied = false);
                                });
                              },
                              child: Text(_idCopied ? t.t('receiptIdCopied') : t.t('receiptCopyId'),
                                  style: linkStyle),
                            ),
                          ),
                        ]),
                        style: CamType.style(
                            size: CamType.sizeBase, height: CamType.lineCopy, color: CamColors.textMuted),
                      ),
                    ),
                  const SizedBox(height: CamSpace.s6),
                  Container(
                    decoration: BoxDecoration(border: Border.all(color: CamColors.border)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      row(
                          t.t('receiptCompanyLabel'),
                          Text.rich(TextSpan(children: [
                            TextSpan(text: result.companyName),
                            if (config != null)
                              TextSpan(text: ' — ${config.title.of(_en)}', style: mutedStyle),
                          ]), style: valueStyle),
                          false),
                      row(
                          t.t('receiptRespondentLabel'),
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r.firstName} ${r.lastName}', style: valueStyle),
                            Text(r.email, style: mutedStyle),
                          ]),
                          false),
                      row(t.t('receiptDateLabel'), Text(_dateTimeLabel(result.registeredAt), style: valueStyle),
                          false),
                      row(
                          t.t('receiptStatusLabel'),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: CamSpace.s2),
                              color: result.active ? CamColors.primaryTint : const Color(0xFFFEF3C7),
                              child: Text(
                                  result.active ? t.t('receiptStatusActive') : t.t('receiptStatusPending'),
                                  style: CamType.style(
                                      size: CamType.sizeSm,
                                      weight: FontWeight.w500,
                                      color: result.active ? CamColors.greenDark : CamColors.amberText)),
                            ),
                          ),
                          true),
                    ]),
                  ),
                  const SizedBox(height: CamSpace.s6),
                  Semantics(
                    header: true,
                    child: Text(t.t('receiptNextTitle'),
                        style: CamType.style(size: CamType.sizeLg, weight: FontWeight.w600)),
                  ),
                  const SizedBox(height: CamSpace.s2),
                  Text(
                      result.active
                          ? t.t('receiptActiveAttestationNote')
                          : t.t('receiptPendingNote', {'email': r.email.trim()}),
                      style: CamType.style(size: CamType.sizeBase, height: CamType.lineCopy)),
                  const SizedBox(height: CamSpace.s5),
                  // The one way forward, and a printed copy.
                  Wrap(
                    spacing: CamSpace.s5,
                    runSpacing: CamSpace.s3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (narrow) SizedBox(width: double.infinity, child: follow) else follow,
                      InkWell(
                        onTap: () => _printReceipt(result),
                        child: Text(t.t('receiptPrint'), style: linkStyle),
                      ),
                    ],
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: CamSpace.s7),
                    padding: const EdgeInsets.only(top: CamSpace.s4),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
                    child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text("${_en ? 'Need help?' : "Besoin d'aide ?"} ",
                          style: CamType.style(size: CamType.sizeSm, color: CamColors.textMuted)),
                      InkWell(
                        onTap: () => launchUrl(Uri.parse('https://wa.me/237651965905'),
                            mode: LaunchMode.externalApplication),
                        child: Text('WhatsApp +237 6 51 96 59 05',
                            style: CamType.style(
                                size: CamType.sizeSm,
                                color: CamColors.greenDark,
                                decoration: TextDecoration.underline)),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  // ── Step 5: the password (renderSection "security") ──

  void _setPasswords({String? password, String? confirm}) {
    setState(() {
      _edited(password != null ? 'reg-password' : 'reg-confirm-password');
      if (password != null) _password = password;
      if (confirm != null) _confirmPassword = confirm;
      _flagged = _flagged.where((id) => !_filledNow(id)).toSet();
    });
  }

  Widget _securitySection(String eyebrow) {
    final t = _t;
    final score = passwordStrength(_password);
    final segments = _password.isEmpty
        ? 0
        : score >= 0.9
            ? 4
            : score >= 0.65
                ? 3
                : score >= 0.35
                    ? 2
                    : 1;
    final segColor = switch (segments) {
      1 => CamColors.error,
      2 => RegColors.gold,
      _ => CamColors.green,
    };
    final code = _password.isEmpty ? null : validatePassword(_password);
    final requirement = code == 'tooShort'
        ? t.t('passwordHintTooShort')
        : code == 'tooWeak'
            ? t.t('passwordHintTooWeak')
            : null;

    Widget toggle(bool obscured, VoidCallback onToggle) => CamPasswordToggle(
          obscured: obscured,
          onToggle: onToggle,
          showLabel: t.t('showPasswordButton'),
          hideLabel: t.t('hidePasswordButton'),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // After a restored draft, the reminder takes the subtitle's place.
      RegStepHeader(
        eyebrow: eyebrow,
        title: t.t('stepSecurity'),
        subtitle: _draftRestored ? t.t('draftPasswordReminder') : t.t('securitySubtitle'),
      ),
      RegFieldRow(
        label: t.t('passwordLabel'),
        error: _fieldError('reg-password'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RegTextInput(
            controller: _c('reg-password', _password),
            focusNode: _f('reg-password'),
            invalid: _invalid('reg-password'),
            obscure: _obscurePassword,
            autofillHints: const [AutofillHints.newPassword],
            suffix: toggle(_obscurePassword, () => setState(() => _obscurePassword = !_obscurePassword)),
            onChanged: (v) => _setPasswords(password: v),
          ),
          // The segmented strength meter belongs to the value.
          if (_password.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: CamSpace.s2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(top: CamSpace.fieldStackGap),
                  child: Row(children: [
                    for (var seg = 1; seg <= 4; seg++) ...[
                      if (seg > 1) const SizedBox(width: CamSpace.s1),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: seg <= segments ? segColor : CamColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: CamSpace.s1),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${t.t('passwordStrengthPrefix')} '),
                      TextSpan(
                        text: t.t(switch (passwordStrengthBand(score)) {
                          'weak' => 'passwordStrengthWeak',
                          'medium' => 'passwordStrengthMedium',
                          'strong' => 'passwordStrengthStrong',
                          _ => 'passwordStrengthVeryStrong',
                        }),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ]),
                    style: CamType.style(size: CamType.size3xs, color: CamColors.textMuted),
                  ),
                ),
              ]),
            ),
          // What is still missing, said only while it is missing.
          if (requirement != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: CamSpace.s1),
                child: Text(requirement,
                    style: CamType.style(size: CamType.sizeXs, height: CamType.lineUi, color: CamColors.textMuted)),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 28),
      RegFieldRow(
        label: t.t('confirmPasswordLabel'),
        error: _fieldError('reg-confirm-password'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RegTextInput(
            controller: _c('reg-confirm-password', _confirmPassword),
            focusNode: _f('reg-confirm-password'),
            invalid: _invalid('reg-confirm-password'),
            obscure: _obscureConfirm,
            autofillHints: const [AutofillHints.newPassword],
            suffix: toggle(_obscureConfirm, () => setState(() => _obscureConfirm = !_obscureConfirm)),
            onChanged: (v) => _setPasswords(confirm: v),
          ),
          if (_confirmPassword.isNotEmpty)
            _password == _confirmPassword
                ? RegFieldStatus('✓ ${t.t('passwordsMatch')}', color: CamColors.green)
                : RegFieldStatus('⚠ ${t.t('passwordsDoNotMatch')}', color: CamColors.error),
        ]),
      ),
    ]);
  }

  // ── Step 4: the location (renderSection "location") ──

  /// One level of the cascade (locationRow). [gatedBy]: the level above is
  /// unanswered, so the row is greyed and its control disabled.
  Widget _locationRow({
    required String id,
    required String label,
    required String key,
    required List<RegPlace> items,
    required String value,
    bool gatedBy = false,
    bool? disabled,
    String? hint,
    required void Function(String id, String name) onSelect,
  }) {
    final t = _t;
    final loading = _placesLoading.contains(key);
    final failed = _placesFailed.contains(key);
    // selectStatusLabel: said only when the respondent must know it.
    final status = gatedBy || items.isNotEmpty
        ? ''
        : loading
            ? t.t('loadingOptions')
            : failed
                ? t.t('loadErrorOptions')
                : t.t('noOptions');
    return RegFieldRow(
      label: label,
      gated: gatedBy,
      error: _fieldError(id),
      hint: hint,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Focus(
          focusNode: _f(id),
          child: RegSelect(
            value: value,
            placeholder: status,
            invalid: _invalid(id),
            enabled: !(disabled ?? gatedBy),
            options: [for (final p in items) (p.id, p.name)],
            onChanged: (v) {
              String name = '';
              for (final p in items) {
                if (p.id == v) name = p.name;
              }
              onSelect(v, name);
            },
          ),
        ),
        // loadRetry: a list with nothing in it, after a failed request.
        if (items.isEmpty && failed && !loading)
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s1),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
              Text(t.t('loadErrorHint'), style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
              CamTextLink(
                label: t.t('retryButton'),
                onTap: () => _loadPlaces(key),
                style: CamType.style(
                    size: CamType.sizeXs,
                    weight: FontWeight.w600,
                    color: CamColors.green,
                    decoration: TextDecoration.underline),
              ),
            ]),
          ),
      ]),
    );
  }

  void _afterLocationChange() {
    _submitError = null;
    _serverFieldErrors.removeWhere((k, _) => const ['reg-region', 'reg-department', 'reg-subdivision', 'reg-area'].contains(k));
    _flagged = _flagged.where((id) => !_filledNow(id)).toSet();
  }

  RegNames _withPlaces({String? region, String? department, String? subdivision}) => RegNames(
        regionName: region ?? _names.regionName,
        departmentName: department ?? _names.departmentName,
        subdivisionName: subdivision ?? _names.subdivisionName,
        branchName: _names.branchName,
        branchNameEn: _names.branchNameEn,
      );

  Widget _locationSection(String eyebrow) {
    final t = _t;
    final subStatus = _subdivisionsStatus;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RegStepHeader(eyebrow: eyebrow, title: t.t('locationTitle'), subtitle: t.t('locationSubtitle')),
      _locationRow(
        id: 'reg-region',
        label: t.t('regionLabel'),
        key: 'regions',
        items: _regions,
        value: _regionId,
        onSelect: (id, name) {
          setState(() {
            // A new region clears the two answers below it, and says so.
            if (_departmentId.isNotEmpty || _subdivisionId.isNotEmpty) {
              _showSnackbar(t.t('locationResetSnackbar'));
            }
            _regionId = id;
            _departmentId = '';
            _subdivisionId = '';
            _names = _withPlaces(region: name, department: '', subdivision: '');
            _afterLocationChange();
          });
          if (id.isNotEmpty && !_liveDepartments.containsKey(id)) _loadPlaces('dep:$id');
          _scheduleSave();
        },
      ),
      const SizedBox(height: 28),
      _locationRow(
        id: 'reg-department',
        label: t.t('departmentLabel'),
        key: 'dep:$_regionId',
        items: _departments,
        value: _departmentId,
        gatedBy: _regionId.isEmpty,
        onSelect: (id, name) {
          setState(() {
            _departmentId = id;
            _subdivisionId = '';
            _names = _withPlaces(department: name, subdivision: '');
            _afterLocationChange();
          });
          if (id.isNotEmpty && !_liveSubdivisions.containsKey(id)) _loadPlaces('sub:$id');
          _scheduleSave();
        },
      ),
      const SizedBox(height: 28),
      _locationRow(
        id: 'reg-subdivision',
        label: t.t('subdivisionLabel'),
        key: 'sub:$_departmentId',
        items: _subdivisions,
        value: _subdivisionId,
        gatedBy: _departmentId.isEmpty,
        // A department the server has no arrondissement for says so,
        // rather than looking like an empty list the respondent failed.
        disabled: _departmentId.isEmpty || subStatus == 'empty',
        hint: subStatus == 'empty' ? t.t('noSubdivisionHint') : null,
        onSelect: (id, name) {
          setState(() {
            _subdivisionId = id;
            _names = _withPlaces(subdivision: name);
            _afterLocationChange();
          });
          _scheduleSave();
        },
      ),
      const SizedBox(height: 28),
      // Two answers, one choice: radios on one line, none pre-selected.
      RegFieldRow(
        label: t.t('areaLabel'),
        error: _fieldError('reg-area'),
        child: Focus(
          focusNode: _f('reg-area'),
          child: Wrap(spacing: CamSpace.s3, runSpacing: CamSpace.s2, children: [
            for (final o in kAreaOptions)
              RegChoiceRow(
                label: o.label(_en),
                selected: _area == o.value,
                invalid: _invalid('reg-area'),
                compact: true,
                onTap: () {
                  setState(() {
                    _area = o.value;
                    _afterLocationChange();
                  });
                  _scheduleSave();
                },
              ),
          ]),
        ),
      ),
    ]);
  }

  // ── Step 3: the organisation (renderSection "entityInfo") ──

  /// Codes long enough to need the middle width (CODE_FIELD_KEYS).
  static const _codeFieldKeys = {'taxNumber', 'cnpsNumber', 'registrationNumber'};

  /// Shares a row with its neighbour when the form is two columns wide.
  bool _isNarrowField(RegField f) {
    if (_codeFieldKeys.contains(f.key)) return true;
    if (f.kind == 'tel' || f.kind == 'number' || f.kind == 'year') return !_asRadios(f);
    return false;
  }

  bool _asRadios(RegField f) =>
      f.kind == 'radio' || (f.kind == 'select' && !f.dropdown && f.options.length <= 5);

  /// The column's rows: 28px apart, two narrow fields side by side from
  /// 570px of form width (`.form-single-column` grid).
  Widget _flow(List<(Widget, bool)> items) {
    final two = MediaQuery.sizeOf(context).width >= 570 + 32 + 2 * CamSpace.s6;
    final rows = <Widget>[];
    Widget? pending;
    void flush() {
      if (pending == null) return;
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: pending!),
        const SizedBox(width: 24),
        const Expanded(child: SizedBox.shrink()),
      ]));
      pending = null;
    }

    for (final (w, narrow) in items) {
      if (two && narrow) {
        if (pending == null) {
          pending = w;
        } else {
          rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: pending!),
            const SizedBox(width: 24),
            Expanded(child: w),
          ]));
          pending = null;
        }
        continue;
      }
      flush();
      rows.add(w);
    }
    flush();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) const SizedBox(height: 28),
        rows[i],
      ],
    ]);
  }

  Widget _entitySection(String eyebrow) {
    final t = _t;
    final type = _entityType;
    final config = type == null ? null : kEntityConfigs[type];
    if (type == null || config == null) {
      return RegStepHeader(eyebrow: eyebrow, title: t.t('stepEntityInfo'));
    }
    final groups = requiredEntityGroups(type, _entityData);
    final optional = optionalEntityFields(type, _entityData);
    final anyOptional = optional.any((f) => (_entityData[f.key] ?? '').trim().isNotEmpty);
    final open = _optionalOpen ?? anyOptional;

    // Required groups first, then one closed disclosure for the optional
    // fields, so Continuer follows the last required field.
    final items = <(Widget, bool)>[
      for (var i = 0; i < groups.length; i++) ...[
        (RegGroupHeader(groups[i].title.of(_en), first: i == 0), false),
        for (final f in groups[i].fields) (_entityField(f), _isNarrowField(f)),
      ],
      if (optional.isNotEmpty)
        (
          RegDisclosure(
            summary: t.t('optionalDetailsSummary'),
            open: open,
            onToggle: (v) => setState(() => _optionalOpen = v),
            child: _flow([for (final f in optional) (_entityField(f), _isNarrowField(f))]),
          ),
          false,
        ),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RegStepHeader(eyebrow: eyebrow, title: t.t('stepEntityInfo'), subtitle: config.identification.of(_en)),
      _flow(items),
    ]);
  }

  /// One renderer for every kind of step-3 field (renderEntityField).
  Widget _entityField(RegField f) {
    final t = _t;
    final id = 'reg-entity-${f.key}';
    final value = _entityData[f.key] ?? '';
    final optionalLabel = f.required ? null : t.t('optionalLabel');

    // One choice among a few options: radio rows, none pre-selected.
    if (_asRadios(f)) {
      final inline = f.options.length <= 2;
      final rows = [
        for (final o in f.options)
          RegChoiceRow(
            label: o.label(_en),
            selected: value == o.value,
            invalid: _invalid(id),
            compact: inline,
            onTap: () => _setEntityField(f.key, o.value),
          ),
      ];
      return RegFieldRow(
        label: f.label.of(_en),
        optionalLabel: optionalLabel,
        error: _fieldError(id),
        child: Focus(
          focusNode: _f(id),
          child: inline
              ? Wrap(spacing: CamSpace.s3, runSpacing: CamSpace.s2, children: rows)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: CamSpace.s2),
                    rows[i],
                  ],
                ]),
        ),
      );
    }

    final isTel = f.kind == 'tel';
    final hint = isTel ? t.t('phoneHint') : f.hint?.of(_en);
    Widget control;
    Widget? below;
    switch (f.kind) {
      case 'year':
        control = Focus(
          focusNode: _f(id),
          child: RegSelect(
            value: value,
            placeholder: '',
            invalid: _invalid(id),
            options: [for (final y in yearOptions(value)) (y, y)],
            onChanged: (v) => _setEntityField(f.key, v),
          ),
        );
      case 'branch':
        // Disabled until a sector is chosen: the list is that sector's.
        final sector = _entityData['activitySector'] ?? '';
        final offered = branchesFor(_branches, sector, _entityType);
        final status = sector.isEmpty || offered.isNotEmpty
            ? ''
            : _branchesLoading
                ? t.t('loadingOptions')
                : _branchesFailed
                    ? t.t('loadErrorOptions')
                    : t.t('noOptions');
        control = Focus(
          focusNode: _f(id),
          child: RegSelect(
            value: value,
            placeholder: status,
            invalid: _invalid(id),
            enabled: sector.isNotEmpty,
            options: [for (final b in offered) (b.id, b.label(_en))],
            onChanged: (v) => _setEntityField(f.key, v),
          ),
        );
        if (_branches.isEmpty && _branchesFailed && !_branchesLoading) {
          below = Padding(
            padding: const EdgeInsets.only(top: CamSpace.s1),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
              Text(t.t('loadErrorHint'), style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
              CamTextLink(
                label: t.t('retryButton'),
                onTap: _loadSectors,
                style: CamType.style(
                    size: CamType.sizeXs,
                    weight: FontWeight.w600,
                    color: CamColors.green,
                    decoration: TextDecoration.underline),
              ),
            ]),
          );
        }
      case 'select':
        control = Focus(
          focusNode: _f(id),
          child: RegSelect(
            value: value,
            placeholder: '',
            invalid: _invalid(id),
            options: [for (final o in f.options) (o.value, o.label(_en))],
            onChanged: (v) => _setEntityField(f.key, v),
          ),
        );
      case 'date':
        control = RegDateInput(
          value: value,
          placeholder: _en ? 'dd/mm/yyyy' : 'jj/mm/aaaa',
          focusNode: _f(id),
          invalid: _invalid(id),
          onChanged: (v) => _setEntityField(f.key, v),
        );
      default:
        final digitsOnly = f.kind == 'number';
        control = RegTextInput(
          controller: _c(id, value),
          focusNode: _f(id),
          invalid: _invalid(id),
          phone: isTel,
          placeholder: isTel ? t.t('phonePlaceholder') : null,
          keyboardType: digitsOnly ? TextInputType.number : null,
          inputFormatters: digitsOnly ? [FilteringTextInputFormatter.digitsOnly] : null,
          autofillHints: switch (f.key) {
            'companyName' => const [AutofillHints.organizationName],
            'address' => const [AutofillHints.fullStreetAddress],
            _ => null,
          },
          onChanged: (v) => _setEntityField(f.key, v),
        );
    }

    return RegFieldRow(
      label: entityFieldLabel(f, _entityData).of(_en),
      optionalLabel: optionalLabel,
      hint: hint,
      error: _fieldError(id),
      child: below == null
          ? control
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [control, below]),
    );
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
