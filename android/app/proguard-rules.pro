# Keep Flutter wrapper and plugins intact under R8
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep Google Tink / AndroidX Security / Biometric used by flutter_secure_storage & local_auth
-keep class com.google.crypto.tink.** { *; }
-keep class androidx.security.** { *; }
-keep class androidx.biometric.** { *; }
-dontwarn com.google.crypto.tink.**
-dontwarn javax.annotation.**
-dontwarn com.google.android.play.core.**
