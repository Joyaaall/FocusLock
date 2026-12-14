@echo off
rem Copy to dev-env.local.cmd and replace these example paths.
set "FLUTTER_ROOT=C:\path\to\flutter"
set "JAVA_HOME=C:\path\to\jdk-21"
set "ANDROID_HOME=C:\path\to\android-sdk"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
rem Optional: put the Gradle cache on a drive with enough free space.
rem set "GRADLE_USER_HOME=C:\path\to\gradle-cache"
set "PATH=%FLUTTER_ROOT%\bin;%ANDROID_HOME%\platform-tools;%ANDROID_HOME%\cmdline-tools\latest\bin;%JAVA_HOME%\bin;%PATH%"
