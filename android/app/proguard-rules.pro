# Keep Flutter & VPN bridge classes
-keep class xyz.ndika.vpn.** { *; }
-keepclassmembers class xyz.ndika.vpn.** { *; }

# Keep AndroidX Security Crypto / FlutterSecureStorage
-keep class androidx.security.crypto.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Keep gomobile / libv2ray Xray-core bindings
-keep class go.** { *; }
-keep class libv2ray.** { *; }
