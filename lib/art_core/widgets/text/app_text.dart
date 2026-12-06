import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';

import '../../extension/global_extensions.dart';
import '../../theme/play_spot_theme.dart';
import 'font_manager.dart';

/// Seven-step typographic scale for [AppText] named constructors.
enum AppTextVariant {
  caption(11, FontWeight.w400, 1.35),
  label(12, FontWeight.w500, 1.35),
  body(14, FontWeight.w400, 1.4),
  bodyStrong(14, FontWeight.w600, 1.4),
  subheading(16, FontWeight.w600, 1.35),
  heading(20, FontWeight.w700, 1.25),
  display(28, FontWeight.w700, 1.2);

  final double fontSize;
  final FontWeight fontWeight;
  final double height;

  const AppTextVariant(this.fontSize, this.fontWeight, this.height);
}

class AppText extends StatefulWidget {
  final String text;
  final String? fontFamily;
  final double? fontSize;
  final double? height;
  final Color? color;
  final FontWeight? fontWeight;
  final int? maxLines;
  final TextAlign? textAlign;
  final TextDecoration? textDecoration;
  final TextOverflow? overflow;
  final double? textSizeFactor;
  final double? textSizePercentage;
  final TextStyle? style;
  final void Function()? onTap;
  final List<Shadow> shadows;
  final bool showAllTextOnTap;
  final TextDirection? textDirection;
  final String? showMoreText;
  final String? showLessText;
  final TextStyle? showMoreStyle;
  final double? letterSpacing;
  final AppTextVariant? variant;

  const AppText({
    super.key,
    required this.text,
    this.onTap,
    this.fontSize,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
    this.variant,
  });

  const AppText.caption({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.caption,
       fontSize = 11;

  const AppText.label({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.label,
       fontSize = 12;

  const AppText.body({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.body,
       fontSize = 14;

  const AppText.bodyStrong({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.bodyStrong,
       fontSize = 14;

  const AppText.subheading({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.subheading,
       fontSize = 16;

  const AppText.heading({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.heading,
       fontSize = 20;

  const AppText.display({
    super.key,
    required this.text,
    this.onTap,
    this.height,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.textAlign,
    this.textDecoration,
    this.fontFamily,
    this.overflow,
    this.textSizeFactor,
    this.textSizePercentage,
    this.style,
    this.shadows = const [],
    this.showAllTextOnTap = false,
    this.textDirection,
    this.showMoreText,
    this.showLessText,
    this.showMoreStyle,
    this.letterSpacing,
  }) : variant = AppTextVariant.display,
       fontSize = 28;

  /// Resolves the effective [TextStyle] for [context] via [FontsManager].
  static TextStyle getStyle({
    required BuildContext context,
    double? fontSize,
    Color? color,
    FontWeight? fontWeight,
    double? height,
    String? fontFamily,
    double? letterSpacing,
    TextDecoration? textDecoration,
    List<Shadow>? shadows,
    TextStyle? baseStyle,
  }) {
    return FontsManager.getStyle(
      context: context,
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      height: height,
      fontFamily: fontFamily,
      letterSpacing: letterSpacing,
      textDecoration: textDecoration,
      shadows: shadows,
      baseStyle: baseStyle,
    );
  }

  @override
  State<AppText> createState() => _AppTextState();
}

class _AppTextState extends State<AppText> {
  bool _showAll = false;

  void _handleTap() {
    if (widget.showAllTextOnTap) {
      setState(() {
        _showAll = !_showAll;
      });
    }
    widget.onTap?.call();
  }

  TextStyle _getTextStyle() {
    final activeVariant = widget.variant;
    return AppText.getStyle(
      context: context,
      fontSize: activeVariant?.fontSize ?? widget.fontSize,
      color: widget.color,
      fontWeight: widget.fontWeight ?? activeVariant?.fontWeight,
      height: widget.height ?? activeVariant?.height,
      fontFamily: widget.fontFamily,
      letterSpacing: widget.letterSpacing,
      textDecoration: widget.textDecoration,
      shadows: widget.shadows,
      baseStyle: widget.style,
    );
  }

  bool _isTextOverflowing(
    String text,
    TextStyle style,
    int maxLines,
    double maxWidth,
  ) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: maxLines,
      textDirection: widget.textDirection ?? _getTextDirection(),
    );
    textPainter.layout(maxWidth: maxWidth);
    return textPainter.didExceedMaxLines;
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = _getTextStyle();
    final displayText = widget.text.isNotNullOrEmptyX ? widget.text : "";

    final maxLines = widget.maxLines;
    if (widget.showAllTextOnTap && maxLines != null) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final isOverflowing = _isTextOverflowing(
            displayText,
            textStyle,
            maxLines,
            constraints.maxWidth,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: _handleTap,
                child: Text(
                  displayText,
                  style: textStyle,
                  maxLines: _showAll ? null : widget.maxLines,
                  overflow: _showAll
                      ? TextOverflow.visible
                      : (widget.overflow ?? TextOverflow.ellipsis),
                  textAlign: widget.textAlign ?? TextAlign.start,
                  textDirection: widget.textDirection,
                ),
              ),

              if (isOverflowing) ...[
                SizedBox(height: 2.h),
                GestureDetector(
                  onTap: _handleTap,
                  child: Text(
                    _showAll
                        ? (widget.showLessText ?? AppStrings.showLess)
                        : (widget.showMoreText ?? AppStrings.showMore),
                    style:
                        widget.showMoreStyle ??
                        textStyle.copyWith(
                          color: PlaySpotColors.of(context).accent,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.underline,
                          decorationThickness: 0.5,
                        ),
                    textAlign: widget.textAlign ?? TextAlign.start,
                  ),
                ),
              ],
            ],
          );
        },
      );
    }

    return InkWell(
      onTap: widget.onTap,
      child: Text(
        displayText,
        style: textStyle,
        maxLines: widget.maxLines,
        overflow: widget.maxLines != null
            ? (widget.overflow ?? TextOverflow.ellipsis)
            : widget.overflow,
        textAlign: widget.textAlign ?? TextAlign.start,
        textDirection: widget.textDirection,
      ),
    );
  }

  TextDirection _getTextDirection() {
    final explicitDirection = widget.textDirection;
    if (explicitDirection != null) {
      return explicitDirection;
    }

    if (widget.text.isEmpty) {
      return TextDirection.ltr;
    }

    int checkedLetters = 0;
    int arabicCount = 0;

    for (final rune in widget.text.runes) {
      // تجاهل المسافات والأرقام والرموز
      if ((rune >= 0x0041 && rune <= 0x005A) || // A-Z
          (rune >= 0x0061 && rune <= 0x007A) || // a-z
          (rune >= 0x0600 && rune <= 0x06FF) || // Arabic
          (rune >= 0xFB50 && rune <= 0xFDFF) || // Arabic Presentation Forms-A
          (rune >= 0xFE70 && rune <= 0xFEFF)) {
        // Arabic Presentation Forms-B

        checkedLetters++;

        // لو الحرف عربي
        if ((rune >= 0x0600 && rune <= 0x06FF) ||
            (rune >= 0xFB50 && rune <= 0xFDFF) ||
            (rune >= 0xFE70 && rune <= 0xFEFF)) {
          arabicCount++;
        }

        // وقف بعد 3 حروف
        if (checkedLetters == 3) break;
      }
    }

    // لو حرف واحد على الأقل عربي من أول 3
    return arabicCount > 0 ? TextDirection.rtl : TextDirection.ltr;
  }
}
