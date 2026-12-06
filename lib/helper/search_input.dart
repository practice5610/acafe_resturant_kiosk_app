import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters, Characters;

/// Longest search a field will hold. The longest product name is 35 characters,
/// so this leaves room for a qualifier and none for a pasted paragraph.
/// Mirrored server-side in `SearchTerm::MAX_LENGTH`.
const int kSearchMaxLength = 60;

/// Longest slice of a search term ever repeated back on screen.
const int kSearchEchoMaxLength = 40;

final RegExp _whitespaceRun = RegExp(r'\s+');

String _collapse(String text) => text.replaceAll(_whitespaceRun, ' ');

/// Formatters for every product search field. Typing, pasting and dictation all
/// pass through here, so characters over the limit are never accepted.
final List<TextInputFormatter> searchInputFormatters =
    List<TextInputFormatter>.unmodifiable(<TextInputFormatter>[
  const SearchWhitespaceFormatter(),
  LengthLimitingTextInputFormatter(
    kSearchMaxLength,
    maxLengthEnforcement: MaxLengthEnforcement.enforced,
  ),
]);

/// Turns newlines, tabs and runs of spaces into a single space. A trailing space
/// is kept, or nobody could type a second word.
class SearchWhitespaceFormatter extends TextInputFormatter {
  const SearchWhitespaceFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String text = newValue.text;
    final String clean = _collapse(text);
    if (clean == text) return newValue;

    int move(int offset) => offset < 0
        ? offset
        : _collapse(text.substring(0, offset.clamp(0, text.length))).length;

    return TextEditingValue(
      text: clean,
      selection: TextSelection(
        baseOffset: move(newValue.selection.baseOffset),
        extentOffset: move(newValue.selection.extentOffset),
      ),
    );
  }
}

/// The term as it is actually searched: trimmed, single-spaced and capped. Also
/// for text that never went through a field (a route parameter, saved history).
String sanitizeSearchQuery(String raw) => _collapse(raw)
    .trim()
    .characters
    .take(kSearchMaxLength)
    .toString()
    .trimRight();

/// The term as it may be shown back to the user: one line, ellipsised.
String echoSearchTerm(String raw) {
  final Characters term = sanitizeSearchQuery(raw).characters;
  if (term.length <= kSearchEchoMaxLength) return term.toString();
  return '${term.take(kSearchEchoMaxLength).toString().trimRight()}…';
}
