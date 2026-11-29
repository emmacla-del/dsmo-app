// CAMLEAP sign-in — reached at '/login'.
//
// Port of react-web src/app/login/page.tsx (design/homepage-redesign):
// under the white CAMLEAP masthead (CamAuthFrame), the title « Portail
// CAMLEAP », a card with two tabs — « Connexion » and « Retrouver mon
// identifiant » — the help line, and beside the card (under it on a phone)
// the way in for an organisation that has no account yet. The two-step
// verification step replaces the card when the server asks for a code.
// Same wording as react-web's loginPage messages.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/l10n_ext.dart';
import '../data/api_client.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../ui/cam/cam_auth_widgets.dart';
import '../ui/cam/cam_masthead.dart';
import '../ui/cam/cam_tokens.dart';
import '../main.dart' show router;

const String _supportWhatsappNumber = '237651965905';

/// react-web loginPage messages.
class _T {
  final bool en;
  const _T(this.en);
  factory _T.of(BuildContext context) =>
      _T(Localizations.localeOf(context).languageCode == 'en');
  String _s(String fr, String e) => en ? e : fr;

  String get portalHeading => _s('Portail CAMLEAP', 'CAMLEAP Portal');
  String get tabLogin => _s('Connexion', 'Sign In');
  String get tabForgot => _s('Retrouver mon identifiant', 'Recover My ID');
  String get emailLabel => _s('Identifiant', 'Email or identifier');
  String get passwordLabel => _s('Mot de passe', 'Password');
  String get showPassword => _s('Afficher le mot de passe', 'Show password');
  String get hidePassword => _s('Masquer le mot de passe', 'Hide password');
  String get rememberMe => _s('Rester connecté', 'Stay signed in');
  String get loggingIn => _s('Connexion…', 'Signing in…');
  String get loginButton => _s('Se connecter', 'Sign In');
  String get forgotPassword => _s('Mot de passe oublié ?', 'Forgot password?');
  String get needHelp => _s("Besoin d'aide ?", 'Need help?');
  String get whatsapp => 'WhatsApp +237 6 51 96 59 05';
  String get forgotIntro => _s(
      'Saisissez les informations de votre établissement pour retrouver votre identifiant.',
      "Enter your establishment's information to recover your identifier.");
  String get companyName => _s("Dénomination de l'établissement *", 'Company Name *');
  String get taxNumber => _s('N° contribuable (NIU) *', 'Tax Number (NIU) *');
  String get phone => _s('Téléphone *', 'Phone *');
  String get searching => _s('Recherche…', 'Searching…');
  String get identifierResult => _s('Votre identifiant :', 'Your identifier:');
  String get copied => _s('Copié ✓', 'Copied ✓');
  String get copy => _s('Copier', 'Copy');
  String get identifierNotFound => _s('Identifiant introuvable. Vérifiez vos informations.',
      'Identifier not found. Please check your information.');
  String get twoFactorTitle => _s('Vérification en deux étapes', 'Two-Factor Verification');
  String get twoFactorSubtitle => _s('Un code à 6 chiffres a été envoyé à votre adresse email.',
      'A 6-digit code has been sent to your email address.');
  String get verificationCode => _s('Code de vérification', 'Verification Code');
  String get verifying => _s('Vérification…', 'Verifying…');
  String get validate => _s('Valider', 'Confirm');
  String get cancelTwoFactor =>
      _s('Annuler et revenir à la connexion', 'Cancel and return to sign in');
  String get newOrgTitle => _s("Votre organisation n'est pas encore inscrite ?",
      'Is your organisation not registered yet?');
  String get newOrgBody => _s(
      "L'inscription se fait en ligne. L'ONEFOP valide ensuite le compte, puis vous répondez à l'enquête.",
      'Registration is online. ONEFOP then approves the account, and you answer the survey.');
  String get newOrgAction => _s('Inscrire mon organisation', 'Register my organisation');
  String get staffNote => _s(
      "Agents de l'ONEFOP et des services déconcentrés : utilisez ce même formulaire de connexion.",
      'ONEFOP and field-office staff: use this same sign-in form.');
}

