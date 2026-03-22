package com.kxgcc.radish_coach_app;

import android.content.Intent;

import androidx.annotation.NonNull;
import androidx.core.content.ContextCompat;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private static final String APP_LIFECYCLE_CHANNEL = "app_lifecycle_manager";
    private static final String CHAT_STREAM_METHOD_CHANNEL = "coze_chat_background_manager";
    private static final String CHAT_STREAM_EVENT_CHANNEL = "coze_chat_background_events";

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), APP_LIFECYCLE_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("moveToBackground".equals(call.method)) {
                        moveTaskToBack(true);
                        result.success(true);
                        return;
                    }
                    result.notImplemented();
                });

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHAT_STREAM_METHOD_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("startChatStream".equals(call.method)) {
                        String traceId = call.argument("traceId");
                        String url = call.argument("url");
                        String authToken = call.argument("authToken");
                        String bodyJson = call.argument("bodyJson");
                        Intent serviceIntent = new Intent(this, CozeChatForegroundService.class);
                        serviceIntent.setAction(CozeChatForegroundService.ACTION_START_CHAT_STREAM);
                        serviceIntent.putExtra(CozeChatForegroundService.EXTRA_TRACE_ID, traceId);
                        serviceIntent.putExtra(CozeChatForegroundService.EXTRA_URL, url);
                        serviceIntent.putExtra(CozeChatForegroundService.EXTRA_AUTH_TOKEN, authToken);
                        serviceIntent.putExtra(CozeChatForegroundService.EXTRA_BODY_JSON, bodyJson);
                        ContextCompat.startForegroundService(this, serviceIntent);
                        result.success(true);
                        return;
                    }
                    if ("cancelChatStream".equals(call.method)) {
                        String traceId = call.argument("traceId");
                        Intent serviceIntent = new Intent(this, CozeChatForegroundService.class);
                        serviceIntent.setAction(CozeChatForegroundService.ACTION_CANCEL_CHAT_STREAM);
                        serviceIntent.putExtra(CozeChatForegroundService.EXTRA_TRACE_ID, traceId);
                        startService(serviceIntent);
                        result.success(true);
                        return;
                    }
                    result.notImplemented();
                });

        new EventChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHAT_STREAM_EVENT_CHANNEL)
                .setStreamHandler(new EventChannel.StreamHandler() {
                    @Override
                    public void onListen(Object arguments, EventChannel.EventSink events) {
                        ChatForegroundStreamEventBridge.setEventSink(events);
                    }

                    @Override
                    public void onCancel(Object arguments) {
                        ChatForegroundStreamEventBridge.clearEventSink();
                    }
                });
    }
}
