import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_menu_spec.dart';
import 'package:acafe_customer/features/kiosk/providers/kiosk_auth_provider.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_tap.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_trimmed_image.dart';
import 'package:acafe_customer/features/splash/providers/splash_provider.dart';
import 'package:acafe_customer/utill/styles.dart';

/// Landscape category rail — Figma 2780:275 "side panel": a rounded, outlined
/// panel holding a scrolling list of categories (small uncropped image, label
/// under it); the selected one gets a black outline.
///
/// Data, selection and the image rule (shown unless the device is
/// picture-less) are unchanged. The logo and logout live in the header.
class LandscapeCategoryRail extends StatelessWidget {
  final double s;
  final void Function(int id) onSelect;

  const LandscapeCategoryRail({
    super.key,
    required this.s,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final bool showImages = context.watch<KioskAuthProvider>().showImages;
    final splash = Provider.of<SplashProvider>(context, listen: false);
    final String? base = splash.baseUrls?.categoryImageUrl;
    final BorderRadius radius =
        BorderRadius.circular(LandscapeMenuSpec.railRadius * s);

    return Container(
      width: LandscapeMenuSpec.railWidth * s,
      decoration: BoxDecoration(
        color: LandscapeMenuSpec.surface,
        borderRadius: radius,
        border: Border.all(
            color: LandscapeMenuSpec.railBorder,
            width: LandscapeMenuSpec.railBorderWidth * s),
      ),
      clipBehavior: Clip.antiAlias,
      child: Consumer<CategoryProvider>(
        builder: (context, category, _) {
          final categories = category.categoryList;
          if (categories == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView.separated(
            padding: EdgeInsets.all(LandscapeMenuSpec.railInset * s),
            itemCount: categories.length,
            separatorBuilder: (_, __) =>
                SizedBox(height: LandscapeMenuSpec.railItemGap * s),
            itemBuilder: (context, index) {
              final c = categories[index];
              final String? img = (showImages &&
                      base != null &&
                      (c.image ?? '').trim().isNotEmpty)
                  ? '$base/${c.image}'
                  : null;
              return _RailItem(
                s: s,
                name: c.name ?? '',
                imageUrl: img,
                showImage: showImages,
                selected: '${c.id}' == category.selectedSubCategoryId,
                onTap: () => onSelect(c.id!),
              );
            },
          );
        },
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final double s;
  final String name;
  final String? imageUrl;
  final bool showImage;
  final bool selected;
  final VoidCallback onTap;

  const _RailItem({
    required this.s,
    required this.name,
    required this.imageUrl,
    required this.showImage,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Widget label = SizedBox(
      width: LandscapeMenuSpec.railLabelWidth * s,
      child: Text(
        name.toUpperCase(),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: loewBold.copyWith(
          fontSize: 11.5 * s,
          height: 1,
          letterSpacing: 0,
          color: Colors.black,
        ),
      ),
    );

    return KioskTap(
      onTap: onTap,
      // The outline is painted over the item, so selecting never shifts it.
      child: Container(
        height: (showImage
                ? LandscapeMenuSpec.railItemHeight
                : LandscapeMenuSpec.railItemTextOnlyHeight) *
            s,
        foregroundDecoration: selected
            ? BoxDecoration(
                borderRadius:
                    BorderRadius.circular(LandscapeMenuSpec.railItemRadius * s),
                border: Border.all(color: Colors.black, width: 1.5 * s),
              )
            : null,
        child: showImage
            ? Column(
                children: [
                  SizedBox(height: LandscapeMenuSpec.railImageTop * s),
                  Container(
                    width: LandscapeMenuSpec.railImageWidth * s,
                    height: LandscapeMenuSpec.railImageHeight * s,
                    padding: EdgeInsets.symmetric(
                        vertical: LandscapeMenuSpec.railImagePadV * s),
                    // Some category photos are opaque white squares; tinting
                    // by the panel colour lets their background disappear.
                    child: imageUrl == null
                        ? null
                        : ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                                LandscapeMenuSpec.surface, BlendMode.modulate),
                            child: KioskTrimmedImage(
                                image: imageUrl!,
                                filterQuality: FilterQuality.medium),
                          ),
                  ),
                  label,
                ],
              )
            : Center(child: label),
      ),
    );
  }
}
