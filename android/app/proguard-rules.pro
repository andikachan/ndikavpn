# Keep Flutter & VPN bridge classes
-keep class xyz.ndika.vpn.** { *; }
-keepclassmembers class xyz.ndika.vpn.** { *; }

# Keep AndroidX Security Crypto / FlutterSecureStorage
-keep class androidx.security.crypto.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Keep gomobile / libv2ray Xray-core bindings
-keep class go.** { *; }
-keep class libv2ray.** { *; }

# Keep hev-socks5-tunnel JNI wrapper
-keep class hev.htproxy.** { *; }

# Keep OpenVPN 3 Core & SWIG bindings
-keep class net.openvpn.ovpn3.** { *; }
-keep class com.tim.openvpn.** { *; }

# Keep JSch SSH crypto providers
-keep class com.jcraft.jsch.** { *; }
