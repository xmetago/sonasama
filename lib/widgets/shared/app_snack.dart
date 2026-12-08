import 'package:flutter/material.dart';

/// Metin snack'i. Renk ve süre verilmezse [SnackBar] varsayılanı kullanılır.
///
/// Kuyruk davranışı `ScaffoldMessenger.showSnackBar` ile aynıdır.
void showAppSnack(
  BuildContext context,
  String message, {
  Color? backgroundColor,
  Duration? duration,
  SnackBarBehavior? behavior,
  ShapeBorder? shape,
  SnackBarAction? action,
}) {
  showAppSnackOn(
    ScaffoldMessenger.of(context),
    message,
    backgroundColor: backgroundColor,
    duration: duration,
    behavior: behavior,
    shape: shape,
    action: action,
  );
}

/// Await sonrası bağlam kullanmadan snack göstermek için.
void showAppSnackOn(
  ScaffoldMessengerState messenger,
  String message, {
  Color? backgroundColor,
  Duration? duration,
  SnackBarBehavior? behavior,
  ShapeBorder? shape,
  SnackBarAction? action,
}) {
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: backgroundColor,
      duration: duration ?? const Duration(milliseconds: 4000),
      behavior: behavior,
      shape: shape,
      action: action,
    ),
  );
}
