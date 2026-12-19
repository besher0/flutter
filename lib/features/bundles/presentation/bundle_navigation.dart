import 'package:flutter/foundation.dart';

/// A bundle page asked for from outside the widget tree (a tapped push
/// notification, possibly before the app had a screen). The student's home
/// opens it as soon as it is shown, then clears it.
abstract final class BundleNavigation {
  static final ValueNotifier<String?> pendingOpen = ValueNotifier(null);

  static void open(String bundleId) {
    if (bundleId.isEmpty) return;
    // Same id twice in a row (tapped again): notify anyway.
    pendingOpen.value = null;
    pendingOpen.value = bundleId;
  }
}
