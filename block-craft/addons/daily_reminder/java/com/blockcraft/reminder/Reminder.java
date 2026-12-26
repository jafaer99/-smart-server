package com.blockcraft.reminder;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import java.util.Calendar;

/** One notification a day. Uses an inexact alarm, so no special permission is needed. */
public class Reminder extends BroadcastReceiver {
    private static final String PREFS = "daily_reminder";
    private static final String CHANNEL = "daily";
    private static final int ID = 1;
    /** Stops after this many reminders without opening the game. */
    private static final int MAX_UNREAD = 3;

    public static void schedule(Context context, int hour, int minute, boolean skipToday, String title, String text) {
        prefs(context).edit().putInt("hour", hour).putInt("minute", minute).putString("title", title)
                .putString("text", text).putInt("left", MAX_UNREAD).apply();
        notifications(context).cancel(ID);
        setAlarm(context, skipToday);
    }

    public static void cancel(Context context) {
        prefs(context).edit().putInt("left", 0).apply();
        alarms(context).cancel(alarmIntent(context));
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        SharedPreferences prefs = prefs(context);
        int left = prefs.getInt("left", 0);
        if (left <= 0) {
            return;
        }
        if (!Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction())) {
            show(context, prefs);
            left -= 1;
            prefs.edit().putInt("left", left).apply();
        }
        if (left > 0) {
            // Alarms are lost when the phone restarts.
            setAlarm(context, false);
        }
    }

    private static void setAlarm(Context context, boolean skipToday) {
        SharedPreferences prefs = prefs(context);
        Calendar time = Calendar.getInstance();
        time.set(Calendar.HOUR_OF_DAY, prefs.getInt("hour", 19));
        time.set(Calendar.MINUTE, prefs.getInt("minute", 0));
        time.set(Calendar.SECOND, 0);
        if (skipToday || time.getTimeInMillis() <= System.currentTimeMillis()) {
            time.add(Calendar.DAY_OF_MONTH, 1);
        }
        alarms(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time.getTimeInMillis(), alarmIntent(context));
    }

    private static void show(Context context, SharedPreferences prefs) {
        NotificationManager manager = notifications(context);
        Notification.Builder builder;
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(new NotificationChannel(CHANNEL, prefs.getString("title", ""), NotificationManager.IMPORTANCE_DEFAULT));
            builder = new Notification.Builder(context, CHANNEL);
        } else {
            builder = new Notification.Builder(context);
        }
        int icon = context.getResources().getIdentifier("reminder_plane", "drawable", context.getPackageName());
        Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
        builder.setSmallIcon(icon != 0 ? icon : context.getApplicationInfo().icon)
                .setContentTitle(prefs.getString("title", ""))
                .setContentText(prefs.getString("text", ""))
                .setAutoCancel(true);
        if (open != null) {
            builder.setContentIntent(PendingIntent.getActivity(context, ID, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        }
        manager.notify(ID, builder.build());
    }

    private static PendingIntent alarmIntent(Context context) {
        return PendingIntent.getBroadcast(context, ID, new Intent(context, Reminder.class),
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    private static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private static AlarmManager alarms(Context context) {
        return (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
    }

    private static NotificationManager notifications(Context context) {
        return (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
    }
}
