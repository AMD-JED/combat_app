import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// The screens are designed for phones. In a wide browser window, show them
/// in a centred phone-width column instead of stretching them.
class WebFrame extends StatelessWidget {
  const WebFrame({super.key, required this.child, this.enabled = kIsWeb});

  static const double maxWidth = 520;

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (!enabled || media.size.width <= maxWidth) return child;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          // Screens that size themselves from MediaQuery must see the column.
          child: MediaQuery(
            data: media.copyWith(size: Size(maxWidth, media.size.height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}
