# Keep JNA (Java Native Access) classes and fields
-keep class com.sun.jna.** { *; }
-keep class * extends com.sun.jna.** { *; }
-dontwarn com.sun.jna.**

# Keep Flutter Wrapper (standard)
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Play Core
-dontwarn com.google.android.play.core.**

# --- JNA (Java Native Access) Rules ---
-keep class com.sun.jna.** { *; }
-keep interface com.sun.jna.** { *; }
-dontwarn com.sun.jna.**

# Keep JNA descendants (Critical for callbacks/structures)
-keep class * implements com.sun.jna.Callback { *; }
-keep class * implements com.sun.jna.Library { *; }
-keep class * extends com.sun.jna.Structure { *; }
-keep class * extends com.sun.jna.Union { *; }
-keep class * extends com.sun.jna.PointerType { *; }

# --- Printer Library (AutoReplyPrint) ---
-keep class com.caysn.** { *; }
-keep interface com.caysn.** { *; }
-keep enum com.caysn.** { *; }

# Keep Plugin and its inner anonymous classes (Callbacks)
-keep class com.caysn.flutter_printlink.** { *; }

# General Native/JNA Requirements
-keepclasseswithmembernames class * {
    native <methods>;
}
-keepattributes Signature,Exceptions,*Annotation*
