# R8 rules for release builds (see build.gradle.kts).
#
# [BUG-001] shared_preferences_android calls its Kotlin classes from Dart through
# JNI, finding classes and methods by name and signature. R8 cannot see those
# calls, so without these rules it renames or removes them
# (NoSuchMethodError ...SharedPreferencesApiRegistrar.getAll).
-keep class io.flutter.plugins.sharedpreferences.** { *; }

# Kotlin types that appear in those JNI signatures. Keeping a class does not keep
# the names of the types in its method signatures, so list them one by one.
# Continuation: every suspend function (getAll and others); resumeWith is called
# by package:jni.
-keep class kotlin.coroutines.Continuation { *; }
# Constructors with default arguments and the getEntries() of the plugin's enum.
-keep class kotlin.jvm.internal.DefaultConstructorMarker
-keep class kotlin.enums.EnumEntries

# package:jni (lib/src/kotlin.dart) looks these up by name, with their members.
# Its own consumer rules keep only com.github.dart_lang.jni.**.
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-keep class kotlin.Result$Failure { *; }
-keep class kotlin.coroutines.intrinsics.CoroutineSingletons { *; }
# The wildcard covers the parts of this multi-file class, where
# getCOROUTINE_SUSPENDED is actually declared.
-keep class kotlin.coroutines.intrinsics.IntrinsicsKt* { *; }

# path_provider_android also uses JNI, but calls only Android and Java classes,
# so it needs no rule.

# Our classes that the system or native code creates or calls by name.
-keep class com.example.my_app.ShoppingWidgetProvider { *; }
-keep class com.example.my_app.TimerReceiver { *; }
-keep class com.example.my_app.ShareFileProvider { *; }
-keep class com.example.my_app.BackupChannel { *; }
