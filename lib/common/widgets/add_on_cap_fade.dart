import 'package:flutter/widgets.dart';

/// An add-on option that cannot be picked because its group is at Max: faded
/// and untappable until something else is removed.
class AddOnCapFade extends StatelessWidget {
  final bool blocked;
  final Widget child;
  const AddOnCapFade({super.key, required this.blocked, required this.child});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: blocked,
        child: Opacity(opacity: blocked ? 0.4 : 1, child: child),
      );
}
