import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefixIcon,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.obscure = false,
    this.maxLength,
    this.maxLines = 1,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.autofillHints,
    this.textAlign,
    this.initialValue,
    this.focusNode,
    this.textDirection,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final bool obscure;
  final int? maxLength;
  final int maxLines;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextAlign? textAlign;
  final String? initialValue;
  final FocusNode? focusNode;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
              fontFamily: 'Yekan',
            ),
          ),
          const SizedBox(height: 7),
        ],
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          initialValue: initialValue,
          enabled: enabled,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          maxLength: maxLength,
          maxLines: maxLines,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          inputFormatters: inputFormatters,
          autofillHints: autofillHints,
          textAlign: textAlign ?? TextAlign.start,
          textDirection: textDirection ?? TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Yekan',
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: c.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            prefixIcon: prefixIcon == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(right: 14, left: 6),
                    child: Icon(prefixIcon, size: 20),
                  ),
            prefixIconConstraints: const BoxConstraints(minWidth: 44),
            suffixIcon: suffix == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: suffix),
            suffixIconConstraints: const BoxConstraints(minWidth: 44),
          ),
        ),
      ],
    );
  }
}

class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.hint = 'جستجو...',
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.readOnly = false,
    this.autofocus = false,
    this.onFilter,
    this.elevated = true,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final bool readOnly;
  final bool autofocus;
  final VoidCallback? onFilter;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: AppRadius.r16,
        border: Border.all(color: c.border),
        boxShadow: elevated && !c.isDark ? AppShadows.soft(context) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              readOnly: readOnly,
              autofocus: autofocus,
              onTap: onTap,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Yekan',
                fontSize: 13.5,
                color: c.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: hint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                prefixIcon:
                    Icon(Icons.search_rounded, color: c.textTertiary, size: 22),
                prefixIconConstraints: const BoxConstraints(minWidth: 46),
              ),
            ),
          ),
          if (onFilter != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Material(
                color: c.primary.withValues(alpha: 0.12),
                borderRadius: AppRadius.r12,
                child: InkWell(
                  borderRadius: AppRadius.r12,
                  onTap: onFilter,
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Icon(Icons.tune_rounded, size: 19, color: c.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: c.textSecondary,
            fontFamily: 'Yekan',
          ),
        ),
        const SizedBox(height: 7),
        DropdownButtonFormField<T>(
          initialValue: value,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          hint: hint == null
              ? null
              : Text(hint!,
                  style: TextStyle(fontSize: 13, color: c.textTertiary)),
          style: TextStyle(
            fontFamily: 'Yekan',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: c.textPrimary,
          ),
          dropdownColor: c.surface,
          borderRadius: AppRadius.r16,
          decoration: const InputDecoration(),
        ),
      ],
    );
  }
}
