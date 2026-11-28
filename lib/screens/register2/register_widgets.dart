// lib/screens/register2/register_widgets.dart
// The registration wizard's building blocks, ported from react-web
// (design/homepage-redesign): StepHeader, FormRow and the wizard's
// controls (`.cam-auth-page--wizard` rules in globals.css): 48px fields with
// a slate edge, the +237 prefix, choice rows, the step list (WizardStepList)
// and the Retour / Continuer foot.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show TextInputFormatter;

import '../../ui/cam/cam_tokens.dart';

abstract final class RegColors {
  static const fieldBorder = Color(0xFF8592A3); // --cam-register-field-border
  static const placeholder = Color(0xFF64748B);
  static const gold = Color(0xFFE8A020);
}

/// `.step-header`: « ÉTAPE 2 SUR 6 », the step's title, its subtitle.
class RegStepHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  const RegStepHeader({super.key, required this.eyebrow, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(bottom: CamSpace.s2),
              child: Text(eyebrow.toUpperCase(),
                  style: CamType.style(
                      size: CamType.sizeXs,
                      weight: FontWeight.w700,
                      letterSpacing: 0.78,
                      height: CamType.lineUi,
                      color: CamColors.green)),
            ),
          ),
          Semantics(
            header: true,
            child: Text(title,
                style: CamType.style(
                    family: CamType.serif,
                    size: (w * 0.025).clamp(28, 36).toDouble(),
                    weight: FontWeight.w700,
                    height: 1.15,
                    color: CamColors.official)),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: CamSpace.s3),
              child: Text(subtitle!,
                  style: CamType.style(size: 16, height: CamType.lineCopy, color: CamColors.slate600)),
            ),
        ],
      ),
    );
  }
}

/// `.field` (FormRow): the question, the control, then its hint or error.
class RegFieldRow extends StatelessWidget {
  final String label;
  final String? optionalLabel;
  final String? hint;
  final String? error;
  final Widget child;
  /// A cascade field whose parent is unanswered: the label greys.
  final bool gated;
  const RegFieldRow({
    super.key,
    required this.label,
    this.optionalLabel,
    this.hint,
    this.error,
    required this.child,
    this.gated = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: CamSpace.fieldStackGap),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: label),
              if (optionalLabel != null)
                TextSpan(
                    text: ' ($optionalLabel)',
                    style: const TextStyle(fontWeight: FontWeight.w400, color: CamColors.textMuted)),
            ]),
            style: CamType.style(
                size: CamType.sizeSm,
                weight: FontWeight.w700,
                height: 1.3,
                color: gated ? CamColors.textMuted : CamColors.official),
          ),
        ),
        child,
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: CamSpace.s1),
            child: Semantics(
              liveRegion: true,
              child: Text(error!,
                  style: CamType.style(
                      size: 13, weight: FontWeight.w600, height: CamType.lineUi, color: CamColors.error)),
            ),
          )
        else if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(hint!,
                style: CamType.style(size: CamType.sizeXs, height: CamType.lineUi, color: CamColors.slate600)),
          ),
      ],
    );
  }
}

InputDecoration regInputDecoration({
  required bool invalid,
  String? placeholder,
  Widget? prefix,
  Widget? suffix,
}) {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: CamColors.surface,
    hintText: placeholder,
    hintStyle: CamType.style(size: 16, color: RegColors.placeholder),
    contentPadding: const EdgeInsets.symmetric(horizontal: CamSpace.s3, vertical: 14),
    prefixIcon: prefix,
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    suffixIcon: suffix,
    enabledBorder: b(invalid ? CamColors.error : RegColors.fieldBorder),
    focusedBorder: b(invalid ? CamColors.error : CamColors.green, 1.5),
  );
}

/// A 48px text field (`.cam-form-flow input`), optionally with « +237 ».
class RegTextInput extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool invalid;
  final String? placeholder;
  final bool phone;
  final TextInputType? keyboardType;
  final List<String>? autofillHints;
  final FocusNode? focusNode;
  final bool obscure;
  final Widget? suffix;
  final List<TextInputFormatter>? inputFormatters;
  const RegTextInput({
    super.key,
    required this.controller,
    required this.onChanged,
    this.invalid = false,
    this.placeholder,
    this.phone = false,
    this.keyboardType,
    this.autofillHints,
    this.focusNode,
    this.obscure = false,
    this.suffix,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      obscureText: obscure,
      keyboardType: phone ? TextInputType.phone : keyboardType,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      autocorrect: false,
      style: CamType.style(size: 16),
      cursorColor: CamColors.green,
      decoration: regInputDecoration(
        invalid: invalid,
        placeholder: placeholder,
        suffix: suffix,
        prefix: phone
            ? Container(
                width: 68,
                height: 46,
                margin: const EdgeInsets.only(right: 14),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: CamColors.surfaceSubtle,
                  border: Border(right: BorderSide(color: RegColors.fieldBorder)),
                  borderRadius: BorderRadius.horizontal(left: Radius.circular(5)),
                ),
                child: Text('+237',
                    style: CamType.style(size: 16, weight: FontWeight.w700, color: CamColors.official)),
              )
            : null,
      ),
    );
  }
}

