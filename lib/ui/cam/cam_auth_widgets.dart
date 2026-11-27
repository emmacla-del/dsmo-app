// lib/ui/cam/cam_auth_widgets.dart
// ══════════════════════════════════════════════════════════════
// The sign-in family's building blocks, ported from react-web's
// `.cam-auth-page` rules (src/app/globals.css): the card, the tab bar, a
// labelled field, the primary and secondary buttons, the error and success
// boxes and the help line. Same sizes and colours (cam_tokens.dart).
// ══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import 'cam_tokens.dart';

/// `.card` + `.card-body`: the transaction surface.
class CamAuthCard extends StatelessWidget {
  final Widget child;
  final Widget? footer;
  const CamAuthCard({super.key, required this.child, this.footer});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CamColors.surface,
        border: Border.all(color: CamColors.border),
        borderRadius: BorderRadius.circular(CamSpace.radiusLg),
        boxShadow: const [
          BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 2),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(CamSpace.authCardPad, CamSpace.authCardPad,
                CamSpace.authCardPad, CamSpace.authCardPadBottom),
            child: child,
          ),
          if (footer != null)
            Container(
              padding: const EdgeInsets.symmetric(
                  vertical: CamSpace.authFooterPadY, horizontal: CamSpace.authCardPad),
              decoration: const BoxDecoration(
                color: CamColors.surfaceSubtle,
                border: Border(top: BorderSide(color: CamColors.border)),
              ),
              alignment: Alignment.center,
              child: footer,
            ),
        ],
      ),
    );
  }
}

/// `.tabs` / `.tab`: text tabs, the active one green and underlined.
class CamAuthTabs extends StatelessWidget {
  final List<String> labels;
  final int active;
  final ValueChanged<int> onSelect;
  const CamAuthTabs(
      {super.key, required this.labels, required this.active, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: CamSpace.authTabGap),
      // One row, as react-web's flex tab bar: a long label wraps inside
      // its own tab rather than pushing the next tab to a second row.
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: CamSpace.authTabGap),
            Flexible(
              child: Semantics(
                selected: i == active,
                button: true,
                child: InkWell(
                  onTap: () => onSelect(i),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: CamSpace.authInset10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2,
                          color: i == active ? CamColors.green : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      labels[i],
                      style: CamType.style(
                        size: CamType.sizeBase,
                        weight: FontWeight.w600,
                        color: i == active ? CamColors.greenDark : CamColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.field`: a label over its input. The input carries the green field
/// border; focus thickens it and adds the soft focus ring.
class CamAuthField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final bool autocorrect;

  const CamAuthField({
    super.key,
    required this.label,
    required this.controller,
    this.obscure = false,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.maxLength,
    this.autocorrect = true,
  });

  @override
  State<CamAuthField> createState() => _CamAuthFieldState();
}

class _CamAuthFieldState extends State<CamAuthField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return Padding(
      padding: const EdgeInsets.only(bottom: CamSpace.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: CamSpace.fieldStackGap),
            child: Text(widget.label,
                style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w600)),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CamSpace.radiusControl),
              boxShadow: focused
                  ? [
                      BoxShadow(
                          color: CamColors.green.withValues(alpha: 0.15), spreadRadius: 3),
                    ]
                  : null,
            ),
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              obscureText: widget.obscure,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              autofillHints: widget.autofillHints,
              onSubmitted: widget.onSubmitted,
              maxLength: widget.maxLength,
              autocorrect: widget.autocorrect,
              enableSuggestions: widget.autocorrect,
              textCapitalization: TextCapitalization.none,
              style: CamType.style(size: CamType.sizeBase),
              cursorColor: CamColors.green,
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                filled: true,
                fillColor: CamColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 12, horizontal: CamSpace.s3),
                suffixIcon: widget.suffix,
                suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(CamSpace.radiusControl),
                  borderSide: const BorderSide(color: CamColors.green),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(CamSpace.radiusControl),
                  borderSide: const BorderSide(color: CamColors.green, width: 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.eye-toggle`: show or hide the password.
class CamPasswordToggle extends StatelessWidget {
  final bool obscured;
  final VoidCallback onToggle;
  final String showLabel;
  final String hideLabel;
  const CamPasswordToggle({
    super.key,
    required this.obscured,
    required this.onToggle,
    required this.showLabel,
    required this.hideLabel,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onToggle,
      tooltip: obscured ? showLabel : hideLabel,
      icon: Icon(obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20, color: CamColors.textMuted),
    );
  }
}

/// `.btn-primary`: the full-width green button.
class CamPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool fullWidth;
  const CamPrimaryButton(
      {super.key, required this.label, this.onPressed, this.fullWidth = true});

  @override
  Widget build(BuildContext context) {
    final button = Opacity(
      opacity: onPressed == null ? 0.65 : 1,
      child: Material(
        color: CamColors.green,
        borderRadius: BorderRadius.circular(CamSpace.radiusControl),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(CamSpace.radiusControl),
          hoverColor: CamColors.greenDark,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: CamSpace.s3, horizontal: CamSpace.s4),
              child: Center(
                widthFactor: fullWidth ? null : 1,
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: CamType.style(
                        size: CamType.sizeBase,
                        weight: FontWeight.w600,
                        color: CamColors.surface)),
              ),
            ),
          ),
        ),
      ),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// `.btn-secondary`: the outlined button.
class CamSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const CamSecondaryButton({super.key, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: CamColors.border),
          borderRadius: BorderRadius.circular(CamSpace.radiusControl),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(CamSpace.radiusControl),
          hoverColor: CamColors.surfaceSubtle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  vertical: CamSpace.authInset10, horizontal: CamSpace.s4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(label,
                        style: CamType.style(size: CamType.sizeBase, weight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.auth-error-box` / `.auth-success-box`.
class CamAuthMessageBox extends StatelessWidget {
  final String message;
  final bool success;
  const CamAuthMessageBox(this.message, {super.key, this.success = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: CamSpace.s3),
        padding: const EdgeInsets.symmetric(vertical: CamSpace.authInset10, horizontal: CamSpace.s3),
        decoration: BoxDecoration(
          color: success ? CamColors.successBg : CamColors.errorBg,
          border: Border.all(color: success ? CamColors.successBorder : CamColors.errorBorder),
          borderRadius: BorderRadius.circular(CamSpace.radiusControl),
        ),
        child: Text(message,
            style: CamType.style(
                size: CamType.sizeXs,
                color: success ? CamColors.greenDark : CamColors.error)),
      ),
    );
  }
}

/// A text link (`.forgot`, `.help a`, the back link).
class CamTextLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final TextStyle style;
  const CamTextLink({super.key, required this.label, this.onTap, required this.style});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(label, style: style),
        ),
      ),
    );
  }
}
