package com.kxgcc.radish_coach_app;

import android.os.Handler;
import android.os.Looper;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.EventChannel;

public final class ChatForegroundStreamEventBridge {
    private static final Handler MAIN_HANDLER = new Handler(Looper.getMainLooper());
    private static final ArrayDeque<Map<String, Object>> PENDING_EVENTS = new ArrayDeque<>();
    private static final int MAX_PENDING_EVENTS = 512;
    private static EventChannel.EventSink eventSink;

    private ChatForegroundStreamEventBridge() {}

    public static synchronized void setEventSink(EventChannel.EventSink sink) {
        eventSink = sink;
        flushPendingLocked();
    }

    public static synchronized void clearEventSink() {
        eventSink = null;
    }

    public static void emitChunk(String traceId, String chunk) {
        Map<String, Object> event = new HashMap<>();
        event.put("traceId", traceId);
        event.put("type", "chunk");
        event.put("payload", chunk);
        emit(event);
    }

    public static void emitDone(String traceId) {
        Map<String, Object> event = new HashMap<>();
        event.put("traceId", traceId);
        event.put("type", "done");
        emit(event);
    }

    public static void emitError(String traceId, String message) {
        Map<String, Object> event = new HashMap<>();
        event.put("traceId", traceId);
        event.put("type", "error");
        event.put("payload", message);
        emit(event);
    }

    private static synchronized void emit(Map<String, Object> event) {
        if (eventSink == null) {
            if (PENDING_EVENTS.size() >= MAX_PENDING_EVENTS) {
                PENDING_EVENTS.removeFirst();
            }
            PENDING_EVENTS.addLast(event);
            return;
        }
        dispatchToSink(eventSink, event);
    }

    private static void dispatchToSink(EventChannel.EventSink sink, Map<String, Object> event) {
        MAIN_HANDLER.post(() -> sink.success(event));
    }

    private static void flushPendingLocked() {
        if (eventSink == null || PENDING_EVENTS.isEmpty()) {
            return;
        }
        List<Map<String, Object>> events = new ArrayList<>(PENDING_EVENTS);
        PENDING_EVENTS.clear();
        EventChannel.EventSink sink = eventSink;
        for (Map<String, Object> event : events) {
            dispatchToSink(sink, event);
        }
    }
}