Future<void> _openWhatsApp(BuildContext context) async {
  final uri = Uri.https('wa.me', _supportWhatsappNumber);
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) throw Exception('launchUrl returned false');
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: CamColors.error,
      content: Text(context.l10n.portalWhatsappNotFound('+237 6 51 96 59 05')),
    ));
  }
}

class LoginPortalScreen extends ConsumerStatefulWidget {
  const LoginPortalScreen({super.key});

  @override
  ConsumerState<LoginPortalScreen> createState() => _LoginPortalScreenState();
}

class _LoginPortalScreenState extends ConsumerState<LoginPortalScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  int _tab = 0; // 0 = Connexion, 1 = Retrouver mon identifiant
  bool _obscure = true;
  bool _remember = true;
  bool _submitting = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_submitting) return;
    if (_emailCtrl.text.trim().isEmpty || _passwordCtrl.text.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(authProvider.notifier)
          .login(_emailCtrl.text.trim(), _passwordCtrl.text, remember: _remember);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _verify() async {
    if (_submitting || _codeCtrl.text.trim().isEmpty) return;
    setState(() => _submitting = true);
    try {
      await ref.read(authProvider.notifier).verifyTwoFactorCode(_codeCtrl.text.trim());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _cancelTwoFactor() {
    _codeCtrl.clear();
    ref.read(authProvider.notifier).cancelTwoFactorChallenge();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<dynamic>>(authProvider, (_, next) {
      if (next is AsyncData && next.value is User) {
        final user = next.value as User;
        if (user.mustChangePassword) {
          router.go('/change-password');
        } else if (isCompanyAwaitingApproval(user)) {
          router.go('/inscription-en-attente');
        } else {
          router.go('/home');
        }
      }
    });

    final t = _T.of(context);
    final authState = ref.watch(authProvider);
    final challenge = ref.watch(twoFactorChallengeProvider);
    // Busy only while the respondent's own sign-in or code is on its way —
    // not during the start-up session check, as on react-web, where
    // « Connexion… » appears only after « Se connecter » is pressed.
    final busy = _submitting;
    final err = authState.error;
    final String? error = authState.hasError && !busy
        ? (err is ApiException && err.message.trim().isNotEmpty
            ? err.message
            : (challenge != null
                ? context.l10n.portalTwoFactorCodeError
                : context.l10n.portalCredentialsError))
        : null;

    return CamAuthFrame(
      child: challenge != null
          ? _page(child: _twoFactor(t, busy, error))
          : _page(
              split: true,
              child: _signIn(t, busy, error),
              aside: _NewOrgAside(t: t),
            ),
    );
  }

  /// `.cam-auth-page`: the page under the masthead. [split] lays the card
  /// and the aside side by side from 821px, stacked below.
  Widget _page({required Widget child, Widget? aside, bool split = false}) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 820;
      final top = split ? CamSpace.s8 : CamSpace.s7;
      Widget body;
      if (aside == null) {
        body = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: CamSpace.containerCompact),
          child: child,
        );
      } else if (wide) {
        body = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: CamSpace.containerCompact, child: child),
              const SizedBox(width: CamSpace.s8),
              Expanded(
                child: Padding(padding: const EdgeInsets.only(top: 64), child: aside),
              ),
            ],
          ),
        );
      } else {
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [child, const SizedBox(height: CamSpace.s6), aside],
        );
      }
      return Padding(
        padding: EdgeInsets.fromLTRB(CamSpace.s4, top, CamSpace.s4, top),
        child: Align(alignment: Alignment.topCenter, child: body),
      );
    });
  }

  Widget _signIn(_T t, bool busy, String? error) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: CamSpace.s5),
          child: Semantics(
            header: true,
            child: Text(t.portalHeading,
                style: CamType.style(size: CamType.sizeXl, weight: FontWeight.w700)),
          ),
        ),
        CamAuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CamAuthTabs(
                labels: [t.tabLogin, t.tabForgot],
                active: _tab,
                onSelect: (i) => setState(() => _tab = i),
              ),
              if (_tab == 0) _loginForm(t, busy, error) else _ForgotIdPane(t: t, onSignIn: () => setState(() => _tab = 0)),
            ],
          ),
        ),
        _HelpLine(t: t),
      ],
    );
  }

  Widget _loginForm(_T t, bool busy, String? error) {
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CamAuthField(
            label: t.emailLabel,
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            autocorrect: false,
          ),
          CamAuthField(
            label: t.passwordLabel,
            controller: _passwordCtrl,
            obscure: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            autocorrect: false,
            onSubmitted: (_) => _login(),
            suffix: CamPasswordToggle(
              obscured: _obscure,
              onToggle: () => setState(() => _obscure = !_obscure),
              showLabel: t.showPassword,
              hideLabel: t.hidePassword,
            ),
          ),
          // `.sub-row`: stay signed in, forgotten password.
          Padding(
            padding: const EdgeInsets.only(top: 0, bottom: CamSpace.authBlockGap),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  onTap: () => setState(() => _remember = !_remember),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: CamSpace.choiceSize,
                        height: CamSpace.choiceSize,
                        child: Checkbox(
                          value: _remember,
                          onChanged: (v) => setState(() => _remember = v ?? false),
                          activeColor: CamColors.green,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: CamSpace.authCheckGap),
                      Text(t.rememberMe,
                          style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w500)),
                    ],
                  ),
                ),
                const SizedBox(width: CamSpace.s2),
                Flexible(
                  child: CamTextLink(
                    label: t.forgotPassword,
                    onTap: () => router.go('/forgot-password'),
                    style: CamType.style(
                        size: CamType.sizeXs, weight: FontWeight.w500, color: CamColors.greenDark),
                  ),
                ),
              ],
            ),
          ),
          if (error != null) CamAuthMessageBox(error),
          CamPrimaryButton(
            label: busy ? t.loggingIn : t.loginButton,
            onPressed: busy ? null : _login,
          ),
        ],
      ),
    );
  }

  Widget _twoFactor(_T t, bool busy, String? error) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CamAuthCard(
          footer: CamTextLink(
            label: t.cancelTwoFactor,
            onTap: _cancelTwoFactor,
            style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w600),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.twoFactorTitle,
                  textAlign: TextAlign.center,
                  style: CamType.style(
                      size: CamType.sizeLg, weight: FontWeight.w700, height: CamType.lineTight)),
              const SizedBox(height: CamSpace.s2),
              Text(t.twoFactorSubtitle,
                  textAlign: TextAlign.center,
                  style: CamType.style(
                      size: CamType.sizeSm, color: CamColors.textMuted, height: CamType.lineUi)),
              const SizedBox(height: CamSpace.s5),
              CamAuthField(
                label: t.verificationCode,
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 6,
                onSubmitted: (_) => _verify(),
              ),
              if (error != null) CamAuthMessageBox(error),
              CamPrimaryButton(
                label: busy ? t.verifying : t.validate,
                onPressed: busy ? null : _verify,
              ),
            ],
          ),
        ),
        _HelpLine(t: t),
      ],
    );
  }
}

