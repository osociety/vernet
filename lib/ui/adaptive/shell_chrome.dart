import 'package:flutter/material.dart';

/// Marks a page as hosted by the navigation shell.
///
/// The shell already names the destination: the highlighted sidebar row does it
/// at every width, and on a phone the shell's `AppBar` repeats it. A page
/// inside the scope therefore paints no heading of its own, on a phone or on a
/// desktop window. A page pushed over the shell (device detail, scan report,
/// wake-on-LAN from a device row) sits outside the scope, so its own `AppBar`
/// with a title and back button is the only heading there.
class ShellChrome extends InheritedWidget {
  const ShellChrome({
    super.key,
    required super.child,
  });

  /// Whether [context] is a page hosted by the shell.
  static bool inShell(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellChrome>() != null;

  @override
  bool updateShouldNotify(ShellChrome oldWidget) => false;
}
