import 'package:cupertino_native_ui/cupertino_native_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show MissingPluginException;

/// True when running natively on iOS (excluding mobile web browsers).
bool get isCupertinoPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Shows a native UIKit alert via [CupertinoNativeAlertDialog] on iOS,
/// falling back to Flutter's [CupertinoAlertDialog] when the native channel
/// is unavailable (e.g. widget tests).
Future<void> showAdaptiveCupertinoAlert({
  required BuildContext context,
  required String title,
  required String content,
  String confirmLabel = 'OK',
}) async {
  try {
    await CupertinoNativeAlertDialog.show(
      context: context,
      title: title,
      content: content,
      actions: [
        CupertinoNativeDialogAction(
          isDefaultAction: true,
          child: Text(confirmLabel),
        ),
      ],
    );
  } on MissingPluginException {
    if (!context.mounted) return;
    await showCupertinoDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            child: Text(confirmLabel),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }
}
