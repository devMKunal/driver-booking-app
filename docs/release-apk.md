# Release APK

How I build the signed APK for the demo. Phone sign-in only works when the key that signed the APK has its SHA keys registered in Firebase, so this matters more than usual.

1. Create a keystore once, outside the repo:
   ```
   keytool -genkey -v -keystore ~/driver-booking-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `app/android/key.properties` (it's in `android/.gitignore`, never commit it):
   ```
   storePassword=<the password you chose>
   keyPassword=<the password you chose>
   keyAlias=upload
   storeFile=/home/<you>/driver-booking-upload.jks
   ```
3. In `app/android/app/build.gradle.kts`, load it and use it for release. Add above the `android {` block:
   ```kotlin
   import java.util.Properties
   import java.io.FileInputStream

   val keystoreProperties = Properties()
   val keystorePropertiesFile = rootProject.file("key.properties")
   if (keystorePropertiesFile.exists()) {
       keystoreProperties.load(FileInputStream(keystorePropertiesFile))
   }
   ```
   Inside `android { }`, add a signing config and point the release build type at it (replacing the `signingConfigs.getByName("debug")` line the template puts there):
   ```kotlin
   signingConfigs {
       create("release") {
           keyAlias = keystoreProperties["keyAlias"] as String?
           keyPassword = keystoreProperties["keyPassword"] as String?
           storeFile = keystoreProperties["storeFile"]?.let { file(it) }
           storePassword = keystoreProperties["storePassword"] as String?
       }
   }
   buildTypes {
       release {
           signingConfig = signingConfigs.getByName("release")
       }
   }
   ```
   (The `import` lines go at the very top of the file, above `plugins {`.)
4. Register the release SHA keys:
   ```
   keytool -list -v -keystore ~/driver-booking-upload.jks -alias upload
   ```
   Add the SHA1 and SHA-256 to the same Android app in the Firebase console, then refresh `google-services.json` with `flutterfire configure` (same command as above).
5. Build:
   ```
   cd app
   flutter build apk --release
   ```
   The APK is at `app/build/app/outputs/flutter-apk/app-release.apk`. I check it on a phone that never had the app: install, sign in as 99999 00001 / 123456, book from another device, run the trip.

If I'm short on time, the fallback is to leave the template's debug signing on the release build. The debug SHA is already registered, so OTP works, but it's not how I'd ship anything.
