# Model data dan MethodChannel bridge dipanggil dari Flutter/Dart.
-keep class id.apps.kantongmomo.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep FlutterSecureStorage / AndroidX Security Crypto / Tink agar tidak crash
# saat release minify di perangkat Android.
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**
