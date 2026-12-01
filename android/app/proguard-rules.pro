# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Keep native methods
-keepclassmembers class * {
    native <methods>;
}

# Play Core library (used by Flutter for deferred components)
-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }

# Device Calendar plugin
-keep class com.builttoroam.** { *; }
-keep class android.content.ContentResolver { *; }
-keep class android.provider.CalendarContract { *; }
-keep class android.provider.CalendarContract$* { *; }

# WorkManager (background sync)
-keep class androidx.work.** { *; }

# Local Auth (biometric)
-keep class androidx.biometric.** { *; }

# Gson / JSON serialization
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# flutter_local_notifications : les notifications programmées (rappels) sont
# sérialisées avec Gson. Sans ces règles, R8 retire les signatures génériques
# et le plugin plante (« TypeToken must be created with a type argument »)
# en relisant ou en reprogrammant les notifications.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
