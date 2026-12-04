package com.dressy.app;

import android.app.Activity;
import android.content.ClipData;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;

import androidx.annotation.NonNull;
import androidx.core.content.FileProvider;

import java.io.File;

import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Handles direct Android social share intents (Instagram Stories, TikTok, Facebook)
 * attaching only the rendered media file via FileProvider (no external URL text).
 */
public class SocialSharePlugin implements MethodChannel.MethodCallHandler {
    private static final String CHANNEL = "com.dressy.app/social_share";
    private final Activity activity;

    private SocialSharePlugin(Activity activity) {
        this.activity = activity;
    }

    public static void registerWith(@NonNull FlutterEngine flutterEngine, @NonNull Activity activity) {
        MethodChannel channel = new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHANNEL);
        channel.setMethodCallHandler(new SocialSharePlugin(activity));
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        if (!"shareMediaToPlatform".equals(call.method)) {
            result.notImplemented();
            return;
        }
        final String platform = call.argument("platform");
        final String filePath = call.argument("filePath");
        final String mimeType = call.argument("mimeType");

        if (platform == null || filePath == null || filePath.isEmpty()) {
            result.success("fallback");
            return;
        }

        final File file = new File(filePath);
        if (!file.exists()) {
            result.error("FILE_NOT_FOUND", "Media file does not exist: " + filePath, null);
            return;
        }

        final String safeMime = (mimeType != null && !mimeType.isEmpty()) ? mimeType : "image/png";
        final Uri contentUri;
        try {
            contentUri = FileProvider.getUriForFile(
                    activity,
                    activity.getPackageName() + ".dressyfileprovider",
                    file);
        } catch (IllegalArgumentException e) {
            result.success("fallback");
            return;
        }

        if ("instagram".equalsIgnoreCase(platform)) {
            if (tryInstagramStoryIntent(contentUri, safeMime)) {
                result.success("instagram_stories");
                return;
            }
            if (tryTargetedSendIntent("com.instagram.android", contentUri, safeMime)) {
                result.success("instagram");
                return;
            }
            result.success("fallback");
            return;
        }

        if ("tiktok".equalsIgnoreCase(platform)) {
            if (tryTargetedSendIntent("com.zhiliaoapp.musically", contentUri, safeMime)
                    || tryTargetedSendIntent("com.ss.android.ugc.trill", contentUri, safeMime)) {
                result.success("tiktok");
                return;
            }
            result.success("fallback");
            return;
        }

        if ("facebook".equalsIgnoreCase(platform)) {
            if (tryTargetedSendIntent("com.facebook.katana", contentUri, safeMime)
                    || tryTargetedSendIntent("com.facebook.lite", contentUri, safeMime)) {
                result.success("facebook");
                return;
            }
            result.success("fallback");
            return;
        }

        result.success("fallback");
    }

    private boolean isPackageInstalled(String packageName) {
        try {
            PackageManager pm = activity.getPackageManager();
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0));
            } else {
                pm.getPackageInfo(packageName, 0);
            }
            return true;
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    private boolean tryInstagramStoryIntent(Uri contentUri, String mimeType) {
        final String pkg = "com.instagram.android";
        if (!isPackageInstalled(pkg)) {
            return false;
        }
        try {
            Intent intent = new Intent("com.instagram.android.action.ADD_TO_STORY");
            intent.setDataAndType(contentUri, mimeType);
            intent.putExtra("com.instagram.sharedSticker.backgroundImage", contentUri);
            intent.putExtra("source_application", activity.getPackageName());
            intent.setClipData(ClipData.newRawUri("story_media", contentUri));
            intent.setPackage(pkg);
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.grantUriPermission(pkg, contentUri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
            if (intent.resolveActivity(activity.getPackageManager()) != null) {
                activity.startActivity(intent);
                return true;
            }
        } catch (Exception ignored) {
        }
        return false;
    }

    private boolean tryTargetedSendIntent(String pkg, Uri contentUri, String mimeType) {
        if (!isPackageInstalled(pkg)) {
            return false;
        }
        try {
            Intent intent = new Intent(Intent.ACTION_SEND);
            intent.setType(mimeType);
            intent.putExtra(Intent.EXTRA_STREAM, contentUri);
            intent.setClipData(ClipData.newRawUri("story_media", contentUri));
            intent.setPackage(pkg);
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.grantUriPermission(pkg, contentUri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
            if (intent.resolveActivity(activity.getPackageManager()) != null) {
                activity.startActivity(intent);
                return true;
            }
        } catch (Exception ignored) {
        }
        return false;
    }
}
