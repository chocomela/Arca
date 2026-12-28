# ProGuard / R8 rules for Arca release builds.
# Keep rules are intentionally minimal and preserve reflection/JNI entry points.

# Drift / sqlite3_flutter_libs
-keep class io.sqlc.** { *; }

# Cryptography plugin
-keep class com.cryptography.** { *; }

# Biometric authentication (local_auth / AndroidX Biometric)
-keep class androidx.biometric.** { *; }

# Google / AndroidX components used by plugins
-keep class com.google.android.** { *; }