/// A dropdown with a blank first choice (`select` + BlankOption).
class RegSelect extends StatelessWidget {
  final String value;
  final List<(String, String)> options; // (value, label)
  final String placeholder;
  final ValueChanged<String> onChanged;
  final bool invalid;
  final bool enabled;
  const RegSelect({
    super.key,
    required this.value,
    required this.options,
    required this.placeholder,
    required this.onChanged,
    this.invalid = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final known = options.any((o) => o.$1 == value);
    return DropdownButtonFormField<String>(
      // Rebuilt when the value changes from outside (a draft, a type change).
      key: ValueKey(known ? value : ''),
      initialValue: known ? value : null,
      isExpanded: true,
      decoration: regInputDecoration(invalid: invalid).copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: CamSpace.s3, vertical: 13),
      ),
      hint: Text(placeholder, style: CamType.style(size: 16, color: RegColors.placeholder)),
      style: CamType.style(size: 16),
      icon: const Icon(Icons.expand_more, color: CamColors.slate600),
      onChanged: enabled ? (v) => onChanged(v ?? '') : null,
      items: [
        for (final (v, l) in options)
          DropdownMenuItem(value: v, child: Text(l, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

/// `.entity-type-option` / `.choice-option`: one radio row.
class RegChoiceRow extends StatelessWidget {
  final String label;
  final String? hint;
  final bool selected;
  final bool invalid;
  final VoidCallback onTap;
  /// As wide as its label (`.choice-list--inline`), not the whole row.
  final bool compact;
  const RegChoiceRow({
    super.key,
    required this.label,
    this.hint,
    required this.selected,
    this.invalid = false,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: CamSpace.s2, horizontal: CamSpace.s4),
          decoration: BoxDecoration(
            color: selected ? CamColors.primaryTint : CamColors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: invalid
                  ? CamColors.error
                  : selected
                      ? CamColors.green
                      : RegColors.fieldBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max, children: [
            Container(
              width: CamSpace.choiceSize,
              height: CamSpace.choiceSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? CamColors.green : CamColors.slate600, width: 1.5),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: CamColors.green))
                  : null,
            ),
            const SizedBox(width: CamSpace.s3),
            Flexible(
              fit: compact ? FlexFit.loose : FlexFit.tight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: CamType.style(size: CamType.sizeSm, height: CamType.lineCopy)),
                  if (hint != null)
                    Padding(
                      padding: const EdgeInsets.only(top: CamSpace.s1),
                      child: Text(hint!, style: CamType.style(size: CamType.sizeXs, color: CamColors.slate600)),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// `.field-status`: « ✓ Disponible », « Un compte existe déjà… ».
class RegFieldStatus extends StatelessWidget {
  final String text;
  final Color color;
  final List<Widget> actions;
  const RegFieldStatus(this.text, {super.key, required this.color, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: CamSpace.s1),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Text(text, style: CamType.style(size: CamType.size3xs, weight: FontWeight.w600, color: color)),
          ...actions,
        ],
      ),
    );
  }
}

/// One step of the list (WizardStepList item).
class RegRailStep {
  final int marker;
  final String name;
  final String state; // done | current | currentComplete | inProgress | locked
  final String stateLabel;
  final String? detail;
  final VoidCallback onSelect;
  const RegRailStep(this.marker, this.name, this.state, this.stateLabel, this.detail, this.onSelect);
}

/// The step list with « Progression — n sur 6 terminées » and its bar.
class RegStepList extends StatelessWidget {
  final String progressLabel;
  final String progressCount;
  final double progress;
  final List<RegRailStep> steps;
  final Widget foot;
  const RegStepList({
    super.key,
    required this.progressLabel,
    required this.progressCount,
    required this.progress,
    required this.steps,
    required this.foot,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Text(progressLabel,
              style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w700, color: CamColors.official)),
          const Spacer(),
          Text(progressCount, style: CamType.style(size: CamType.sizeXs, color: CamColors.slate600)),
        ]),
        const SizedBox(height: CamSpace.s2),
        Semantics(
          label: progressLabel,
          value: '${(progress * 100).round()}%',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: const Color(0xFFEEF2F6),
              color: CamColors.green,
            ),
          ),
        ),
        const SizedBox(height: CamSpace.s5),
        for (final s in steps) _StepRow(step: s),
        const SizedBox(height: CamSpace.s5),
        Container(
          padding: const EdgeInsets.only(top: CamSpace.s4),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: CamColors.border))),
          child: foot,
        ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  final RegRailStep step;
  const _StepRow({required this.step});

  @override
  Widget build(BuildContext context) {
    final s = step.state;
    final current = s == 'current' || s == 'currentComplete';
    final (Color border, Color fill, Color fg, double width, bool dashed) = switch (s) {
      'done' => (CamColors.green, CamColors.green, CamColors.surface, 2.0, false),
      'current' || 'currentComplete' => (CamColors.green, CamColors.surface, CamColors.green, 2.0, false),
      'inProgress' => (CamColors.green, CamColors.surface, CamColors.slate600, 2.0, true),
      _ => (CamColors.surfaceSubtle, CamColors.surfaceSubtle, CamColors.slate600, 2.0, false),
    };
    return Semantics(
      button: true,
      selected: current,
      label: [step.name, step.stateLabel, if (step.detail != null) step.detail!].join(' — '),
      excludeSemantics: true,
      child: InkWell(
        onTap: step.onSelect,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: dashed ? null : Border.all(color: border, width: width),
                ),
                foregroundDecoration: dashed
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: border, width: width, style: BorderStyle.solid),
                      )
                    : null,
                alignment: Alignment.center,
                child: s == 'done'
                    ? const Icon(Icons.check, size: 14, color: CamColors.surface)
                    : Text('${step.marker}',
                        style: CamType.style(size: CamType.sizeXs, weight: FontWeight.w600, color: fg)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(step.name,
                        style: CamType.style(
                          size: current ? CamType.sizeBase : CamType.sizeBase,
                          weight: current || s == 'done' ? FontWeight.w700 : FontWeight.w400,
                          height: CamType.lineUi,
                          color: current
                              ? CamColors.green
                              : s == 'done'
                                  ? CamColors.official
                                  : CamColors.slate600,
                        )),
                    if (step.detail != null && step.detail!.isNotEmpty)
                      Text(step.detail!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CamType.style(size: CamType.sizeXs, color: CamColors.textMuted)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// `.admin-section-header`: a group's title in step 3.
class RegGroupHeader extends StatelessWidget {
  final String title;
  final bool first;
  const RegGroupHeader(this.title, {super.key, this.first = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: first ? 0 : CamSpace.s4),
        child: Semantics(
          header: true,
          child: Text(title,
              style: CamType.style(
                  size: CamType.sizeLg, weight: FontWeight.w700, height: CamType.lineTitle, color: CamColors.text)),
        ),
      );
}

/// `<details class="optional-details">`: one closed line, then its fields.
class RegDisclosure extends StatelessWidget {
  final String summary;
  final bool open;
  final ValueChanged<bool> onToggle;
  final Widget child;
  const RegDisclosure({
    super.key,
    required this.summary,
    required this.open,
    required this.onToggle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: () => onToggle(!open),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: CamSpace.s2),
                child: Row(children: [
                  Icon(open ? Icons.arrow_drop_down : Icons.arrow_right, size: 22, color: CamColors.text),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(summary,
                        style: CamType.style(
                            size: CamType.sizeSm, weight: FontWeight.w600, height: CamType.lineUi)),
                  ),
                ]),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(top: CamSpace.s2),
              child: child,
            ),
        ],
      );
}

