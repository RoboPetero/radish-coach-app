package com.kxgcc.radish_coach_app;

import android.app.ActivityManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.IBinder;
import android.text.TextUtils;

import androidx.annotation.Nullable;
import androidx.core.app.NotificationCompat;

import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.io.OutputStreamWriter;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class CozeChatForegroundService extends Service {
    public static final String ACTION_START_CHAT_STREAM =
            "com.kxgcc.radish_coach_app.action.START_CHAT_STREAM";
    public static final String ACTION_CANCEL_CHAT_STREAM =
            "com.kxgcc.radish_coach_app.action.CANCEL_CHAT_STREAM";
    public static final String EXTRA_TRACE_ID = "traceId";
    public static final String EXTRA_URL = "url";
    public static final String EXTRA_AUTH_TOKEN = "authToken";
    public static final String EXTRA_BODY_JSON = "bodyJson";

    private static final String RUNNING_NOTIFICATION_CHANNEL_ID = "coze_chat_stream_running";
    private static final String RESULT_NOTIFICATION_CHANNEL_ID = "coze_chat_stream_result";
    private static final int RUNNING_NOTIFICATION_ID = 20031;
    private static final int RESULT_NOTIFICATION_ID = 20032;

    private final ExecutorService executorService = Executors.newSingleThreadExecutor();
    private volatile int activeRequestVersion = 0;
    private volatile HttpURLConnection activeConnection;
    private volatile String activeTraceId;

    @Nullable
    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent == null) {
            stopSelf();
            return START_NOT_STICKY;
        }

        final String action = intent.getAction();
        if (ACTION_CANCEL_CHAT_STREAM.equals(action)) {
            final String traceId = intent.getStringExtra(EXTRA_TRACE_ID);
            if (TextUtils.isEmpty(traceId) || TextUtils.equals(traceId, activeTraceId)) {
                cancelActiveRequest();
            }
            stopSelf();
            return START_NOT_STICKY;
        }

        if (!ACTION_START_CHAT_STREAM.equals(action)) {
            stopSelf();
            return START_NOT_STICKY;
        }

        final String traceId = intent.getStringExtra(EXTRA_TRACE_ID);
        final String url = intent.getStringExtra(EXTRA_URL);
        final String authToken = intent.getStringExtra(EXTRA_AUTH_TOKEN);
        final String bodyJson = intent.getStringExtra(EXTRA_BODY_JSON);
        if (TextUtils.isEmpty(traceId) || TextUtils.isEmpty(url) || TextUtils.isEmpty(authToken)) {
            ChatForegroundStreamEventBridge.emitError(
                    traceId == null ? "" : traceId,
                    "聊天后台服务启动失败：请求参数不完整"
            );
            stopSelf();
            return START_NOT_STICKY;
        }

        cancelActiveRequest();
        final int requestVersion = ++activeRequestVersion;
        activeTraceId = traceId;
        startForegroundInternal();
        executorService.execute(
                () -> executeChatStream(
                        traceId,
                        url,
                        authToken,
                        bodyJson == null ? "" : bodyJson,
                        requestVersion
                )
        );
        return START_NOT_STICKY;
    }

    @Override
    public void onDestroy() {
        cancelActiveRequest();
        executorService.shutdownNow();
        super.onDestroy();
    }

    private void executeChatStream(
            String traceId,
            String requestUrl,
            String authToken,
            String bodyJson,
            int requestVersion
    ) {
        HttpURLConnection connection = null;
        try {
            connection = (HttpURLConnection) new URL(requestUrl).openConnection();
            activeConnection = connection;
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            connection.setUseCaches(false);
            connection.setConnectTimeout(15000);
            connection.setReadTimeout(0);
            connection.setRequestProperty("Authorization", "Bearer " + authToken);
            connection.setRequestProperty("Content-Type", "application/json");
            connection.setRequestProperty("Accept", "text/event-stream");

            try (OutputStream outputStream = connection.getOutputStream();
                 BufferedWriter writer = new BufferedWriter(
                         new OutputStreamWriter(outputStream, StandardCharsets.UTF_8))) {
                writer.write(bodyJson);
                writer.flush();
            }

            final int statusCode = connection.getResponseCode();
            final InputStream stream = statusCode >= 200 && statusCode < 300
                    ? connection.getInputStream()
                    : connection.getErrorStream();
            if (stream == null) {
                showFailureNotificationIfNeeded("聊天已中断，请返回应用重试");
                ChatForegroundStreamEventBridge.emitError(
                        traceId,
                        "聊天后台服务启动失败：服务端未返回可读取的数据流"
                );
                return;
            }
            if (statusCode < 200 || statusCode >= 300) {
                final String errorBody = readAll(stream);
                showFailureNotificationIfNeeded("聊天已中断，请点击返回应用查看");
                ChatForegroundStreamEventBridge.emitError(
                        traceId,
                        TextUtils.isEmpty(errorBody)
                                ? "聊天请求失败（HTTP " + statusCode + "）"
                                : errorBody
                );
                return;
            }

            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(stream, StandardCharsets.UTF_8))) {
                String line;
                StringBuilder eventBuffer = new StringBuilder();
                while (isRequestActive(traceId, requestVersion) &&
                        (line = reader.readLine()) != null) {
                    eventBuffer.append(line).append("\n");
                    if (line.trim().isEmpty()) {
                        if (eventBuffer.length() > 0) {
                            ChatForegroundStreamEventBridge.emitChunk(
                                    traceId,
                                    eventBuffer.toString()
                            );
                            eventBuffer.setLength(0);
                        }
                    }
                }
                if (isRequestActive(traceId, requestVersion) && eventBuffer.length() > 0) {
                    ChatForegroundStreamEventBridge.emitChunk(
                            traceId,
                            eventBuffer.toString()
                    );
                }
            }

            if (isRequestActive(traceId, requestVersion)) {
                showCompletionNotificationIfNeeded();
                ChatForegroundStreamEventBridge.emitDone(traceId);
            }
        } catch (IOException e) {
            if (isRequestActive(traceId, requestVersion)) {
                showFailureNotificationIfNeeded("聊天已中断，请返回应用重试");
                ChatForegroundStreamEventBridge.emitError(
                        traceId,
                        "聊天后台服务异常：" + e.getMessage()
                );
            }
        } finally {
            if (isRequestActive(traceId, requestVersion)) {
                activeConnection = null;
                activeTraceId = null;
                stopForeground(STOP_FOREGROUND_REMOVE);
                stopSelf();
            }
        }
    }

    private void cancelActiveRequest() {
        activeRequestVersion++;
        final HttpURLConnection connection = activeConnection;
        if (connection != null) {
            connection.disconnect();
        }
        activeConnection = null;
    }

    private boolean isRequestActive(String traceId, int requestVersion) {
        return requestVersion == activeRequestVersion && TextUtils.equals(traceId, activeTraceId);
    }

    private void startForegroundInternal() {
        createNotificationChannelsIfNeeded();
        final Notification notification = buildRunningNotification();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                    RUNNING_NOTIFICATION_ID,
                    notification,
                    ServiceInfoCompat.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            );
            return;
        }
        startForeground(RUNNING_NOTIFICATION_ID, notification);
    }

    private Notification buildRunningNotification() {
        final PackageManager packageManager = getPackageManager();
        Intent launchIntent = buildLaunchIntent(packageManager);
        PendingIntent pendingIntent = null;
        if (launchIntent != null) {
            pendingIntent = buildLaunchPendingIntent(launchIntent);
        }

        final NotificationCompat.Builder builder = new NotificationCompat.Builder(
                this,
                RUNNING_NOTIFICATION_CHANNEL_ID
        )
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("练呗正在生成回复")
                .setContentText("返回应用可继续查看聊天进度")
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setPriority(NotificationCompat.PRIORITY_LOW);
        if (pendingIntent != null) {
            builder.setContentIntent(pendingIntent);
        }
        return builder.build();
    }

    private void createNotificationChannelsIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return;
        }
        final NotificationManager notificationManager =
                (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (notificationManager == null) {
            return;
        }
        NotificationChannel channel =
                notificationManager.getNotificationChannel(RUNNING_NOTIFICATION_CHANNEL_ID);
        if (channel == null) {
            channel = new NotificationChannel(
                    RUNNING_NOTIFICATION_CHANNEL_ID,
                    "聊天后台任务",
                    NotificationManager.IMPORTANCE_LOW
            );
            channel.setDescription("用于保持 Coze 聊天在后台继续生成回复");
            notificationManager.createNotificationChannel(channel);
        }

        NotificationChannel resultChannel =
                notificationManager.getNotificationChannel(RESULT_NOTIFICATION_CHANNEL_ID);
        if (resultChannel != null) {
            return;
        }
        resultChannel = new NotificationChannel(
                RESULT_NOTIFICATION_CHANNEL_ID,
                "聊天完成提醒",
                NotificationManager.IMPORTANCE_DEFAULT
        );
        resultChannel.setDescription("用于提醒用户 Coze 聊天已经完成或失败");
        notificationManager.createNotificationChannel(resultChannel);
    }

    private void showCompletionNotificationIfNeeded() {
        if (!shouldShowResultNotification()) {
            return;
        }
        showResultNotification(
                "练呗已收到新回复",
                "点击返回应用查看完整内容"
        );
    }

    private void showFailureNotificationIfNeeded(String contentText) {
        if (!shouldShowResultNotification()) {
            return;
        }
        showResultNotification(
                "练呗聊天已中断",
                contentText
        );
    }

    private boolean shouldShowResultNotification() {
        return areNotificationsEnabled() && !isAppInForeground();
    }

    private boolean areNotificationsEnabled() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            return true;
        }
        final NotificationManager notificationManager =
                (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        return notificationManager == null || notificationManager.areNotificationsEnabled();
    }

    private boolean isAppInForeground() {
        final ActivityManager activityManager =
                (ActivityManager) getSystemService(ACTIVITY_SERVICE);
        if (activityManager == null) {
            return false;
        }
        if (activityManager.getRunningAppProcesses() == null) {
            return false;
        }
        final String packageName = getPackageName();
        for (ActivityManager.RunningAppProcessInfo processInfo :
                activityManager.getRunningAppProcesses()) {
            if (processInfo == null || !TextUtils.equals(packageName, processInfo.processName)) {
                continue;
            }
            return processInfo.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
                    || processInfo.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE;
        }
        return false;
    }

    private void showResultNotification(String title, String contentText) {
        final NotificationManager notificationManager =
                (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (notificationManager == null) {
            return;
        }
        createNotificationChannelsIfNeeded();
        final PackageManager packageManager = getPackageManager();
        final Intent launchIntent = buildLaunchIntent(packageManager);
        PendingIntent pendingIntent = null;
        if (launchIntent != null) {
            pendingIntent = buildLaunchPendingIntent(launchIntent);
        }
        final NotificationCompat.Builder builder = new NotificationCompat.Builder(
                this,
                RESULT_NOTIFICATION_CHANNEL_ID
        )
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(contentText)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(contentText))
                .setAutoCancel(true)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setCategory(NotificationCompat.CATEGORY_MESSAGE);
        if (pendingIntent != null) {
            builder.setContentIntent(pendingIntent);
        }
        notificationManager.notify(RESULT_NOTIFICATION_ID, builder.build());
    }

    @Nullable
    private Intent buildLaunchIntent(PackageManager packageManager) {
        Intent launchIntent = packageManager.getLaunchIntentForPackage(getPackageName());
        if (launchIntent == null) {
            return null;
        }
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        return launchIntent;
    }

    private PendingIntent buildLaunchPendingIntent(Intent launchIntent) {
        final int flags = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                ? PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
                : PendingIntent.FLAG_UPDATE_CURRENT;
        return PendingIntent.getActivity(this, 0, launchIntent, flags);
    }

    private String readAll(InputStream stream) throws IOException {
        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(stream, StandardCharsets.UTF_8))) {
            StringBuilder builder = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) {
                if (builder.length() > 0) {
                    builder.append('\n');
                }
                builder.append(line);
            }
            return builder.toString();
        }
    }

    private static final class ServiceInfoCompat {
        private static final int FOREGROUND_SERVICE_TYPE_DATA_SYNC = 0x00000001;

        private ServiceInfoCompat() {}
    }
}
