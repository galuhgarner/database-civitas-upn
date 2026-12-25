#!/bin/sh
set -e
cd "$(dirname "$0")"
JAR=${ANDROID_JAR:-/usr/lib/android-sdk/platforms/android-23/android.jar}
: "${KEYSTORE_PASS:?isi KEYSTORE_PASS}"
rm -rf build && mkdir -p build/gen build/classes
aapt package -f -m -J build/gen -M AndroidManifest.xml -S res -I "$JAR"
# Jangan beri --min-sdk-version pada dx: lambda harus gagal saat build karena membuat aplikasi force close.
javac -nowarn -source 8 -target 8 -bootclasspath "$JAR" -d build/classes build/gen/id/pribadi/civitas/R.java src/id/pribadi/civitas/*.java
dalvik-exchange --dex --output=build/classes.dex build/classes
aapt package -f -M AndroidManifest.xml -S res -I "$JAR" -F build/app.apk
(cd build && zip -q app.apk classes.dex)
zipalign -f 4 build/app.apk build/aligned.apk
[ -f release.keystore ] || keytool -genkeypair -keystore release.keystore -storepass "$KEYSTORE_PASS" -keypass "$KEYSTORE_PASS" \
    -alias civitas -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Civitas UPN"
apksigner sign --ks release.keystore --ks-pass env:KEYSTORE_PASS --out build/CivitasUPN.apk build/aligned.apk
apksigner verify build/CivitasUPN.apk
