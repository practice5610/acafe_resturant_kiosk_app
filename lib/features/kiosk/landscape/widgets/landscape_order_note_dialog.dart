import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:acafe_customer/features/cart/providers/cart_provider.dart';
import 'package:acafe_customer/features/kiosk/domain/kiosk_translate.dart';
import 'package:acafe_customer/features/kiosk/landscape/landscape_metrics.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_keyboard.dart';
import 'package:acafe_customer/features/kiosk/landscape/widgets/landscape_popup.dart';
import 'package:acafe_customer/features/kiosk/widgets/kiosk_order_note_sheet.dart'
    show kKioskOrderNoteMaxLength;
import 'package:acafe_customer/utill/styles.dart';

// ===========================================================================
// LANDSCAPE KIOSK — "Add an order note" pop-up.
// Figma TABLET Final Designs V5, node 2780:4476 ("11 Order note pop-up"):
// the shared 640 pop-up card at y=28, with the docked letters + numbers
// keyboard below it (same board as the coupon pop-up).
//
// Two deliberate additions to the frame: a shift key, because a note is a
// sentence and not an upper-case code, and SAVE NOTE staying active when an
// existing note has been emptied, so the customer can remove it.
//
// Portrait keeps its own sheet (kiosk_order_note_sheet.dart).
// ===========================================================================

const double _kCardTop = 28;
const double _kBodyTop = 136;
const double _kCardBottomPadding = 40;

const double _kFieldHeight = 78.208;
const double _kFieldRadius = 7.423;
const double _kFieldPadH = 16.967;
const double _kFieldFont = 18;
const double _kFieldLineHeight = 1.3;

const double _kButtonsGap = 24;
const double _kButtonWidth = 264;
const double _kButtonHeight = 60;
const double _kButtonGap = 16;
const double _kButtonRadius = 10;
const double _kButtonFont = 16;

class LandscapeOrderNoteKeys {
  LandscapeOrderNoteKeys._();

  static const Key field = ValueKey<String>('landscape-note-field');
  static const Key cancel = ValueKey<String>('landscape-note-cancel');
  static const Key save = ValueKey<String>('landscape-note-save');
}

/// Opens the note editor over the current landscape screen. SAVE NOTE writes
/// to [CartProvider]; CANCEL, X, back and a tap on the scrim change nothing.
Future<void> showLandscapeOrderNoteDialog(BuildContext context) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'order note',
    barrierColor: LandscapePopupSpec.scrim,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) => const _LandscapeOrderNoteDialog(),
    transitionBuilder: (_, animation, __, child) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
      child: child,
    ),
  );
}

class _LandscapeOrderNoteDialog extends StatefulWidget {
  const _LandscapeOrderNoteDialog();

  @override
  State<_LandscapeOrderNoteDialog> createState() =>
      _LandscapeOrderNoteDialogState();
}

class _LandscapeOrderNoteDialogState extends State<_LandscapeOrderNoteDialog> {
  late final String _savedNote =
      Provider.of<CartProvider>(context, listen: false).orderNote;
  late final TextEditingController _controller =
      TextEditingController.fromValue(TextEditingValue(
    text: _savedNote,
    selection: TextSelection.collapsed(offset: _savedNote.length),
  ));
  final FocusNode _focusNode = FocusNode();

  /// Applies to the next letter only; a new note starts with a capital.
  late bool _shift = _savedNote.isEmpty;

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _save() {
    Provider.of<CartProvider>(context, listen: false)
        .setOrderNote(_controller.text);
    _close();
  }

  // --- on-screen keyboard editing -------------------------------------------

  TextSelection get _selection {
    final TextSelection sel = _controller.selection;
    return sel.isValid
        ? sel
        : TextSelection.collapsed(offset: _controller.text.length);
  }

