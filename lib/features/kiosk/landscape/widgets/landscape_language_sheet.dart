import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/common/models/language_model.dart';
import 'package:acafe_customer/features/category/providers/category_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_language_offering.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/features/language/providers/localization_provider.dart';
import 'package:acafe_customer/utill/cjk_fonts.dart';
import 'package:acafe_customer/utill/styles.dart';

// ===========================================================================
// B-00a "Select language" pop-up — the shared pop-up shell
// (`landscape_popup.dart`) with a list of language rows at y 142 (544 wide,
// 60 high, gap 8) and 48 below it. With six rows that is the frame's 590.
//
// The frame shows ONE example state (six languages, Nederlands selected); the
// app's rules win over it:
//   * rows   = the languages this device offers (Settings → Hardware), in
//              `AppConstants.languages` order — the same order every other
//              picker uses, and the frame's order for the six it shows;
//   * height = follows the row count;
//   * selected = the CURRENT language, never a hard-coded one.
//
// A new widget rather than a landscape mode of `KioskLanguageSheet`: that
// sheet is also opened from the portrait welcome/menu screens, and portrait
// must not change when landscape does.
// ===========================================================================

const double _kRowsTop = 142;
const double _kBottomPadding = 48;

const double _kRowHeight = 60;
const double _kRowGap = 8;
const double _kRowRadius = 12;
const double _kRowPaddingH = 20;
const double _kFlagSize = 33;
const double _kFlagGap = 14;
const double _kLabelSize = 16;
const double _kIdleOpacity = 0.85;

/// Opens the landscape "Select language" card centred over the current
/// screen, behind a 50%-black scrim.
///
/// Tapping a row switches the whole app and closes the pop-up. The close
/// button, the scrim and back all close it with the language unchanged.
Future<void> showLandscapeLanguageSheet(
  BuildContext context, {
  required double s,
}) {
  return showLandscapePopup<void>(
    context,
    label: 'Select language',
    builder: (context) => _LandscapeLanguageSheet(s: s),
  );
}

class _LandscapeLanguageSheet extends StatefulWidget {
  final double s;
  const _LandscapeLanguageSheet({required this.s});

  @override
  State<_LandscapeLanguageSheet> createState() =>
      _LandscapeLanguageSheetState();
}

class _LandscapeLanguageSheetState extends State<_LandscapeLanguageSheet> {
  bool _saving = false;

  Future<void> _select(LanguageModel language) async {
    // One tap only: the menu prefetch below is awaited, and a second tap
    // mid-flight would race two locales into the cache.
    if (_saving) return;

    final navigator = Navigator.of(context);
    final localization =
        Provider.of<LocalizationProvider>(context, listen: false);

    // Re-picking the language already in use is just "close".
    if (language.languageCode == localization.locale.languageCode) {
      navigator.pop();
      return;
    }

    setState(() => _saving = true);
    final category = Provider.of<CategoryProvider>(context, listen: false);
    final Locale locale = Locale(language.languageCode!, language.countryCode);

    await localization.setKioskLanguage(locale);
    await category.prefetchKioskMenu(
      localeCode: locale.languageCode,
      force: true,
    );

    // `mounted` (this pop-up's own state), not `navigator.mounted`: popping
    // after the pop-up is already gone would pop the menu underneath it.
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final String current =
        Provider.of<LocalizationProvider>(context).locale.languageCode;

    // While the switch is being applied the pop-up cannot be dismissed, so
    // the pop above always closes this route and nothing else.
    return PopScope(
      canPop: !_saving,
      child: LandscapeLanguageCard(
        s: widget.s,
        current: current,
        saving: _saving,
        onSelect: _select,
        onClose: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

/// The picker card itself. Public so widget tests can drive the part that
/// carries the design rules — which row is highlighted, which are dimmed —
/// without standing up the providers and network prefetch the full sheet
/// needs (mirrors `KioskLanguageCard` in the portrait sheet).
class LandscapeLanguageCard extends StatelessWidget {
  final double s;
  final String current;
  final bool saving;
  final ValueChanged<LanguageModel> onSelect;
  final VoidCallback? onClose;

  /// Rows to show. Defaults to what this device offers.
  final List<LanguageModel>? languages;

  const LandscapeLanguageCard({
    super.key,
    this.s = 1,
    required this.current,
    this.saving = false,
    required this.onSelect,
    this.onClose,
    this.languages,
  });

  static Key rowKey(String code) => ValueKey<String>('landscape-language-$code');

  @override
  Widget build(BuildContext context) {
    final List<LanguageModel> rows =
        languages ?? KioskLanguageOffering.forThisDevice();

    return LandscapePopupCard(
      s: s,
      title: kioskTranslate(context, 'select_language', 'Select language'),
      subtitle: kioskTranslate(
        context,
        'landscape_language_subtitle',
        'Choose the language for the menu and checkout.',
      ),
      bodyTop: _kRowsTop,
      bottomPadding: _kBottomPadding,
      onClose: onClose ?? () {},
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) SizedBox(height: _kRowGap * s),
            _LanguageRow(
              key: rowKey(rows[i].languageCode ?? '$i'),
              s: s,
              language: rows[i],
              selected: rows[i].languageCode == current,
              enabled: !saving,
              onTap: () => onSelect(rows[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  final double s;
  final LanguageModel language;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _LanguageRow({
    super.key,
    required this.s,
    required this.language,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  /// Loew Bold, except CJK names: Loew has no such glyphs, so those use the
  /// bundled Noto Sans (Medium per Figma; only Regular + Bold ship today, so
  /// w500 resolves to Regular until a Medium file is added).
  TextStyle _labelStyle() {
    final String? cjk = CjkFonts.familyFor(language.languageCode);
    final TextStyle base = cjk != null && CjkFonts.loaded.value.contains(cjk)
        ? TextStyle(fontFamily: cjk, fontWeight: FontWeight.w500)
        : loewBold;
    return base.copyWith(
      fontSize: _kLabelSize * s,
      height: 1.2,
      color: LandscapePopupSpec.ink,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double flag = _kFlagSize * s;

    // Unselected rows dim as a whole (flag, label and border) to 85%.
    return Opacity(
      opacity: selected ? 1 : _kIdleOpacity,
      child: LandscapePressable(
        onTap: enabled ? onTap : null,
        semanticLabel: language.languageName,
        child: Container(
          height: _kRowHeight * s,
          padding: EdgeInsets.symmetric(horizontal: _kRowPaddingH * s),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(_kRowRadius * s),
            border: Border.all(
              color: selected
                  ? LandscapePopupSpec.ink
                  : LandscapePopupSpec.borderSoft,
              width: selected ? (2 * s).clamp(1.5, 3.0) : (1 * s).clamp(1.0, 2.0),
            ),
          ),
          child: Row(
            children: [
              ClipOval(
                child: Image.asset(
                  language.imageUrl!,
                  width: flag,
                  height: flag,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
              SizedBox(width: _kFlagGap * s),
              Expanded(
                child: Text(
                  language.languageName ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _labelStyle(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
