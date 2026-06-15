package com.example.native_ble;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.util.AttributeSet;
import android.view.View;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public class ECGPlotView extends View {
    private final List<Double> history = Collections.synchronizedList(new ArrayList<>());
    private static final int MAX_POINTS = 300;
    private final Paint gridPaint = new Paint();
    private final Paint wavePaint = new Paint();
    private final int gridColor = Color.parseColor("#334E5D");
    private final int waveColor = Color.parseColor("#00FFCC");
    private final int bgColor = Color.parseColor("#0F2027");

    public ECGPlotView(Context context) {
        super(context);
        init();
    }

    public ECGPlotView(Context context, AttributeSet attrs) {
        super(context, attrs);
        init();
    }

    public ECGPlotView(Context context, AttributeSet attrs, int defStyleAttr) {
        super(context, attrs, defStyleAttr);
        init();
    }

    private void init() {
        gridPaint.setColor(gridColor);
        gridPaint.setStrokeWidth(2f);
        gridPaint.setStyle(Paint.Style.STROKE);

        wavePaint.setColor(waveColor);
        wavePaint.setStrokeWidth(5f);
        wavePaint.setStyle(Paint.Style.STROKE);
        wavePaint.setAntiAlias(true);
    }

    public void addPoint(double val) {
        history.add(val);
        if (history.size() > MAX_POINTS) {
            history.remove(0);
        }
        invalidate(); // Redraws the view
    }

    public void clear() {
        history.clear();
        invalidate();
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        canvas.drawColor(bgColor);

        int w = getWidth();
        int h = getHeight();

        // Draw Grid
        for (int x = 0; x < w; x += 50) {
            canvas.drawLine(x, 0, x, h, gridPaint);
        }
        for (int y = 0; y < h; y += 50) {
            canvas.drawLine(0, y, w, y, gridPaint);
        }

        // Draw Wave
        if (history.isEmpty()) return;

        double yScale = h / 3.0; // Assume values fit -1.5 to +1.5 mV range
        int midY = h / 2;

        synchronized (history) {
            for (int i = 0; i < history.size() - 1; i++) {
                float x1 = (float) i / (MAX_POINTS - 1) * w;
                float x2 = (float) (i + 1) / (MAX_POINTS - 1) * w;

                float y1 = (float) (midY - (history.get(i) * yScale));
                float y2 = (float) (midY - (history.get(i + 1) * yScale));

                canvas.drawLine(x1, y1, x2, y2, wavePaint);
            }
        }
    }
}