/// A date answer (`input type="date"`): the stored DD/MM/YYYY, and the
/// calendar on tap.
class RegDateInput extends StatelessWidget {
  final String value; // DD/MM/YYYY or ''
  final ValueChanged<String> onChanged;
  final bool invalid;
  final FocusNode? focusNode;
  final String placeholder;
  const RegDateInput({
    super.key,
    required this.value,
    required this.placeholder,
    required this.onChanged,
    this.invalid = false,
    this.focusNode,
  });

  Future<void> _pick(BuildContext context) async {
    final iso = dateForCalendarValue(value);
    final now = DateTime.now();
    final initial = iso ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    onChanged('${two(picked.day)}/${two(picked.month)}/${picked.year}');
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: focusNode,
        child: InkWell(
          onTap: () => _pick(context),
          child: InputDecorator(
            isEmpty: value.isEmpty,
            decoration: regInputDecoration(
              invalid: invalid,
              placeholder: placeholder,
              suffix: const Icon(Icons.calendar_today_outlined, size: 20, color: CamColors.slate600),
            ),
            child: Text(value, style: CamType.style(size: 16)),
          ),
        ),
      );
}

/// DD/MM/YYYY as a date, or null.
DateTime? dateForCalendarValue(String v) {
  final m = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(v);
  if (m == null) return null;
  return DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
}