/// `.help`: « Besoin d'aide ? WhatsApp … ».
class _HelpLine extends StatelessWidget {
  final _T t;
  const _HelpLine({required this.t});

  @override
  Widget build(BuildContext context) {
    final muted = CamType.style(size: CamType.sizeXs, color: CamColors.textMuted);
    return Padding(
      padding: const EdgeInsets.only(top: CamSpace.authBlockGap),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${t.needHelp} ', style: muted),
          CamTextLink(
            label: t.whatsapp,
            onTap: () => _openWhatsApp(context),
            style: CamType.style(
                size: CamType.sizeXs, weight: FontWeight.w600, color: CamColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// `.auth-aside`: the way in for an organisation with no account yet.
class _NewOrgAside extends StatelessWidget {
  final _T t;
  const _NewOrgAside({required this.t});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(CamSpace.s6),
      decoration: BoxDecoration(
        color: CamColors.surface,
        border: Border.all(color: CamColors.border),
        borderRadius: BorderRadius.circular(CamSpace.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(t.newOrgTitle,
                style: CamType.style(
                    family: CamType.serif,
                    size: 24,
                    weight: FontWeight.w500,
                    height: 1.25,
                    color: CamColors.official)),
          ),
          const SizedBox(height: CamSpace.s3),
          Text(t.newOrgBody,
              style: CamType.style(
                  size: CamType.sizeBase, height: 1.55, color: CamColors.textMuted)),
          const SizedBox(height: CamSpace.s3 + CamSpace.s2),
          CamSecondaryButton(
            label: t.newOrgAction,
            onPressed: () => router.go('/register'),
          ),
          const SizedBox(height: CamSpace.s3 + CamSpace.s2),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: CamSpace.s3),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: CamColors.border))),
            child: Text(t.staffNote,
                style: CamType.style(
                    size: CamType.sizeSm, height: 1.55, color: CamColors.textMuted)),
          ),
        ],
      ),
    );
  }
}

