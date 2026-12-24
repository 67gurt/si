package com.better16.client;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.View;

public class GamepadOverlayView extends View {
    private static final int A = 1, B = 1 << 1, X = 1 << 2, Y = 1 << 3;
    private static final int UP = 1 << 4, DOWN = 1 << 5, LEFT = 1 << 6, RIGHT = 1 << 7;
    private static final int LB = 1 << 8, RB = 1 << 9, L3 = 1 << 10, R3 = 1 << 11;
    private static final int MENU = 1 << 12, VIEW = 1 << 13;
    private static final int LT = 1 << 14, RT = 1 << 15;

    private static final class Button {
        final int bit;
        final String label;
        final float ax, x, y, r;
        float cx, cy, radius;

        Button(int bit, String label, float ax, float x, float y, float r) {
            this.bit = bit;
            this.label = label;
            this.ax = ax;
            this.x = x;
            this.y = y;
            this.r = r;
        }
    }

    private static final class Stick {
        final float ax, x, y;
        float cx, cy, radius, dx, dy;
        int pointer = -1;

        Stick(float ax, float x, float y) {
            this.ax = ax;
            this.x = x;
            this.y = y;
        }
    }

    private final Button[] buttons = {
        new Button(LT, "LT", 0f, 0.14f, 0.09f, 0.07f),
        new Button(LB, "LB", 0f, 0.14f, 0.25f, 0.065f),
        new Button(RT, "RT", 1f, -0.14f, 0.09f, 0.07f),
        new Button(RB, "RB", 1f, -0.14f, 0.25f, 0.065f),
        new Button(VIEW, "View", 0.5f, -0.11f, 0.09f, 0.05f),
        new Button(MENU, "Menu", 0.5f, 0.11f, 0.09f, 0.05f),
        new Button(Y, "Y", 1f, -0.27f, 0.39f, 0.065f),
        new Button(X, "X", 1f, -0.40f, 0.52f, 0.065f),
        new Button(B, "B", 1f, -0.14f, 0.52f, 0.065f),
        new Button(A, "A", 1f, -0.27f, 0.65f, 0.065f),
        new Button(UP, "\u25B2", 0f, 0.55f, 0.67f, 0.055f),
        new Button(LEFT, "\u25C0", 0f, 0.44f, 0.78f, 0.055f),
        new Button(RIGHT, "\u25B6", 0f, 0.66f, 0.78f, 0.055f),
        new Button(DOWN, "\u25BC", 0f, 0.55f, 0.89f, 0.055f),
        new Button(L3, "L3", 0f, 0.47f, 0.48f, 0.045f),
        new Button(R3, "R3", 1f, -0.47f, 0.92f, 0.045f),
    };

    private final Stick left = new Stick(0f, 0.24f, 0.62f);
    private final Stick right = new Stick(1f, -0.62f, 0.77f);
    private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint text = new Paint(Paint.ANTI_ALIAS_FLAG);
    private int held;

    public GamepadOverlayView(Context context) {
        super(context);
        text.setColor(0xEEFFFFFF);
        text.setTextAlign(Paint.Align.CENTER);
    }

    private static native void nativeSetPad(int buttons, float lx, float ly, float rx, float ry, float lt, float rt);

    @Override
    protected void onSizeChanged(int w, int h, int oldW, int oldH) {
        for (Button b : buttons) {
            b.cx = b.ax * w + b.x * h;
            b.cy = b.y * h;
            b.radius = b.r * h;
        }
        for (Stick s : new Stick[] { left, right }) {
            s.cx = s.ax * w + s.x * h;
            s.cy = s.y * h;
            s.radius = 0.15f * h;
        }
    }

    @Override
    protected void onDraw(Canvas canvas) {
        for (Button b : buttons) {
            fill.setColor((held & b.bit) != 0 ? 0x99FFFFFF : 0x44000000);
            canvas.drawCircle(b.cx, b.cy, b.radius, fill);
            text.setTextSize(b.radius * (b.label.length() > 2 ? 0.6f : 0.9f));
            canvas.drawText(b.label, b.cx, b.cy + text.getTextSize() * 0.35f, text);
        }
        for (Stick s : new Stick[] { left, right }) {
            fill.setColor(0x44000000);
            canvas.drawCircle(s.cx, s.cy, s.radius, fill);
            fill.setColor(0x99FFFFFF);
            canvas.drawCircle(s.cx + s.dx * s.radius, s.cy + s.dy * s.radius, s.radius * 0.45f, fill);
        }
    }

    @Override
    public boolean onTouchEvent(MotionEvent event) {
        int action = event.getActionMasked();
        int index = event.getActionIndex();

        if (action == MotionEvent.ACTION_CANCEL) {
            releaseAll();
            return true;
        }

        if (action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_POINTER_DOWN) {
            claim(left, event, index);
            claim(right, event, index);
        }

        int lifted = -1;
        if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_POINTER_UP) {
            lifted = event.getPointerId(index);
        }

        int now = 0;
        for (int i = 0; i < event.getPointerCount(); i++) {
            int id = event.getPointerId(i);
            if (id == left.pointer) {
                move(left, event.getX(i), event.getY(i));
            } else if (id == right.pointer) {
                move(right, event.getX(i), event.getY(i));
            } else if (id != lifted) {
                now |= hit(event.getX(i), event.getY(i));
            }
        }

        if (lifted != -1) {
            release(left, lifted);
            release(right, lifted);
        }

        if ((now & ~held) != 0) {
            performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY);
        }
        held = now;
        push();
        return true;
    }

    public void releaseAll() {
        held = 0;
        release(left, left.pointer);
        release(right, right.pointer);
        push();
    }

    private void claim(Stick s, MotionEvent event, int index) {
        float x = event.getX(index) - s.cx;
        float y = event.getY(index) - s.cy;
        if (s.pointer == -1 && x * x + y * y <= s.radius * s.radius * 1.44f) {
            s.pointer = event.getPointerId(index);
        }
    }

    private void move(Stick s, float x, float y) {
        s.dx = (x - s.cx) / s.radius;
        s.dy = (y - s.cy) / s.radius;
        float length = (float) Math.sqrt(s.dx * s.dx + s.dy * s.dy);
        if (length > 1f) {
            s.dx /= length;
            s.dy /= length;
        }
    }

    private void release(Stick s, int pointer) {
        if (s.pointer == pointer) {
            s.pointer = -1;
            s.dx = 0f;
            s.dy = 0f;
        }
    }

    private int hit(float x, float y) {
        for (Button b : buttons) {
            float dx = x - b.cx;
            float dy = y - b.cy;
            float reach = b.radius * 1.15f;
            if (dx * dx + dy * dy <= reach * reach) {
                return b.bit;
            }
        }
        return 0;
    }

    private void push() {
        try {
            nativeSetPad(held & 0x3FFF, left.dx, 0f - left.dy, right.dx, 0f - right.dy,
                    (held & LT) != 0 ? 1f : 0f, (held & RT) != 0 ? 1f : 0f);
        } catch (UnsatisfiedLinkError e) {
        }
        invalidate();
    }
}
