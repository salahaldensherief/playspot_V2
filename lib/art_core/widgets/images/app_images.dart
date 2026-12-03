import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:photo_view/photo_view.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/cache/app_cache_manager.dart';
import '../../theme/play_spot_theme.dart';
import 'image_decode_size.dart';

class AppImage extends StatelessWidget {
  /// The URL or path of the image (e.g., HTTP URL, asset path, or file path).
  final String urlImg;

  /// Optional height of the image.
  final double? height;

  /// Optional width of the image.
  final double? width;

  /// Widget to display if the image fails to load.
  final Widget? errorWidget;

  /// Widget to display while the image is loading.
  final Widget? placeholderWidget;

  /// How the image should be inscribed into the available space.
  final BoxFit fit;

  /// Border radius for the image container.
  final double borderRadius;

  /// Optional border color for the error or placeholder container.
  final Color? borderColor;

  /// Optional color filter to apply to the image.
  final Color? color;

  /// Optional background color for the image container.
  final Color? backgroundColor;

  /// Optional shape of the image container (e.g., circle or rectangle).
  final BoxShape? boxShape;

  /// Enable zoom functionality when tapping the image.
  final bool enableZoom, useFirstNameIfError, useLogo60IXIfError;

  /// Minimum scale for zooming.
  final double minScale;

  /// Maximum scale for zooming.
  final double maxScale;

  /// Initial scale when zoomed.
  final double initialScale;

  final String? errorImagePath, nameIfError;

