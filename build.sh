#!/bin/bash
set -e
if [ ! -f app.keystore ]; then
  keytool -genkeypair -keystore app.keystore -alias game -keyalg RSA -keysize 2048 \
    -validity 10000 -storepass dotsboxes -keypass dotsboxes -dname "CN=Dots and Boxes"
  git config user.name "github-actions"
  git config user.email "github-actions@users.noreply.github.com"
  git add app.keystore
  git commit -m "Add app signing key"
  git push
fi

A=android/app/src/main
mkdir -p $A/java/com/dotsboxes/game $A/assets $A/res/mipmap-xxxhdpi
cp index.html $A/assets/index.html
if [ -f icon-192.png ]; then cp icon-192.png $A/res/mipmap-xxxhdpi/ic_launcher.png
elif [ -f icon-512.png ]; then cp icon-512.png $A/res/mipmap-xxxhdpi/ic_launcher.png
else echo "Upload icon-192.png to the repository first"; exit 1; fi

cat > android/settings.gradle <<'EOF'
pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositories { google(); mavenCentral() }
}
rootProject.name = 'DotsAndBoxes'
include ':app'
EOF

cat > android/build.gradle <<'EOF'
plugins {
    id 'com.android.application' version '8.5.2' apply false
}
EOF

cat > android/gradle.properties <<'EOF'
org.gradle.jvmargs=-Xmx2g
android.useAndroidX=true
EOF

cat > android/app/build.gradle <<'EOF'
plugins {
    id 'com.android.application'
}
def vc = (System.getenv('VERSION_CODE') ?: '1').toInteger()
android {
    namespace 'com.dotsboxes.game'
    compileSdk 34
    defaultConfig {
        applicationId 'com.dotsboxes.game'
        minSdk 24
        targetSdk 34
        versionCode vc
        versionName "1.${vc}"
    }
    signingConfigs {
        release {
            storeFile file('../../app.keystore')
            storePassword 'dotsboxes'
            keyAlias 'game'
            keyPassword 'dotsboxes'
        }
    }
    buildTypes {
        release {
            minifyEnabled false
            signingConfig signingConfigs.release
        }
    }
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
}
EOF

cat > $A/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <application
        android:label="Dots &amp; Boxes"
        android:icon="@mipmap/ic_launcher"
        android:allowBackup="true"
        android:theme="@android:style/Theme.Material.Light.NoActionBar">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:screenOrientation="portrait"
            android:configChanges="orientation|screenSize|keyboardHidden">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
EOF

cat > $A/java/com/dotsboxes/game/MainActivity.java <<'EOF'
package com.dotsboxes.game;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

public class MainActivity extends Activity {
    private WebView web;

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        getWindow().setStatusBarColor(Color.parseColor("#2459c9"));
        web = new WebView(this);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        web.setWebChromeClient(new WebChromeClient());
        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                if (r.getUrl().toString().startsWith("file:")) return false;
                try { startActivity(new Intent(Intent.ACTION_VIEW, r.getUrl())); } catch (Exception e) { }
                return true;
            }
        });
        setContentView(web);
        if (saved != null) web.restoreState(saved);
        else web.loadUrl("file:///android_asset/index.html");
    }

    @Override
    protected void onSaveInstanceState(Bundle out) {
        super.onSaveInstanceState(out);
        web.saveState(out);
    }

    @Override
    public void onBackPressed() {
        if (web.canGoBack()) web.goBack();
        else super.onBackPressed();
    }
}
EOF