/// The « Retrouver mon identifiant » tab (react-web's forgot-ID pane).
class _ForgotIdPane extends ConsumerStatefulWidget {
  final _T t;
  final VoidCallback onSignIn;
  const _ForgotIdPane({required this.t, required this.onSignIn});

  @override
  ConsumerState<_ForgotIdPane> createState() => _ForgotIdPaneState();
}

class _ForgotIdPaneState extends ConsumerState<_ForgotIdPane> {
  final _name = TextEditingController();
  final _niu = TextEditingController();
  final _phone = TextEditingController();
  bool _loading = false;
  String? _error;
  String? _result;
  bool _copied = false;

  _T get t => widget.t;

  @override
  void dispose() {
    _name.dispose();
    _niu.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    if (_loading) return;
    if (_name.text.trim().isEmpty || _niu.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
      _copied = false;
    });
    try {
      final res = await ref.read(apiClientProvider).findIdentifier(
            companyName: _name.text.trim(),
            taxNumber: _niu.text.trim(),
            phone: _phone.text.trim(),
          );
      final id = res['establishmentId'] ?? res['matricule'] ?? res.toString();
      if (mounted) setState(() => _result = '$id');
    } catch (e) {
      final raw = e is ApiException ? e.message : '';
      final vague = raw.isEmpty ||
          raw.contains('Informations incorrectes') ||
          raw.contains('Incorrect information') ||
          raw.contains('Bad Request');
      if (mounted) setState(() => _error = vague ? t.identifierNotFound : raw);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy() async {
    final id = _result;
    if (id == null) return;
    await Clipboard.setData(ClipboardData(text: id));
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: CamSpace.s4),
          child: Text(t.forgotIntro,
              style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted, height: 1.5)),
        ),
        if (_result == null) ...[
          CamAuthField(
              label: t.companyName, controller: _name, textInputAction: TextInputAction.next),
          CamAuthField(
              label: t.taxNumber, controller: _niu, textInputAction: TextInputAction.next),
          CamAuthField(
            label: t.phone,
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _find(),
          ),
          if (_error != null) CamAuthMessageBox(_error!),
          CamPrimaryButton(
            label: _loading ? t.searching : t.tabForgot,
            onPressed: _loading ? null : _find,
          ),
        ] else
          Container(
            padding: const EdgeInsets.all(CamSpace.s4),
            decoration: BoxDecoration(
              color: CamColors.surfaceSubtle,
              border: Border.all(color: CamColors.green),
              borderRadius: BorderRadius.circular(CamSpace.radiusControl),
            ),
            child: Column(
              children: [
                Text(t.identifierResult,
                    style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
                const SizedBox(height: CamSpace.s2),
                SelectableText(
                  _result!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: CamType.sizeLg,
                    fontWeight: FontWeight.w700,
                    color: CamColors.greenDark,
                    letterSpacing: 1.08,
                  ),
                ),
                const SizedBox(height: CamSpace.s3),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: CamSpace.s2,
                  runSpacing: CamSpace.s2,
                  children: [
                    CamSecondaryButton(label: _copied ? t.copied : t.copy, onPressed: _copy),
                    CamPrimaryButton(
                      label: t.loginButton,
                      fullWidth: false,
                      onPressed: () {
                        setState(() => _result = null);
                        widget.onSignIn();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