  const AppImage({
    super.key,
    this.urlImg = '',
    this.height,
    this.width,
    this.errorWidget,
    this.placeholderWidget,
    this.fit = BoxFit.contain,
    this.borderRadius = 8.0,
    this.borderColor,
    this.color,
    this.boxShape,
    this.errorImagePath,
    this.nameIfError,
    this.enableZoom = false,
    this.useFirstNameIfError = false,
    this.useLogo60IXIfError = false,
    this.minScale = 0.8,
    this.maxScale = 3.0,
    this.initialScale = 1.0,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        color: backgroundColor,
        width: width,
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cacheWidth = imageDecodeWidth(
              width,
              MediaQuery.devicePixelRatioOf(context),
              fallbackWidth: constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : null,
            );
            final image = _buildImageBasedOnSource(cacheWidth: cacheWidth);
            return enableZoom
                ? GestureDetector(
                    onTap: () => _showZoomDialog(context),
                    child: image,
                  )
                : image;
          },
        ),
      ),
    );
  }

  /// Shows a dialog with zoomable image only
  void _showZoomDialog(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, anim1, anim2) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            PhotoView.customChild(
              minScale: PhotoViewComputedScale.contained * minScale,
              maxScale: PhotoViewComputedScale.covered * maxScale,
              initialScale: PhotoViewComputedScale.contained * initialScale,
              backgroundDecoration: const BoxDecoration(color: Colors.black),
              child: PhotoViewGestureDetectorScope(
                axis: Axis.vertical,
                child: GestureDetector(
                  onVerticalDragUpdate: (details) {},
                  onVerticalDragEnd: (details) {
                    final velocity = details.primaryVelocity;
                    if (velocity != null && velocity > 200) {
                      Navigator.pop(context);
                    }
                  },
                  child: Hero(tag: 'image', child: _getImageWidget()),
                ),
              ),
            ),
            Positioned(
              top: 60,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
      transitionBuilder: (context, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            scale: Tween<double>(
              begin: 0.8,
              end: 1.0,
            ).animate(CurvedAnimation(parent: anim1, curve: Curves.easeOut)),
            child: child,
          ),
        );
      },
    );
  }

  Widget _getImageWidget() {
    final cleanUrl = urlImg.trim();
    if (cleanUrl.isEmpty || cleanUrl == 'null') {
      return _buildError();
    } else if (cleanUrl.startsWith('http')) {
      return _buildNetworkImage();
    } else if (cleanUrl.startsWith('assets')) {
      return Image.asset(cleanUrl, fit: BoxFit.contain);
    } else if (kIsWeb) {
      return _buildNetworkImage();
    } else {
      return Image.file(File(cleanUrl), fit: BoxFit.contain);
    }
  }

  /// Determines the image source and delegates to the appropriate builder.
  Widget _buildImageBasedOnSource({int? cacheWidth}) {
    final cleanUrl = urlImg.trim();
    if (cleanUrl.isEmpty || cleanUrl == 'null') {
      return _buildError();
    }
    if (cleanUrl.startsWith('http')) {
      return _buildNetworkImage(cacheWidth: cacheWidth);
    }
    return _buildLocalImage();
  }

  /// Builds the network image using CachedNetworkImage with 7-day disk cache.
  Widget _buildNetworkImage({int? cacheWidth}) {
    final cleanUrl = urlImg.trim();
    if (cleanUrl.isEmpty || cleanUrl == 'null') {
      return _buildError();
    }
    return CachedNetworkImage(
      imageUrl: cleanUrl,
      cacheManager: AppCacheManager.instance,
      width: width,
      height: height,
      fit: fit,
      color: color,
      placeholder: (_, _) => placeholderWidget ?? _buildPlaceholder(),
      errorWidget: (_, _, _) => errorWidget ?? _buildError(),
      fadeInDuration: const Duration(milliseconds: 300),
      fadeOutDuration: const Duration(milliseconds: 200),
      memCacheWidth: cacheWidth,
    );
  }

  /// Builds the local image (asset or file) based on the path.
  Widget _buildLocalImage({String? path}) {
    final isAsset =
        urlImg.startsWith('assets') || (path?.startsWith('assets') ?? false);
    if (!isAsset && kIsWeb) {
      return _buildNetworkImage();
    }
    final imageWidget = isAsset
        ? Image.asset(
            path ?? urlImg,
            width: width,
            height: height,
            fit: fit,
            color: color,
            errorBuilder: (_, _, _) => errorWidget ?? _buildError(),
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                child: child,
              );
            },
          )
        : Image.file(
            File(urlImg),
            width: width,
            height: height,
            fit: fit,
            color: color,
            errorBuilder: (_, _, _) => errorWidget ?? _buildError(),
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                child: child,
              );
            },
          );
    return imageWidget;
  }

  /// Builds a shimmer placeholder while the image loads.
  Widget _buildPlaceholder() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: boxShape == BoxShape.circle
              ? null
              : BorderRadius.circular(borderRadius),
          shape: boxShape ?? BoxShape.rectangle,
        ),
      ),
    );
  }

  /// Builds an error widgets if the image fails to load or the URL is invalid.
  Widget _buildError() {
    final customError = errorWidget;
    if (customError != null) {
      return customError;
    }
    if (useLogo60IXIfError) {
      return Icon(TablerIcons.device_gamepad, weight: width, color: color);
    }
    if (useFirstNameIfError) {
      return _buildImageForFirstName();
    }
    final fallbackPath = errorImagePath;
    if (fallbackPath != null && fallbackPath.isNotEmpty) {
      return Image.asset(
        fallbackPath,
        width: width,
        height: height,
        fit: fit,
        color: color,
        errorBuilder: (_, _, _) => _buildDefaultErrorContainer(),
      );
    }
    return _buildDefaultErrorContainer();
  }

  Widget _buildDefaultErrorContainer() {
    return Container(
      height: height,
      width: width,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            borderColor?.withAlpha(64) ??
            Colors.grey.withAlpha((255 * 0.25).round()),
        borderRadius: boxShape == BoxShape.circle
            ? null
            : BorderRadius.circular(borderRadius),
        shape: boxShape ?? BoxShape.rectangle,
      ),
      child: FittedBox(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
          size: (height ?? 150) * 0.3,
        ),
      ),
    );
  }

  Widget _buildImageForFirstName() {
    final isCircle = boxShape == BoxShape.circle;
    final fallbackName = nameIfError;
    return Container(
      height: height,
      width: width,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            borderColor?.withAlpha(64) ??
            Colors.grey.withAlpha((255 * 0.25).round()),
        borderRadius: isCircle ? null : BorderRadius.circular(borderRadius),
        shape: boxShape ?? BoxShape.rectangle,
      ),
      child: FittedBox(
        child: Builder(
          builder: (context) => AppText(
            text: fallbackName == null || fallbackName.isEmpty
                ? "G"
                : fallbackName.substring(0, 1).toUpperCase(),
            style: TextStyle(
              color: PlaySpotColors.of(context).accent,
              fontWeight: FontWeight.w600,
              fontSize: 20.sp,
            ),
          ),
        ),
      ),
    );
  }
}
