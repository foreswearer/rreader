package io.github.foreswearer.rreader;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.system.Os;
import android.view.View;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.ref.WeakReference;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import org.bloodlang.ui.BloodView;

/**
 * Holds the reader's view, and does the two things only Android can: pick a file, and receive one
 * from another app. Each book is copied into the app's own storage, so that it still opens when the
 * original has moved.
 */
public final class MainActivity extends Activity {
    // The same numbers as in phone.blood.
    private static final int ASK_FILE = 1, ASK_BARS = 2;
    private static final int GOT_BOOK = 1, GOT_TROUBLE = 2;
    private static final int PICK = 7;
    private static final long MOST_BYTES = 512L << 20;

    private static WeakReference<MainActivity> current = new WeakReference<>(null);
    private BloodView view;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        current = new WeakReference<>(this);
        try {
            Os.setenv("RREADER_HOME", getFilesDir().getPath(), true);
        } catch (android.system.ErrnoException e) {
            throw new IllegalStateException(e);
        }
        System.loadLibrary("phone");
        // Draw behind the status and gesture bars; the page keeps clear of them by itself.
        if (Build.VERSION.SDK_INT >= 30) {
            getWindow().setDecorFitsSystemWindows(false);
        } else {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
        view = new BloodView(this, BloodView.Blending.SRGB);
        view.setId(R.id.reader);
        view.setDarkStatusBarIcons(true);
        setContentView(view);
        // After a rotation or a restart the intent is the old one, and the book is already here.
        if (state == null) receive(getIntent());
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        receive(intent);
    }

    /** Called by the Blood side, on the view's thread. */
    static void ask(int what, int value) {
        MainActivity a = current.get();
        if (a == null) return;
        a.runOnUiThread(() -> {
            if (what == ASK_FILE) a.pick();
            if (what == ASK_BARS) a.view.setDarkStatusBarIcons(value == 0);
        });
    }

    private void pick() {
        // Many phones do not know the types of MOBI and AZW3 files, so offer everything.
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
        try {
            startActivityForResult(i, PICK);
        } catch (ActivityNotFoundException e) {
            trouble("This device has no file picker. Open the book from another app and choose Rreader.");
        }
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request == PICK && result == RESULT_OK && data != null && data.getData() != null) take(data.getData());
    }

    private void receive(Intent i) {
        if (i == null) return;
        if (Intent.ACTION_VIEW.equals(i.getAction()) && i.getData() != null) take(i.getData());
        if (Intent.ACTION_SEND.equals(i.getAction())) {
            Uri u = i.getParcelableExtra(Intent.EXTRA_STREAM);
            if (u != null) take(u);
        }
    }

    /** Copies a book in, away from the UI thread, and then opens it. */
    private void take(Uri from) {
        new Thread(() -> {
            String name = nameOf(from);
            File books = new File(getFilesDir(), "books");
            File part = new File(books, ".incoming");
            try {
                Files.createDirectories(books.toPath());
                try (InputStream in = getContentResolver().openInputStream(from); OutputStream out = new FileOutputStream(part)) {
                    if (in == null) throw new java.io.IOException("no stream");
                    byte[] some = new byte[1 << 16];
                    long all = 0;
                    for (int n; (n = in.read(some)) > 0;) {
                        all += n;
                        if (all > MOST_BYTES) throw new java.io.IOException("too large");
                        out.write(some, 0, n);
                    }
                }
                File to = new File(books, name);
                Files.move(part.toPath(), to.toPath(), StandardCopyOption.REPLACE_EXISTING);
                post(GOT_BOOK, to.getPath());
            } catch (Exception e) {
                android.util.Log.w("rreader", "could not copy " + name, e);
                part.delete();
                post(GOT_TROUBLE, name + " could not be copied onto this device.");
            }
        }, "copy-book").start();
    }

    /** The file's own name, made safe to use as one here. */
    private String nameOf(Uri u) {
        String name = null;
        try (Cursor c = getContentResolver().query(u, new String[] {OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (c != null && c.moveToFirst()) name = c.getString(0);
        } catch (RuntimeException e) {
            android.util.Log.w("rreader", "no name for the file", e);
        }
        if (name == null || name.isEmpty()) name = u.getLastPathSegment();
        if (name == null || name.isEmpty()) name = "book";
        name = name.substring(name.lastIndexOf('/') + 1).replaceAll("[\\x00-\\x1f]", " ").trim();
        while (name.startsWith(".")) name = name.substring(1);
        // File names stop at 255 bytes. Keep the end, where the extension is.
        while (name.getBytes(StandardCharsets.UTF_8).length > 200) name = name.substring(1);
        return name.isEmpty() ? "book" : name;
    }

    private void trouble(String say) { post(GOT_TROUBLE, say); }

    private void post(int code, String text) { post(code, text, 0); }

    /** The view takes events only once it is on screen, which a book from another app can beat. */
    private void post(int code, String text, int tries) {
        runOnUiThread(() -> {
            if (!view.postEvent(code, text.getBytes(StandardCharsets.UTF_8)) && tries < 50) {
                view.postDelayed(() -> post(code, text, tries + 1), 100);
            }
        });
    }
}