  void _replace(int start, int end, String text) {
    final String next = _controller.text.replaceRange(start, end, text);
    if (next.length > kKioskOrderNoteMaxLength) return;
    final TextPosition caret = TextPosition(offset: start + text.length);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.fromPosition(caret),
    );
    // Edits made through the controller don't scroll the field by themselves,
    // so the line being typed would run out of view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.context
          ?.findAncestorStateOfType<EditableTextState>()
          ?.bringIntoView(caret);
    });
  }

  void _insert(String text) {
    final TextSelection sel = _selection;
    _replace(sel.start, sel.end, text);
  }

  void _typeKey(String key) {
    _insert(key);
    final bool isLetter = key.toLowerCase() != key.toUpperCase();
    if (_shift && isLetter) setState(() => _shift = false);
  }

  void _backspace() {
    final TextSelection sel = _selection;
    if (!sel.isCollapsed) {
      _replace(sel.start, sel.end, '');
    } else if (sel.start > 0) {
      // Whole character, so an emoji from a real keyboard is not cut in half.
      final int length =
          _controller.text.substring(0, sel.start).characters.last.length;
      _replace(sel.start - length, sel.start, '');
    }
  }

  void _clear() {
    _replace(0, _controller.text.length, '');
    setState(() => _shift = true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, c) {
          final double s = LandscapeMetrics.scaleFor(c.maxWidth, c.maxHeight);
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: _kCardTop * s,
                child: Center(child: _card(context, s)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Material(
                  type: MaterialType.transparency,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {}, // a tap between keys must not close it
                    child: _keyboard(s),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, double s) {
    return LandscapePopupCard(
      s: s,
      title: kioskTranslate(context, 'add_an_order_note', 'Add an order note'),
      subtitle: kioskTranslate(context, 'order_note_example',
          'Anything we should know? For example: no ice or extra hot.'),
      bodyTop: _kBodyTop,
      bottomPadding: _kCardBottomPadding,
      onClose: _close,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(context, s),
          SizedBox(height: _kButtonsGap * s),
          Row(
            children: [
              _NoteButton(
                key: LandscapeOrderNoteKeys.cancel,
                s: s,
                label: kioskTranslate(context, 'cancel', 'Cancel'),
                filled: false,
                onTap: _close,
              ),
              SizedBox(width: _kButtonGap * s),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, _) => _NoteButton(
                  key: LandscapeOrderNoteKeys.save,
                  s: s,
                  label: kioskTranslate(context, 'save_note', 'Save note'),
                  filled: true,
                  onTap: value.text.trim().isEmpty && _savedNote.isEmpty
                      ? null
                      : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, double s) {
    final TextStyle style = loewRegular.copyWith(
      fontSize: _kFieldFont * s,
      height: _kFieldLineHeight,
      color: LandscapePopupSpec.ink,
    );
    return Container(
      key: LandscapeOrderNoteKeys.field,
      height: _kFieldHeight * s,
      padding: EdgeInsets.symmetric(horizontal: _kFieldPadH * s),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kFieldRadius * s),
        border: Border.all(
            color: LandscapePopupSpec.ink, width: (2 * s).clamp(1.0, 3.0)),
      ),
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: true,
        showCursor: true,
        // No system keyboard: the docked board does the typing.
        keyboardType: TextInputType.none,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        // The board is "outside" the field; keep the caret while it is used.
        onTapOutside: (_) {},
        selectAllOnFocus: false,
        minLines: 1,
        maxLines: 2, // longer notes scroll inside the box
        inputFormatters: [
          LengthLimitingTextInputFormatter(kKioskOrderNoteMaxLength),
        ],
        cursorColor: LandscapePopupSpec.ink,
        cursorWidth: (2 * s).clamp(1.0, 4.0),
        style: style,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: kioskTranslate(context, 'type_your_note', 'Type your note'),
          hintStyle: style.copyWith(color: LandscapePopupSpec.muted),
        ),
      ),
    );
  }

  /// Figma 2780:4697/4698 — identical geometry to the coupon pop-up's board.
  Widget _keyboard(double s) {
    return LandscapeKeyboard(
      s: s,
      showDigitRow: true,
      showShift: true,
      shift: _shift,
      onShift: () => setState(() => _shift = !_shift),
      onKey: _typeKey,
      onBackspace: _backspace,
      onSpace: () => _insert(' '),
      onClear: _clear,
      keyWidth: 91.828,
      keyHeight: 82.357,
      keyGap: 8.235,
      rowGap: 16.47,
      keyRadius: 6.589,
      keyBorderWidth: 1.647,
      keyFont: 20.485,
      iconSize: 32.943,
      trayHeight: 595.792,
      trayPaddingV: 49.414,
      spaceRowGap: 19.765,
      spaceWidth: 472.316,
      clearWidth: 405.607,
      spaceClearGap: 11.119,
      spaceClearFont: 15.364,
    );
  }
}

class _NoteButton extends StatelessWidget {
  final double s;
  final String label;
  final bool filled;
  final VoidCallback? onTap;

  const _NoteButton({
    super.key,
    required this.s,
    required this.label,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LandscapePressable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: Container(
          width: _kButtonWidth * s,
          height: _kButtonHeight * s,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: 12 * s),
          decoration: BoxDecoration(
            color: filled ? LandscapePopupSpec.ink : LandscapePopupSpec.card,
            borderRadius: BorderRadius.circular(_kButtonRadius * s),
            border: Border.all(
                color: LandscapePopupSpec.ink, width: (2 * s).clamp(1.0, 3.0)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              style: loewBold.copyWith(
                fontSize: _kButtonFont * s,
                height: 1.2,
                color: filled ? Colors.white : LandscapePopupSpec.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
