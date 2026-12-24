package com.better16.client;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.os.Bundle;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

public class MainActivity extends Activity implements SurfaceHolder.Callback {
    private static native void nativeStart(Object surface, String folder, String log);

    private static native void nativeCatch(String log);

    private File files;
    private File log;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        files = getFilesDir();
        log = new File(files, "b16.log");
        final Thread.UncaughtExceptionHandler next = Thread.getDefaultUncaughtExceptionHandler();
        Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
            public void uncaughtException(Thread thread, Throwable error) {
                note("CRASH " + android.util.Log.getStackTraceString(error));
                next.uncaughtException(thread, error);
            }
        });
        if (log.exists()) {
            showLog();
        } else {
            startGame();
        }
    }

    private void showLog() {
        final String text = readLog();
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        Button play = new Button(this);
        play.setText("Start");
        Button copy = new Button(this);
        copy.setText("Copy last log");
        TextView view = new TextView(this);
        view.setText(text);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(view);
        page.addView(play);
        page.addView(copy);
        page.addView(scroll);
        play.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) {
                startGame();
            }
        });
        copy.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) {
                ClipboardManager board = (ClipboardManager) getSystemService(CLIPBOARD_SERVICE);
                board.setPrimaryClip(ClipData.newPlainText("b16.log", text));
            }
        });
        setContentView(page);
    }

    private String readLog() {
        try {
            FileInputStream in = new FileInputStream(log);
            try {
                long skip = Math.max(0, log.length() - 12000);
                in.skip(skip);
                byte[] data = new byte[(int) (log.length() - skip)];
                int used = 0;
                int read;
                while (used < data.length && (read = in.read(data, used, data.length - used)) > 0) {
                    used += read;
                }
                return new String(data, 0, used, "UTF-8");
            } finally {
                in.close();
            }
        } catch (IOException e) {
            return e.toString();
        }
    }

    private void note(String text) {
        try {
            FileOutputStream out = new FileOutputStream(log, true);
            try {
                out.write((text + "\n").getBytes("UTF-8"));
            } finally {
                out.close();
            }
        } catch (IOException e) {
            android.util.Log.w("better16", e);
        }
    }

    private void startGame() {
        log.delete();
        note("start, Android " + android.os.Build.VERSION.SDK_INT + " " + android.os.Build.MODEL);
        TextView wait = new TextView(this);
        wait.setText("Setting up...");
        setContentView(wait);
        new Thread() {
            public void run() {
                try {
                    File done = new File(files, "assets.done");
                    long installed = getPackageManager().getPackageInfo(getPackageName(), 0).lastUpdateTime;
                    note("unpack");
                    if (!done.exists() || done.lastModified() < installed) {
                        unpack("content");
                        unpack("android");
                        unpack("shaders");
                        new FileOutputStream(done).close();
                    }
                } catch (Exception e) {
                    throw new RuntimeException(e);
                }
                runOnUiThread(new Runnable() {
                    public void run() {
                        showGame();
                    }
                });
            }
        }.start();
    }

    private void unpack(String path) throws IOException {
        String[] children = getAssets().list(path);
        File target = new File(files, path);
        if (children.length > 0) {
            target.mkdirs();
            for (String child : children) {
                unpack(path + "/" + child);
            }
            return;
        }
        InputStream in = getAssets().open(path);
        OutputStream out = new FileOutputStream(target);
        byte[] buffer = new byte[65536];
        int read;
        while ((read = in.read(buffer)) > 0) {
            out.write(buffer, 0, read);
        }
        out.close();
        in.close();
    }

    private void showGame() {
        note("load catch");
        System.loadLibrary("catch");
        nativeCatch(log.getAbsolutePath());
        note("load fmod");
        System.loadLibrary("fmod");
        org.fmod.FMOD.init(this);
        note("load engine");
        System.loadLibrary("better16");
        note("screen");
        SurfaceView screen = new SurfaceView(this);
        screen.getHolder().addCallback(this);
        FrameLayout layout = new FrameLayout(this);
        layout.addView(screen);
        layout.addView(new GamepadOverlayView(this));
        setContentView(layout);
    }

    public void surfaceCreated(SurfaceHolder holder) {
    }

    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        if (width > height) {
            nativeStart(holder.getSurface(), files.getAbsolutePath(), log.getAbsolutePath());
        }
    }

    public void surfaceDestroyed(SurfaceHolder holder) {
        finishAndRemoveTask();
        android.os.Process.killProcess(android.os.Process.myPid());
    }

    @Override
    public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (focused) {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
        }
    }
}
