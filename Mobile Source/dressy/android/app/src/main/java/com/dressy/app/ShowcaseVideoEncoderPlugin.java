package com.dressy.app;

import android.app.Activity;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaFormat;
import android.media.MediaMuxer;
import android.media.MediaScannerConnection;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.provider.MediaStore;
import android.view.Surface;

import androidx.annotation.NonNull;

import java.io.File;
import java.io.FileInputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * 100% local on-device 9:16 H.264 MP4 encoder using Android MediaCodec + MediaMuxer
 * and scoped MediaStore gallery saving (no external API, no legacy storage permissions).
 */
public class ShowcaseVideoEncoderPlugin implements MethodChannel.MethodCallHandler {
    private static final String CHANNEL = "com.dressy.app/video_generator";

    private final Activity activity;
    private final ExecutorService executor = Executors.newSingleThreadExecutor();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());

    private MediaCodec codec;
    private MediaMuxer muxer;
    private Surface inputSurface;
    private int trackIndex = -1;
    private boolean muxerStarted = false;
    private int videoWidth = 1080;
    private int videoHeight = 1920;
    private long frameDurationUs = 41666L;
    private long outputFrameCount = 0L;
    private String currentOutputPath;

    private ShowcaseVideoEncoderPlugin(Activity activity) {
        this.activity = activity;
    }

    public static void registerWith(@NonNull FlutterEngine flutterEngine, @NonNull Activity activity) {
        MethodChannel channel = new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHANNEL);
        channel.setMethodCallHandler(new ShowcaseVideoEncoderPlugin(activity));
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "startVideo":
                handleStartVideo(call, result);
                break;
            case "appendRawRgbaFrame":
                handleAppendFrame(call, result);
                break;
            case "finishVideo":
                handleFinishVideo(result);
                break;
            case "cancelVideo":
                handleCancelVideo(result);
                break;
            case "saveVideoToGallery":
                handleSaveToGallery(call, result);
                break;
            default:
                result.notImplemented();
                break;
        }
    }

    private void handleStartVideo(MethodCall call, MethodChannel.Result result) {
        final Integer w = call.argument("width");
        final Integer h = call.argument("height");
        final Integer fpsArg = call.argument("fps");
        final Integer bitrateArg = call.argument("bitrate");
        final String outputPath = call.argument("outputPath");

        final int width = (w != null && w > 0) ? w : 1080;
        final int height = (h != null && h > 0) ? h : 1920;
        final int fps = (fpsArg != null && fpsArg > 0) ? fpsArg : 24;
        final int bitrate = (bitrateArg != null && bitrateArg > 0) ? bitrateArg : 6_000_000;

        executor.execute(() -> {
            try {
                releaseInternal();
                if (outputPath == null || outputPath.isEmpty()) {
                    throw new IllegalArgumentException("Missing outputPath");
                }
                File outFile = new File(outputPath);
                File parent = outFile.getParentFile();
                if (parent != null && !parent.exists()) {
                    parent.mkdirs();
                }
                if (outFile.exists()) {
                    outFile.delete();
                }

                videoWidth = width;
                videoHeight = height;
                frameDurationUs = 1_000_000L / fps;
                outputFrameCount = 0L;
                trackIndex = -1;
                muxerStarted = false;
                currentOutputPath = outputPath;

                MediaFormat format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height);
                format.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface);
                format.setInteger(MediaFormat.KEY_BIT_RATE, bitrate);
                format.setInteger(MediaFormat.KEY_FRAME_RATE, fps);
                format.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1);

                codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC);
                codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE);
                inputSurface = codec.createInputSurface();
                codec.start();

                muxer = new MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);
                mainHandler.post(() -> result.success(true));
            } catch (Exception e) {
                releaseInternal();
                mainHandler.post(() -> result.error("START_FAILED", e.getMessage(), null));
            }
        });
    }

    private void handleAppendFrame(MethodCall call, MethodChannel.Result result) {
        final byte[] rgbaBytes = call.argument("rgbaBytes");
        if (rgbaBytes == null || rgbaBytes.length < videoWidth * videoHeight * 4) {
            result.error("INVALID_FRAME", "Invalid RGBA frame buffer size", null);
            return;
        }

        executor.execute(() -> {
            Bitmap bitmap = null;
            try {
                if (codec == null || inputSurface == null || muxer == null) {
                    throw new IllegalStateException("Encoder not started");
                }
                bitmap = Bitmap.createBitmap(videoWidth, videoHeight, Bitmap.Config.ARGB_8888);
                bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgbaBytes));

                Canvas canvas = inputSurface.lockCanvas(null);
                try {
                    canvas.drawBitmap(bitmap, 0f, 0f, null);
                } finally {
                    inputSurface.unlockCanvasAndPost(canvas);
                }

                drainEncoder(false);
                mainHandler.post(() -> result.success(true));
            } catch (Exception e) {
                mainHandler.post(() -> result.error("FRAME_FAILED", e.getMessage(), null));
            } finally {
                if (bitmap != null && !bitmap.isRecycled()) {
                    bitmap.recycle();
                }
            }
        });
    }

    private void handleFinishVideo(MethodChannel.Result result) {
        executor.execute(() -> {
            try {
                if (codec == null || muxer == null) {
                    throw new IllegalStateException("Encoder not initialized");
                }
                codec.signalEndOfInputStream();
                drainEncoder(true);
                final String finalizedPath = currentOutputPath;
                releaseInternal();
                mainHandler.post(() -> result.success(finalizedPath));
            } catch (Exception e) {
                releaseInternal();
                mainHandler.post(() -> result.error("FINISH_FAILED", e.getMessage(), null));
            }
        });
    }

    private void handleCancelVideo(MethodChannel.Result result) {
        executor.execute(() -> {
            releaseInternal();
            mainHandler.post(() -> result.success(true));
        });
    }

    private void handleSaveToGallery(MethodCall call, MethodChannel.Result result) {
        final String filePath = call.argument("filePath");
        final String fileName = call.argument("fileName");
        if (filePath == null || filePath.isEmpty()) {
            result.error("INVALID_PATH", "Video filePath is required", null);
            return;
        }

        executor.execute(() -> {
            try {
                File source = new File(filePath);
                if (!source.exists()) {
                    throw new IllegalStateException("Generated MP4 file does not exist");
                }
                String rawSafeName = (fileName != null && !fileName.isEmpty())
                        ? fileName
                        : ("Dressy_Showcase_" + System.currentTimeMillis() + ".mp4");
                final String safeName = rawSafeName.endsWith(".mp4")
                        ? rawSafeName
                        : (rawSafeName + ".mp4");

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    ContentResolver resolver = activity.getContentResolver();
                    ContentValues values = new ContentValues();
                    values.put(MediaStore.Video.Media.DISPLAY_NAME, safeName);
                    values.put(MediaStore.Video.Media.MIME_TYPE, "video/mp4");
                    values.put(MediaStore.Video.Media.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/Dressy");
                    values.put(MediaStore.Video.Media.IS_PENDING, 1);

                    Uri collection = MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY);
                    Uri itemUri = resolver.insert(collection, values);
                    if (itemUri == null) {
                        throw new IllegalStateException("Could not create MediaStore video entry");
                    }
                    try (FileInputStream in = new FileInputStream(source);
                         OutputStream out = resolver.openOutputStream(itemUri)) {
                        if (out == null) {
                            throw new IllegalStateException("Could not open MediaStore output stream");
                        }
                        byte[] buf = new byte[16384];
                        int len;
                        while ((len = in.read(buf)) > 0) {
                            out.write(buf, 0, len);
                        }
                        out.flush();
                    }

                    ContentValues completed = new ContentValues();
                    completed.put(MediaStore.Video.Media.IS_PENDING, 0);
                    resolver.update(itemUri, completed, null, null);
                    mainHandler.post(() -> result.success("Movies/Dressy/" + safeName));
                } else {
                    File moviesDir = activity.getExternalFilesDir(Environment.DIRECTORY_MOVIES);
                    if (moviesDir != null && !moviesDir.exists()) {
                        moviesDir.mkdirs();
                    }
                    File target = new File(moviesDir, safeName);
                    try (FileInputStream in = new FileInputStream(source);
                         OutputStream out = new java.io.FileOutputStream(target)) {
                        byte[] buf = new byte[16384];
                        int len;
                        while ((len = in.read(buf)) > 0) {
                            out.write(buf, 0, len);
                        }
                        out.flush();
                    }
                    MediaScannerConnection.scanFile(
                            activity.getApplicationContext(),
                            new String[]{target.getAbsolutePath()},
                            new String[]{"video/mp4"},
                            null);
                    final String pathOut = target.getAbsolutePath();
                    mainHandler.post(() -> result.success(pathOut));
                }
            } catch (Exception e) {
                mainHandler.post(() -> result.error("SAVE_FAILED", e.getMessage(), null));
            }
        });
    }

    private void drainEncoder(boolean endOfStream) {
        final MediaCodec.BufferInfo bufferInfo = new MediaCodec.BufferInfo();
        int emptyTries = 0;

        while (true) {
            int outputIndex = codec.dequeueOutputBuffer(bufferInfo, 10_000);
            if (outputIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!endOfStream) {
                    break;
                }
                emptyTries++;
                if (emptyTries > 200) {
                    break;
                }
            } else if (outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                if (muxerStarted) {
                    continue;
                }
                trackIndex = muxer.addTrack(codec.getOutputFormat());
                muxer.start();
                muxerStarted = true;
            } else if (outputIndex >= 0) {
                emptyTries = 0;
                ByteBuffer encodedData = codec.getOutputBuffer(outputIndex);
                if (encodedData != null) {
                    if ((bufferInfo.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                        bufferInfo.size = 0;
                    }
                    if (bufferInfo.size > 0 && muxerStarted) {
                        encodedData.position(bufferInfo.offset);
                        encodedData.limit(bufferInfo.offset + bufferInfo.size);
                        bufferInfo.presentationTimeUs = outputFrameCount * frameDurationUs;
                        outputFrameCount++;
                        muxer.writeSampleData(trackIndex, encodedData, bufferInfo);
                    }
                }
                codec.releaseOutputBuffer(outputIndex, false);
                if ((bufferInfo.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    break;
                }
            }
        }
    }

    private void releaseInternal() {
        try {
            if (codec != null) {
                try {
                    codec.stop();
                } catch (Exception ignored) {
                }
                codec.release();
                codec = null;
            }
        } catch (Exception ignored) {
        }
        try {
            if (inputSurface != null) {
                inputSurface.release();
                inputSurface = null;
            }
        } catch (Exception ignored) {
        }
        try {
            if (muxer != null) {
                if (muxerStarted) {
                    try {
                        muxer.stop();
                    } catch (Exception ignored) {
                    }
                }
                muxer.release();
                muxer = null;
            }
        } catch (Exception ignored) {
        }
        muxerStarted = false;
        trackIndex = -1;
    }
}
