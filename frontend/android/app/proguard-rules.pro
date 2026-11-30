# Flutter/Dart ProGuard rules for release builds.
# Flutter's engine and plugins ship their own consumer rules; these keep the
# JNI-facing entry points that R8 cannot see from Dart.

-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.embedding.engine.** { *; }
-dontwarn io.flutter.embedding.**
