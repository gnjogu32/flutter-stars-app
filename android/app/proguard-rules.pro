# Flutter & R8 optimization rules for Starpage

# Keep entry point MainActivity
-keep class com.starpage.app.MainActivity { *; }

# Keep native C/C++ JNI methods
-keepclasseswithmembernames class ** {
    native <methods>;
}

# Keep Android components declared in Manifest
-keep public class ** extends android.app.Activity
-keep public class ** extends android.app.Service
-keep public class ** extends android.content.BroadcastReceiver
-keep public class ** extends android.content.ContentProvider
-keep public class ** extends android.app.Application

# Keep Keep-annotated classes and members
-keep @interface androidx.annotation.Keep
-keep @androidx.annotation.Keep class ** { *; }
-keepclassmembers class ** {
    @androidx.annotation.Keep <fields>;
    @androidx.annotation.Keep <methods>;
}

# Keep enum methods for reflection
-keepclassmembers enum ** {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep Parcelable creators
-keep class ** implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# Keep R class fields for dynamic resource lookup
-keepclassmembers class **.R$* {
    public static <fields>;
}

# Keep BuildConfig
-keep class **.BuildConfig { *; }

# Suppress harmless warnings for optional third-party libraries
-dontwarn android.content.**
-dontwarn android.os.**
-dontwarn android.app.**
-dontwarn com.google.**
