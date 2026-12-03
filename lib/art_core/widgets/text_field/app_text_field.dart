import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../assets_manager.dart';
import '../../theme/play_spot_theme.dart';
import '../svg_icon/svg_icon_widget.dart';

class AppTextField extends StatefulWidget {
  final TextEditingController? controller;
  final String? initialText;
  final Function(String)? onChanged;
  final String? errorText;
  final String? label;
  final String? hint;
  final TextStyle? hintStyle, textInputStyle, textStyle, labelStyle;
  final bool isSelectable;
  final bool readOnly;
  final int? maxLines, maxLength, minLines;
  final String? Function(String?)? validator;
  final bool isPassword, isRequired;
  final TextInputType? textInputType;
  final TextInputAction? textInputAction;
  final Widget? suffixIcon;
  final IconData? prefixIcon;
  final VoidCallback? onTap;
  final Color? fillColor;
  final bool filled;
  final bool enableBorder;
  final EdgeInsetsGeometry? contentPadding;
  final EdgeInsetsGeometry? margin;
  final List<BoxShadow>? boxShadow;
  final List<TextInputFormatter>? inputFormatters;
  final String? hintIcon;
  final double? borderRadius;

  const AppTextField({
    super.key,
    this.readOnly = false,
    this.boxShadow,
    this.minLines = 1,
    this.maxLines = 1,
    this.onTap,
    this.hint,
    this.label,
    this.textInputType,
    this.textInputAction,
    this.suffixIcon,
    this.prefixIcon,
    this.isPassword = false,
    this.isRequired = false,
    this.validator,
    this.onChanged,
    this.errorText,
    this.initialText,
    this.borderRadius,
    this.hintStyle,
    this.isSelectable = false,
    this.controller,
    this.maxLength,
    this.fillColor,
    this.filled = true,
    this.enableBorder = true,
    this.contentPadding,
    this.textInputStyle,
    this.textStyle,
    this.labelStyle,
    this.margin,
    this.inputFormatters,
    this.hintIcon,
  });

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool obscureText;

  @override
  void initState() {
    super.initState();
    obscureText = widget.isPassword;
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null;
    final colors = PlaySpotColors.of(context);
    final labelText = widget.label;
    final hintIconPath = widget.hintIcon;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText != null) ...[
          Padding(
            padding: EdgeInsetsDirectional.only(start: 2.w, end: 2.w),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: AppText(
                    text: labelText,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style:
                        widget.labelStyle ??
                        TextStyle(
                          fontSize: 11.5.sp,
                          color: hasError
                              ? colors.danger
                              : colors.inkSecondary,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                  ),
                ),
                if (widget.isRequired) ...[
                  SizedBox(width: 3.w),
                  AppText(
                    text: '*',
                    style: TextStyle(
                      color: colors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 6.h),
        ],
        Container(
          margin: widget.margin ?? EdgeInsets.zero,
          decoration: widget.boxShadow == null
              ? null
              : BoxDecoration(boxShadow: widget.boxShadow),
          child: TextFormField(
            inputFormatters: widget.inputFormatters,
            controller: widget.controller,
            initialValue: widget.initialText,
            textAlign: TextAlign.start,
            readOnly: widget.readOnly,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            maxLength: widget.maxLength,
            obscureText: obscureText,
            keyboardType: widget.textInputType,
            textInputAction: widget.textInputAction,
            onChanged: widget.onChanged,
            validator: widget.validator,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            onTap: widget.onTap,
            scrollPadding: EdgeInsets.zero,
            onTapOutside: (event) =>
                FocusManager.instance.primaryFocus?.unfocus(),
            style:
                widget.textInputStyle ??
                widget.textStyle ??
                TextStyle(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w600,
                  color: colors.ink,
                ),
            cursorColor: colors.accent,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: hintIconPath != null
                  ? Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: 12.w,
                        end: 8.w,
                      ),
                      child: SvgIconWidget(
                        path: hintIconPath,
                        color: colors.inkMuted,
                      ),
                    )
                  : widget.prefixIcon != null
                  ? Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: 12.w,
                        end: 8.w,
                      ),
                      child: Icon(
                        widget.prefixIcon,
                        size: 18.sp,
                        color: colors.inkMuted,
                      ),
                    )
                  : null,
              prefixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      onPressed: () =>
                          setState(() => obscureText = !obscureText),
                      icon: SvgIconWidget(
                        path: obscureText
                            ? AssetsManager.eyeOff
                            : AssetsManager.eye,
                        color: colors.inkSecondary,
                      ),
                    )
                  : widget.suffixIcon,
              hintText: widget.hint,
              hintStyle:
                  widget.hintStyle ??
                  TextStyle(
                    fontSize: 12.5.sp,
                    color: colors.inkMuted,
                    fontWeight: FontWeight.w400,
                  ),
              fillColor: widget.filled
                  ? (widget.fillColor ?? colors.surfaceSubtle)
                  : null,
              filled: widget.filled,
              border: _outlineBorder(colors.border),
              enabledBorder: _outlineBorder(colors.border),
              focusedBorder: _outlineBorder(
                colors.isDark ? colors.secondaryAccent : colors.accent,
                width: 1.4,
              ),
              errorBorder: _outlineBorder(colors.danger),
              focusedErrorBorder: _outlineBorder(
                colors.danger,
                width: 1.4,
              ),
              disabledBorder: _outlineBorder(colors.border),
              contentPadding:
                  widget.contentPadding ??
                  EdgeInsets.symmetric(
                    vertical: 12.h,
                    horizontal: 14.w,
                  ),
              helperText: widget.validator == null ? null : ' ',
              helperStyle: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
              errorText: widget.errorText,
              errorStyle: TextStyle(
                color: colors.danger,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  InputBorder _outlineBorder(Color color, {double width = 1.0}) {
    if (!widget.enableBorder) return InputBorder.none;
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(widget.borderRadius ?? 13.r),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
