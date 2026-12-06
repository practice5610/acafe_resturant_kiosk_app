import 'package:flutter/material.dart';

/// "Nothing found" for a product search: a centred glyph over a single line.
///
/// The line never wraps. Pass the term through `echoSearchTerm` first; the
/// ellipsis here is only the fallback for a very narrow pane.
class SearchEmptyState extends StatelessWidget {
  final String message;
  final TextStyle style;
  final double iconSize;
  final double gap;
  final double padding;

  const SearchEmptyState({
    super.key,
    required this.message,
    required this.style,
    required this.iconSize,
    required this.gap,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: iconSize, color: style.color),
            SizedBox(height: gap),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}
