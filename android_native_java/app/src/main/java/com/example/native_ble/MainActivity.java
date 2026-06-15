package com.example.native_ble;

import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.Build;
import android.Manifest;
import android.view.View;
import android.widget.AdapterView;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Spinner;
import android.widget.TextView;
import android.widget.Toast;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import android.widget.ProgressBar;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Date;
import java.util.List;
import java.util.Locale;

public class MainActivity extends AppCompatActivity implements AndroidBleService.BleCallback {
    private static final int PERMISSION_REQUEST_CODE = 100;

    private Spinner deviceSpinner;
    private TextView macText;
    private Button connectBtn;
    private TextView statusText;

    // Dashboards
    private LinearLayout bpwPanel;
    private LinearLayout pillboxPanel;
    private LinearLayout tempPanel;
    private LinearLayout lepodPanel;

    // BPW Views
    private TextView bpwHrText;
    private TextView bpwSpo2Text;
    private TextView bpwBpText;

    // Pill Box Views
    private android.widget.ImageButton pillboxRefreshBtn;
    private TextView pillboxBatteryText;
    private ProgressBar pillboxBatteryBar;
    private TextView pillboxFwText;
    private TextView pillboxSerialText;
    private Button pillboxSyncBtn;
    private Button pillboxAlarmsBtn;
    private Spinner alarmSlotSpinner;
    private EditText alarmHourInput;
    private EditText alarmMinuteInput;
    private Button pillboxSetAlarmBtn;

    // Temp Views
    private TextView tempCelsiusText;
    private TextView tempFahrenheitText;
    private TextView tempRawHexText;

    // Lepod Views
    private TextView lepodHrText;
    private Button lepodRecordBtn;
    private boolean lepodRecording = false;

    // Console Views
    private TextView clearLogsBtn;
    private ScrollView consoleScroll;
    private TextView consoleLogText;

    // ECG Plot Views
    private final ECGPlotView[] ecgPlotViews = new ECGPlotView[12];
    private static final String[] LEAD_NAMES = {"I", "II", "III", "aVR", "aVL", "aVF", "V1", "V2", "V3", "V4", "V5", "V6"};
    private LinearLayout lepodGraphsContainer;

    // Service & State
    private AndroidBleService bleService;
    private boolean connected = false;
    private String activeDevice = "BPW1 Health Watch";
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final SimpleDateFormat timeFormat = new SimpleDateFormat("HH:mm:ss", Locale.getDefault());

    private long lastDisplayedHrTime = 0;
    private long lastDisplayedBpTime = 0;
    private long lastDisplayedSpO2Time = 0;

    private final List<Integer> rxBuffer = new ArrayList<>();
    private Runnable pendingAlarmCommitRunnable;



    private static final String[] DEVICES = {
        "BPW1 Health Watch",
        "Hipee Smart Pill Box",
        "Temperature Sensor",
        "Lepod Pro"
    };

    private static final String[] MACS = {
        "41:42:D2:A9:A8:3C",
        "E0:80:9E:1C:63:45",
        "A4:C1:00:00:01:C8",
        "D4:79:6B:AB:20:D9"
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);

        // Bind layouts
        deviceSpinner = findViewById(R.id.device_spinner);
        macText = findViewById(R.id.mac_text);
        connectBtn = findViewById(R.id.connect_btn);
        statusText = findViewById(R.id.status_text);

        // Bind Panels
        bpwPanel = findViewById(R.id.bpw_panel);
        pillboxPanel = findViewById(R.id.pillbox_panel);
        tempPanel = findViewById(R.id.temp_panel);
        lepodPanel = findViewById(R.id.lepod_panel);

        // Bind BPW Views
        bpwHrText = findViewById(R.id.bpw_hr_text);
        bpwSpo2Text = findViewById(R.id.bpw_spo2_text);
        bpwBpText = findViewById(R.id.bpw_bp_text);

        // Bind Pill Box Views
        pillboxRefreshBtn = findViewById(R.id.pillbox_refresh_btn);
        pillboxBatteryText = findViewById(R.id.pillbox_battery_text);
        pillboxBatteryBar = findViewById(R.id.pillbox_battery_bar);
        pillboxFwText = findViewById(R.id.pillbox_fw_text);
        pillboxSerialText = findViewById(R.id.pillbox_serial_text);
        pillboxSyncBtn = findViewById(R.id.pillbox_sync_btn);
        pillboxAlarmsBtn = findViewById(R.id.pillbox_alarms_btn);
        alarmSlotSpinner = findViewById(R.id.alarm_slot_spinner);
        alarmHourInput = findViewById(R.id.alarm_hour_input);
        alarmMinuteInput = findViewById(R.id.alarm_minute_input);
        pillboxSetAlarmBtn = findViewById(R.id.pillbox_set_alarm_btn);

        // Bind Temp Views
        tempCelsiusText = findViewById(R.id.temp_celsius_text);
        tempFahrenheitText = findViewById(R.id.temp_fahrenheit_text);
        tempRawHexText = findViewById(R.id.temp_raw_hex_text);

        // Bind Lepod Views
        lepodHrText = findViewById(R.id.lepod_hr_text);
        lepodRecordBtn = findViewById(R.id.lepod_record_btn);
        lepodGraphsContainer = findViewById(R.id.lepod_graphs_container);
        setupLepodGraphs();

        // Bind Console Views
        clearLogsBtn = findViewById(R.id.clear_logs_btn);
        consoleScroll = findViewById(R.id.console_scroll);
        consoleLogText = findViewById(R.id.console_log_text);

        setupSpinners();
        checkPermissionsAndInit();
        setupControlListeners();
        updateActiveDeviceUI();
    }

    private void setupSpinners() {
        ArrayAdapter<String> adapter = new ArrayAdapter<>(this, android.R.layout.simple_spinner_item, DEVICES);
        adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        deviceSpinner.setAdapter(adapter);

        deviceSpinner.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener() {
            @Override
            public void onItemSelected(AdapterView<?> parent, View view, int position, long id) {
                activeDevice = DEVICES[position];
                macText.setText("MAC: " + MACS[position]);
                updateActiveDeviceUI();
            }
            @Override
            public void onNothingSelected(AdapterView<?> parent) {}
        });

        ArrayAdapter<Integer> slotAdapter = new ArrayAdapter<>(this, android.R.layout.simple_spinner_item, new Integer[]{1, 2, 3, 4});
        slotAdapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        alarmSlotSpinner.setAdapter(slotAdapter);
    }

    private void checkPermissionsAndInit() {
        List<String> permissionsNeeded = new ArrayList<>();
        permissionsNeeded.add(Manifest.permission.ACCESS_FINE_LOCATION);

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            permissionsNeeded.add(Manifest.permission.BLUETOOTH_SCAN);
            permissionsNeeded.add(Manifest.permission.BLUETOOTH_CONNECT);
        }

        List<String> requestList = new ArrayList<>();
        for (String p : permissionsNeeded) {
            if (ActivityCompat.checkSelfPermission(this, p) != PackageManager.PERMISSION_GRANTED) {
                requestList.add(p);
            }
        }

        if (!requestList.isEmpty()) {
            ActivityCompat.requestPermissions(this, requestList.toArray(new String[0]), PERMISSION_REQUEST_CODE);
        } else {
            initService();
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions, @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        initService();
    }

    private void initService() {
        bleService = new AndroidBleService(this, this);
        appendLog("App Initialized. Mode: Live Bluetooth");
    }

    private void setupControlListeners() {
        connectBtn.setOnClickListener(v -> {
            if (connected) {
                bleService.disconnect();
            } else {
                int pos = deviceSpinner.getSelectedItemPosition();
                String mac = MACS[pos];
                String service = getServiceUuid(activeDevice);
                String write = getWriteUuid(activeDevice);
                String notify = getNotifyUuid(activeDevice);
                bleService.connect(mac, service, write, notify);
            }
        });

        // Pill Box Actions
        pillboxRefreshBtn.setOnClickListener(v -> requestPillBoxDeviceInfo());
        pillboxSyncBtn.setOnClickListener(v -> syncPillBoxTime());
        pillboxAlarmsBtn.setOnClickListener(v -> requestPillBoxAlarms());
        pillboxSetAlarmBtn.setOnClickListener(v -> setPillBoxAlarm());

        // Lepod Record
        lepodRecordBtn.setOnClickListener(v -> toggleLepodRecording());

        // Console Actions
        clearLogsBtn.setOnClickListener(v -> clearConsoleLogs());
    }

    private void updateActiveDeviceUI() {
        bpwPanel.setVisibility(View.GONE);
        pillboxPanel.setVisibility(View.GONE);
        tempPanel.setVisibility(View.GONE);
        lepodPanel.setVisibility(View.GONE);

        if (connected) {
            if ("BPW1 Health Watch".equals(activeDevice)) {
                bpwPanel.setVisibility(View.VISIBLE);
            } else if ("Hipee Smart Pill Box".equals(activeDevice)) {
                pillboxPanel.setVisibility(View.VISIBLE);
            } else if ("Temperature Sensor".equals(activeDevice)) {
                tempPanel.setVisibility(View.VISIBLE);
            } else if ("Lepod Pro".equals(activeDevice)) {
                lepodPanel.setVisibility(View.VISIBLE);
            }
        }

        // Reset display values
        bpwHrText.setText("--");
        bpwSpo2Text.setText("--");
        bpwBpText.setText("-- / -- mmHg");

        pillboxBatteryText.setText("Battery: --%");
        pillboxBatteryBar.setProgress(0);
        pillboxFwText.setText("Firmware: --");
        pillboxSerialText.setText("Serial: --");

        tempCelsiusText.setText("-- °C");
        tempFahrenheitText.setText("-- °F");
        tempRawHexText.setText("--");

        lepodHrText.setText("HR: -- bpm");
        for (ECGPlotView plot : ecgPlotViews) {
            if (plot != null) plot.clear();
        }
        lepodRecording = false;
        lepodRecordBtn.setText("START RECORDING");

        appendLog("Switched active device profile to: " + activeDevice);
    }

    private void updateConnectionUI() {
        if (connected) {
            connectBtn.setText("DISCONNECT");
            connectBtn.setBackgroundColor(Color.RED);
            connectBtn.setTextColor(Color.WHITE);
            statusText.setText("CONNECTED");
            statusText.setTextColor(Color.GREEN);
            deviceSpinner.setEnabled(false);
        } else {
            connectBtn.setText("CONNECT");
            connectBtn.setBackgroundColor(Color.parseColor("#00FFCC"));
            connectBtn.setTextColor(Color.BLACK);
            statusText.setText("DISCONNECTED");
            statusText.setTextColor(Color.RED);
            deviceSpinner.setEnabled(true);
        }
    }

    private void appendLog(String msg) {
        android.util.Log.d("AetherHealth", msg);
        runOnUiThread(() -> {
            String time = timeFormat.format(new Date());
            consoleLogText.append("[" + time + "] " + msg + "\n");
            consoleScroll.post(() -> consoleScroll.fullScroll(View.FOCUS_DOWN));
        });
    }

    private void clearConsoleLogs() {
        consoleLogText.setText("");
    }



    @Override
    public void onLog(String msg) {
        appendLog(msg);
    }

    @Override
    public void onConnectionStateChange(boolean isConnected) {
        handler.post(() -> {
            connected = isConnected;
            updateConnectionUI();
            updateActiveDeviceUI();
            if (connected) {
                rxBuffer.clear();
                lastDisplayedHrTime = 0;
                lastDisplayedBpTime = 0;
                lastDisplayedSpO2Time = 0;
                appendLog("✅ Connected to " + activeDevice + "!");
                if ("Hipee Smart Pill Box".equals(activeDevice)) {
                    requestPillBoxDeviceInfo();
                } else if ("Lepod Pro".equals(activeDevice)) {
                    runLepodInitSequence();
                }
            } else {
                rxBuffer.clear();
                appendLog("❌ Disconnected.");
            }
        });
    }



    private void processWatchPacket(List<Integer> packet) {
        int cmd = packet.get(4) & 0xFF;
        int key = packet.get(6) & 0xFF;
        if (cmd == 0x03) {
            int valLen = ((packet.get(7) & 0xFF) << 8) | (packet.get(8) & 0xFF);
            if (packet.size() < 9 + valLen) return;
            List<Integer> keyValue = packet.subList(9, 9 + valLen);
            if (keyValue.size() < 4) return;

            int timestampVal = ((keyValue.get(0) & 0xFF) << 8) | (keyValue.get(1) & 0xFF);
            int year = 2000 + ((timestampVal >> 9) & 0x3F);
            int month = (timestampVal >> 5) & 0x0F;
            int day = timestampVal & 0x1F;
            int count = keyValue.get(3) & 0xFF;

            int itemOffset = 4;
            for (int i = 0; i < count; i++) {
                if (itemOffset + 8 > keyValue.size()) break;
                List<Integer> itemBytes = keyValue.subList(itemOffset, itemOffset + 8);
                int seconds = ((itemBytes.get(0) & 0xFF) << 24) |
                              ((itemBytes.get(1) & 0xFF) << 16) |
                              ((itemBytes.get(2) & 0xFF) << 8) |
                              (itemBytes.get(3) & 0xFF);

                long readingTime = getReadingTimeInMillis(year, month, day, seconds);

                if (key == 0x00) { // Heart Rate
                    int baseHR = itemBytes.get(7) & 0xFF;
                    if (baseHR > 0 && readingTime > lastDisplayedHrTime) {
                        bpwHrText.setText(baseHR + " bpm");
                        appendLog("Parsed HR: " + baseHR + " bpm");
                        lastDisplayedHrTime = readingTime;
                    }
                } else if (key == 0x01) { // Blood Pressure
                    int baseSys = itemBytes.get(6) & 0xFF;
                    int baseDia = itemBytes.get(7) & 0xFF;
                    if (baseSys > 0 && baseDia > 0 && readingTime > lastDisplayedBpTime) {
                        bpwBpText.setText(baseSys + " / " + baseDia + " mmHg");
                        appendLog("Parsed BP: " + baseSys + "/" + baseDia + " mmHg");
                        lastDisplayedBpTime = readingTime;
                    }
                } else if (key == 0x02) { // Blood Oxygen
                    int baseO2 = itemBytes.get(7) & 0xFF;
                    if (baseO2 > 0 && readingTime > lastDisplayedSpO2Time) {
                        bpwSpo2Text.setText(baseO2 + "%");
                        appendLog("Parsed SpO2: " + baseO2 + "%");
                        lastDisplayedSpO2Time = readingTime;
                    }
                }
                itemOffset += 8;
            }
        }
    }

    // --- Pill Box Commands & Parsing ---
    private void requestPillBoxDeviceInfo() {
        if (!connected) return;
        List<Integer> packet = PillBoxProtocol.buildGetDeviceInfo();
        bleService.write(packet);
        appendLog("📤 TX (Pill Box Get Info)");
    }

    private void syncPillBoxTime() {
        if (!connected) return;
        List<Integer> packet = PillBoxProtocol.buildSyncTime();
        bleService.write(packet);
        appendLog("📤 TX (Pill Box Sync Time)");
    }

    private void requestPillBoxAlarms() {
        if (!connected) return;
        List<Integer> packet = PillBoxProtocol.buildGetAlarmStatus();
        bleService.write(packet);
        appendLog("📤 TX (Pill Box Get Alarms)");
    }

    private void setPillBoxAlarm() {
        if (!connected) return;
        try {
            int slot = (Integer) alarmSlotSpinner.getSelectedItem();
            int hour = Integer.parseInt(alarmHourInput.getText().toString().trim());
            int minute = Integer.parseInt(alarmMinuteInput.getText().toString().trim());

            if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                Toast.makeText(this, "Invalid time values", Toast.LENGTH_SHORT).show();
                return;
            }

            // Timezone calculations: replicate Flutter alarm time sync
            java.util.Calendar localNow = java.util.Calendar.getInstance();
            java.util.Calendar alarmTimeLocal = java.util.Calendar.getInstance();
            alarmTimeLocal.set(java.util.Calendar.HOUR_OF_DAY, hour);
            alarmTimeLocal.set(java.util.Calendar.MINUTE, minute);
            alarmTimeLocal.set(java.util.Calendar.SECOND, 0);
            alarmTimeLocal.set(java.util.Calendar.MILLISECOND, 0);

            if (alarmTimeLocal.before(localNow)) {
                alarmTimeLocal.add(java.util.Calendar.DAY_OF_YEAR, 1);
            }
            
            // The device expects the alarm time in CST (GMT+8) seconds since midnight.
            java.util.Calendar alarmTimeCst = java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("UTC"));
            alarmTimeCst.setTimeInMillis(alarmTimeLocal.getTimeInMillis());
            alarmTimeCst.add(java.util.Calendar.HOUR_OF_DAY, 8); // Add 8 hours to UTC

            int secondsSinceMidnightCst = (alarmTimeCst.get(java.util.Calendar.HOUR_OF_DAY) * 3600) + 
                                           (alarmTimeCst.get(java.util.Calendar.MINUTE) * 60);

            appendLog(String.format(Locale.getDefault(), "Scheduling Alarm slot %d for %02d:%02d in CST time (seconds: %d).", 
                slot, hour, minute, secondsSinceMidnightCst));
            
            // Step 1: Prep write (ring pattern = 0)
            List<Integer> packet1 = PillBoxProtocol.buildSetAlarm(slot, true, 0x01, secondsSinceMidnightCst, 0x00);
            bleService.write(packet1);
            appendLog("📤 TX (Set Alarm Prep)");

            // Create the commit runnable (Step 2)
            pendingAlarmCommitRunnable = () -> {
                if (connected) {
                    List<Integer> packet2 = PillBoxProtocol.buildSetAlarm(slot, true, 0x01, secondsSinceMidnightCst, 0x7F);
                    bleService.write(packet2);
                    appendLog("📤 TX (Set Alarm Commit)");
                }
            };

            // Post a fallback delay of 1200ms in case we don't get the notify
            handler.postDelayed(() -> {
                if (pendingAlarmCommitRunnable != null) {
                    pendingAlarmCommitRunnable.run();
                    pendingAlarmCommitRunnable = null;
                }
            }, 1200);

        } catch (NumberFormatException e) {
            Toast.makeText(this, "Please enter hour and minute values", Toast.LENGTH_SHORT).show();
        }
    }

    private void parsePillBoxNotification(List<Integer> packet) {
        if (packet.size() < 3) return;
        int cmdId = packet.get(2) & 0xFF;
        List<Integer> data = packet.size() > 3 ? packet.subList(3, packet.size() - 1) : new ArrayList<>();

        if (cmdId == 0x04) { // Device info response
            if (data.size() < 3) return;
            int battery = data.get(0) & 0xFF;
            int firmware = data.get(2) & 0xFF;
            StringBuilder serialSb = new StringBuilder();
            for (int i = 3; i < data.size() && i < 11; i++) {
                serialSb.append(String.format("%02X", data.get(i) & 0xFF));
                if (i < 10 && i < data.size() - 1) serialSb.append(":");
            }
            pillboxBatteryText.setText("Battery: " + battery + "%");
            pillboxBatteryBar.setProgress(battery);
            pillboxFwText.setText("Firmware: v" + (firmware / 10) + "." + (firmware % 10));
            pillboxSerialText.setText("Serial: " + serialSb.toString().toUpperCase());
            appendLog("🔋 Pill Box Info: Battery=" + battery + "%, FW=v" + (firmware/10) + "." + (firmware%10));
        } else if (cmdId == 0x31) { // Set Alarm Ack
            if (data.isEmpty()) return;
            int status = data.get(0) & 0xFF;
            String statusStr = status == 0x01 ? "Success" : status == 0x02 ? "Pending" : "Unknown";
            appendLog("🔔 Alarm ACK status: " + statusStr);
            
            if (status == 0x02 && pendingAlarmCommitRunnable != null) {
                // Execute immediately after 50ms safety delay
                handler.postDelayed(() -> {
                    if (pendingAlarmCommitRunnable != null) {
                        pendingAlarmCommitRunnable.run();
                        pendingAlarmCommitRunnable = null;
                    }
                }, 50);
            }
        } else if (cmdId == 0x32) { // Alarm Status Response
            StringBuilder sb = new StringBuilder();
            for (int b : data) {
                sb.append(String.format("%02X ", b & 0xFF));
            }
            appendLog("⏰ Alarm Status Data: " + sb.toString());
        }
    }

    // --- Lepod Pro Sequence & Simulation ---
    private int lepodTxSeq = 0x5E;
    private final Handler lepodPollHandler = new Handler(Looper.getMainLooper());
    private Runnable lepodPollRunnable;
    private LepodDecompressor lepodDecompressor;

    private void runLepodInitSequence() {
        lepodTxSeq = 0x5E;
        lepodDecompressor = null;
        if (lepodPollRunnable != null) {
            lepodPollHandler.removeCallbacks(lepodPollRunnable);
        }

        // Send Time Sync
        handler.postDelayed(() -> {
            if (connected) {
                java.util.Calendar cal = java.util.Calendar.getInstance();
                List<Integer> timePayload = Arrays.asList(
                    cal.get(java.util.Calendar.YEAR) & 0xFF,
                    (cal.get(java.util.Calendar.YEAR) >> 8) & 0xFF,
                    cal.get(java.util.Calendar.MONTH) + 1,
                    cal.get(java.util.Calendar.DAY_OF_MONTH),
                    cal.get(java.util.Calendar.HOUR_OF_DAY),
                    cal.get(java.util.Calendar.MINUTE),
                    cal.get(java.util.Calendar.SECOND)
                );
                sendLepodCommand(0xEC, timePayload);
                appendLog("📤 TX (Lepod Sync Time)");
            }
        }, 100);

        // Get Battery
        handler.postDelayed(() -> {
            if (connected) {
                sendLepodCommand(0x09, Collections.emptyList());
                appendLog("📤 TX (Lepod Get Battery)");
            }
        }, 400);

        // Get Info
        handler.postDelayed(() -> {
            if (connected) {
                sendLepodCommand(0xE1, Collections.emptyList());
                appendLog("📤 TX (Lepod Get Info)");
            }
        }, 700);

        // Start Poll loop
        lepodPollRunnable = new Runnable() {
            @Override
            public void run() {
                if (connected && "Lepod Pro".equals(activeDevice)) {
                    sendLepodCommand(0x03, Collections.emptyList());
                    lepodPollHandler.postDelayed(this, 200);
                }
            }
        };
        lepodPollHandler.postDelayed(lepodPollRunnable, 1000);
    }

    private void sendLepodCommand(int cmd, List<Integer> payload) {
        int seq = lepodTxSeq++;
        int len = payload.size();
        List<Integer> packet = new ArrayList<>();
        packet.add(0xA5);
        packet.add(cmd);
        packet.add((~cmd) & 0xFF);
        packet.add(0x00);
        packet.add(seq);
        packet.add(len & 0xFF);
        packet.add((len >> 8) & 0xFF);
        packet.addAll(payload);
        packet.add(calculateCrc8(packet));
        bleService.write(packet);
    }

    private int calculateCrc8(List<Integer> data) {
        int crc = 0x00;
        for (int b : data) {
            crc ^= b;
            for (int i = 0; i < 8; i++) {
                if ((crc & 0x80) != 0) {
                    crc = ((crc << 1) ^ 0x07) & 0xFF;
                } else {
                    crc = (crc << 1) & 0xFF;
                }
            }
        }
        return crc;
    }

    private void toggleLepodRecording() {
        if (!connected) return;
        lepodRecording = !lepodRecording;
        if (lepodRecording) {
            lepodRecordBtn.setText("STOP RECORDING");
            appendLog("ECG recording started...");
        } else {
            lepodRecordBtn.setText("START RECORDING");
            appendLog("ECG recording stopped.");
        }
    }

    private final List<Integer> lepodBuffer = new ArrayList<>();

    private void parseLepodNotification(List<Integer> packet) {
        lepodBuffer.addAll(packet);

        while (!lepodBuffer.isEmpty()) {
            if ((lepodBuffer.get(0) & 0xFF) != 0xA5) {
                lepodBuffer.remove(0);
                continue;
            }
            if (lepodBuffer.size() < 8) break;

            int cmd = lepodBuffer.get(1) & 0xFF;
            int notCmd = lepodBuffer.get(2) & 0xFF;
            if (cmd != ((~notCmd) & 0xFF)) {
                lepodBuffer.remove(0);
                continue;
            }

            int len = (lepodBuffer.get(5) & 0xFF) | ((lepodBuffer.get(6) & 0xFF) << 8);
            int totalLen = 8 + len;

            if (lepodBuffer.size() < totalLen) break;

            List<Integer> fullPacket = new ArrayList<>(lepodBuffer.subList(0, totalLen));
            lepodBuffer.subList(0, totalLen).clear();

            int receivedCrc = fullPacket.get(fullPacket.size() - 1) & 0xFF;
            int calculatedCrc = calculateCrc8(fullPacket.subList(0, fullPacket.size() - 1));
            if (receivedCrc != calculatedCrc) {
                appendLog("Lepod Pro checksum failure!");
                continue;
            }

            int type = fullPacket.get(3) & 0xFF;
            if (type != 0x01) continue; // Ignore echoes

            List<Integer> payload = fullPacket.subList(7, 7 + len);

            if (cmd == 0x03) { // ECG
                if (payload.size() >= 40) {
                    int leadType = payload.get(21) & 0xFF;
                    int leadOffByte = payload.get(22) & 0xFF;
                    boolean leadOff = (leadOffByte & 0x07) != 0;
                    int heartRate = (payload.get(24) & 0xFF) | ((payload.get(25) & 0xFF) << 8);

                    lepodHrText.setText("HR: " + (leadOff ? "--" : heartRate) + " bpm");

                    if (!leadOff && payload.size() > 40) {
                        int expectedChannels = (leadType == 0) ? 8 : 4;
                        if (lepodDecompressor == null || lepodDecompressor.channelCount != expectedChannels) {
                            lepodDecompressor = new LepodDecompressor(expectedChannels);
                        }

                        List<Integer> waveBytes = payload.subList(40, payload.size());
                        for (int b : waveBytes) {
                            List<Integer> frame = lepodDecompressor.decodeByte(b);
                            if (frame != null) {
                                double valV6 = 0.0;
                                double valI  = 0.0;
                                double valII = 0.0;
                                double valV1 = 0.0;
                                double valV2 = 0.0;
                                double valV3 = 0.0;
                                double valV4 = 0.0;
                                double valV5 = 0.0;

                                if (expectedChannels == 8) {
                                    valV6 = frame.get(0) * 0.0024414062;
                                    valI  = frame.get(1) * 0.0024414062;
                                    valII = frame.get(2) * 0.0024414062;
                                    valV1 = frame.get(3) * 0.0024414062;
                                    valV2 = frame.get(4) * 0.0024414062;
                                    valV3 = frame.get(5) * 0.0024414062;
                                    valV4 = frame.get(6) * 0.0024414062;
                                    valV5 = frame.get(7) * 0.0024414062;
                                } else {
                                    valI  = frame.get(1) * 0.0024414062;
                                    valII = frame.get(2) * 0.0024414062;
                                    valV1 = frame.get(3) * 0.0024414062;
                                    valV5 = frame.get(0) * 0.0024414062;
                                }

                                double valIII = valII - valI;
                                double valAVR = -(valI + valII) / 2.0;
                                double valAVL = valI - valII / 2.0;
                                double valAVF = valII - valI / 2.0;

                                double[] leads = {
                                    valI, valII, valIII,
                                    valAVR, valAVL, valAVF,
                                    valV1, valV2, valV3, valV4, valV5, valV6
                                };

                                for (int i = 0; i < 12; i++) {
                                    if (ecgPlotViews[i] != null) {
                                        ecgPlotViews[i].addPoint(leads[i]);
                                    }
                                }
                            }
                        }
                    } else if (leadOff) {
                        for (int i = 0; i < 12; i++) {
                            if (ecgPlotViews[i] != null) {
                                ecgPlotViews[i].addPoint(0.0);
                            }
                        }
                    }
                }
            } else if (cmd == 0x09) { // Battery
                if (payload.size() >= 14) {
                    int battery = payload.get(13) & 0xFF;
                    appendLog("🔋 Lepod Battery: " + battery + "%");
                }
            } else if (cmd == 0xE1) { // Info
                StringBuilder sb = new StringBuilder();
                for (int b : payload) {
                    sb.append((char) (b & 0xFF));
                }
                appendLog("ℹ️ Lepod Device Info: " + sb.toString().trim());
            }
        }
    }

    private static class TempCandidate {
        final String label;
        final double celsius;
        final double fahrenheit;
        TempCandidate(String label, double celsius) {
            this.label = label;
            this.celsius = celsius;
            this.fahrenheit = (celsius * 9.0 / 5.0) + 32.0;
        }
    }

    private List<TempCandidate> extractAllCandidates(List<Integer> bytes) {
        List<TempCandidate> cands = new ArrayList<>();
        if (bytes.size() < 2) return cands;

        // Overlapping 16-bit segments (both Big Endian & Little Endian)
        for (int i = 0; i <= bytes.size() - 2; i++) {
            int rawBE = ((bytes.get(i) & 0xFF) << 8) | (bytes.get(i + 1) & 0xFF);
            int signedBE = rawBE >= 32768 ? rawBE - 65536 : rawBE;

            int rawLE = ((bytes.get(i + 1) & 0xFF) << 8) | (bytes.get(i) & 0xFF);
            int signedLE = rawLE >= 32768 ? rawLE - 65536 : rawLE;

            double valBE10 = signedBE / 10.0;
            double valBE100 = signedBE / 100.0;
            double valLE10 = signedLE / 10.0;
            double valLE100 = signedLE / 100.0;

            addIfReasonable(cands, valBE10, "BE (bytes " + i + "-" + (i+1) + ") /10");
            addIfReasonable(cands, valBE100, "BE (bytes " + i + "-" + (i+1) + ") /100");
            addIfReasonable(cands, valLE10, "LE (bytes " + i + "-" + (i+1) + ") /10");
            addIfReasonable(cands, valLE100, "LE (bytes " + i + "-" + (i+1) + ") /100");
        }

        // Float32 values if 4 bytes exist
        if (bytes.size() >= 4) {
            for (int i = 0; i <= bytes.size() - 4; i++) {
                try {
                    byte[] sub = new byte[4];
                    for (int j = 0; j < 4; j++) {
                        sub[j] = bytes.get(i + j).byteValue();
                    }
                    float floatValLE = java.nio.ByteBuffer.wrap(sub).order(java.nio.ByteOrder.LITTLE_ENDIAN).getFloat();
                    if (floatValLE >= -30.0f && floatValLE <= 120.0f && !Float.isNaN(floatValLE)) {
                        if (floatValLE > 80.0f && floatValLE <= 115.0f) {
                            cands.add(new TempCandidate("Float32 LE (bytes " + i + "-" + (i+3) + ") (assumed F)", (floatValLE - 32.0) * 5.0 / 9.0));
                        } else {
                            cands.add(new TempCandidate("Float32 LE (bytes " + i + "-" + (i+3) + ")", floatValLE));
                        }
                    }
                    float floatValBE = java.nio.ByteBuffer.wrap(sub).order(java.nio.ByteOrder.BIG_ENDIAN).getFloat();
                    if (floatValBE >= -30.0f && floatValBE <= 120.0f && !Float.isNaN(floatValBE)) {
                        if (floatValBE > 80.0f && floatValBE <= 115.0f) {
                            cands.add(new TempCandidate("Float32 BE (bytes " + i + "-" + (i+3) + ") (assumed F)", (floatValBE - 32.0) * 5.0 / 9.0));
                        } else {
                            cands.add(new TempCandidate("Float32 BE (bytes " + i + "-" + (i+3) + ")", floatValBE));
                        }
                    }
                } catch (Exception ignored) {}
            }
        }
        return cands;
    }

    private void addIfReasonable(List<TempCandidate> cands, double value, String label) {
        if (value >= -30.0 && value <= 120.0) {
            if (value > 80.0 && value <= 115.0) {
                cands.add(new TempCandidate(label + " (assumed F)", (value - 32.0) * 5.0 / 9.0));
            } else {
                cands.add(new TempCandidate(label, value));
            }
        }
    }

    @Override
    public void onNotificationReceived(List<Integer> bytes) {
        handler.post(() -> {
            StringBuilder sb = new StringBuilder();
            for (int b : bytes) {
                sb.append(String.format("%02X ", b & 0xFF));
            }
            appendLog("📥 RX: " + sb.toString());

            if ("BPW1 Health Watch".equals(activeDevice)) {
                rxBuffer.addAll(bytes);
                while (!rxBuffer.isEmpty()) {
                    if ((rxBuffer.get(0) & 0xFF) != 0xE0) {
                        rxBuffer.remove(0);
                        continue;
                    }
                    if (rxBuffer.size() < 3) break;

                    int lengthField = ((rxBuffer.get(1) & 0x01) << 8) | (rxBuffer.get(2) & 0xFF);
                    int totalLen = lengthField + 4;

                    if (rxBuffer.size() < totalLen) break;

                    List<Integer> fullPacket = new ArrayList<>(rxBuffer.subList(0, totalLen));
                    rxBuffer.subList(0, totalLen).clear();

                    int receivedSumcheck = fullPacket.get(3) & 0xFF;
                    int sum = 0;
                    for (int i = 0; i < fullPacket.size(); i++) {
                        if (i == 3) continue;
                        sum += (fullPacket.get(i) & 0xFF);
                    }
                    if (receivedSumcheck == (sum & 0xFF)) {
                        processWatchPacket(fullPacket);
                    } else {
                        appendLog("Watch packet checksum mismatch!");
                    }
                }
            } else if ("Hipee Smart Pill Box".equals(activeDevice)) {
                rxBuffer.addAll(bytes);
                while (!rxBuffer.isEmpty()) {
                    if ((rxBuffer.get(0) & 0xFF) != 0x07) {
                        rxBuffer.remove(0);
                        continue;
                    }
                    if (rxBuffer.size() < 2) break;
                    int len = rxBuffer.get(1) & 0xFF;
                    int totalLen = len + 3; // header (0x07) + len_field + payload + checksum
                    if (rxBuffer.size() < totalLen) break;

                    List<Integer> fullPacket = new ArrayList<>(rxBuffer.subList(0, totalLen));
                    rxBuffer.subList(0, totalLen).clear();

                    parsePillBoxNotification(fullPacket);
                }
            } else if ("Temperature Sensor".equals(activeDevice)) {
                StringBuilder hexSb = new StringBuilder();
                for (int b : bytes) {
                    hexSb.append(String.format("%02X ", b & 0xFF));
                }
                tempRawHexText.setText(hexSb.toString().trim());

                List<TempCandidate> candidates = extractAllCandidates(bytes);
                TempCandidate bestCandidate = null;
                double minDiff = Double.MAX_VALUE;

                // Pass 1: look for body temp range (32 - 43 C)
                for (TempCandidate cand : candidates) {
                    double diff = Math.abs(cand.celsius - 36.5);
                    if (diff < minDiff && cand.celsius >= 32.0 && cand.celsius <= 43.0) {
                        minDiff = diff;
                        bestCandidate = cand;
                    }
                }

                // Pass 2: Fallback to indoor temp range (15 - 40 C)
                if (bestCandidate == null) {
                    for (TempCandidate cand : candidates) {
                        double diff = Math.abs(cand.celsius - 24.0);
                        if (diff < minDiff && cand.celsius >= 15.0 && cand.celsius <= 40.0) {
                            minDiff = diff;
                            bestCandidate = cand;
                        }
                    }
                }

                // Fallback pass: any temp candidate closest to 24 C
                if (bestCandidate == null && !candidates.isEmpty()) {
                    for (TempCandidate cand : candidates) {
                        double diff = Math.abs(cand.celsius - 24.0);
                        if (diff < minDiff) {
                            minDiff = diff;
                            bestCandidate = cand;
                        }
                    }
                }

                if (bestCandidate != null) {
                    double temp = bestCandidate.celsius;
                    tempCelsiusText.setText(String.format(Locale.getDefault(), "%.1f °C", temp));
                    tempFahrenheitText.setText(String.format(Locale.getDefault(), "%.1f °F", (temp * 9.0 / 5.0) + 32.0));
                    appendLog(String.format(Locale.getDefault(), "Parsed Temp (" + bestCandidate.label + "): %.1f °C", temp));
                } else {
                    Double parsedTemp = parseTemperature(bytes);
                    if (parsedTemp != null) {
                        tempCelsiusText.setText(String.format(Locale.getDefault(), "%.1f °C", parsedTemp));
                        tempFahrenheitText.setText(String.format(Locale.getDefault(), "%.1f °F", (parsedTemp * 9.0 / 5.0) + 32.0));
                        appendLog(String.format(Locale.getDefault(), "Parsed Temp (standard parsing): %.1f °C", parsedTemp));
                    }
                }
            } else if ("Lepod Pro".equals(activeDevice)) {
                parseLepodNotification(bytes);
            }
        });
    }

    private long getReadingTimeInMillis(int year, int month, int day, int seconds) {
        try {
            java.util.Calendar cal = java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("GMT"));
            cal.set(year, month - 1, day, 0, 0, 0);
            cal.set(java.util.Calendar.MILLISECOND, 0);
            cal.add(java.util.Calendar.SECOND, seconds);
            return cal.getTimeInMillis();
        } catch (Exception e) {
            return 0;
        }
    }

    private Double parseTemperature(List<Integer> bytes) {
        if (bytes == null || bytes.isEmpty()) return null;

        if (bytes.size() >= 5) {
            try {
                int flags = bytes.get(0);
                boolean isFahrenheit = (flags & 0x01) != 0;

                int mantissa = bytes.get(1) | (bytes.get(2) << 8) | (bytes.get(3) << 16);
                int signedMantissa = mantissa >= 0x800000 ? mantissa - 0x1000000 : mantissa;

                int exponent = bytes.get(4);
                int signedExponent = exponent >= 128 ? exponent - 256 : exponent;

                double value = signedMantissa * Math.pow(10.0, signedExponent);
                if (isFahrenheit) {
                    value = (value - 32.0) * 5.0 / 9.0;
                }
                return value;
            } catch (Exception e) {
                // fall through
            }
        }

        if (bytes.size() == 2) {
            try {
                int rawVal = bytes.get(0) | (bytes.get(1) << 8);
                int signedVal = rawVal >= 32768 ? rawVal - 65536 : rawVal;
                if (Math.abs(signedVal) > 500) {
                    return signedVal / 100.0;
                }
                return signedVal / 10.0;
            } catch (Exception e) {
                // fall through
            }
        }

        if (bytes.size() == 4) {
            try {
                byte[] sub = new byte[4];
                for (int i = 0; i < 4; i++) {
                    sub[i] = bytes.get(i).byteValue();
                }
                java.nio.ByteBuffer buffer = java.nio.ByteBuffer.wrap(sub).order(java.nio.ByteOrder.LITTLE_ENDIAN);
                return (double) buffer.getFloat();
            } catch (Exception e) {
                // fall through
            }
        }

        return null;
    }

    @Override
    public void onScanDeviceFound(String name, String mac) {
        handler.post(() -> appendLog("Found: " + name + " [" + mac + "]"));
    }

    private String getServiceUuid(String device) {
        if ("BPW1 Health Watch".equals(device)) return "81eea001-e735-49ec-8a11-7e32cae1e14e";
        if ("Hipee Smart Pill Box".equals(device)) return "6e400001-b5a3-f393-e0a9-e50e24dcca9f";
        if ("Temperature Sensor".equals(device)) return "0000ffe0-0000-1000-8000-00805f9b34fb";
        return "14839ac4-7d7e-415c-9a42-167340cf2339";
    }

    private String getWriteUuid(String device) {
        if ("BPW1 Health Watch".equals(device)) return "81eea003-e735-49ec-8a11-7e32cae1e14e";
        if ("Hipee Smart Pill Box".equals(device)) return "6e400002-b5a3-f393-e0a9-e50e24dcca9f";
        if ("Temperature Sensor".equals(device)) return "0000ffe2-0000-1000-8000-00805f9b34fb";
        return "8b00ace7-eb0b-49b0-bbe9-9aee0a26e1a3";
    }

    private String getNotifyUuid(String device) {
        if ("BPW1 Health Watch".equals(device)) return "81eea002-e735-49ec-8a11-7e32cae1e14e";
        if ("Hipee Smart Pill Box".equals(device)) return "6e400003-b5a3-f393-e0a9-e50e24dcca9f";
        if ("Temperature Sensor".equals(device)) return "0000ffe1-0000-1000-8000-00805f9b34fb";
        return "0734594a-a8e7-4b1a-a6b1-cd5243059a57";
    }
    private void setupLepodGraphs() {
        if (lepodGraphsContainer == null) return;
        lepodGraphsContainer.removeAllViews();

        int heightPx = (int) (100 * getResources().getDisplayMetrics().density);

        for (int i = 0; i < 12; i++) {
            // Create a text view for lead title
            TextView tv = new TextView(this);
            tv.setText(LEAD_NAMES[i]);
            tv.setTextColor(Color.parseColor("#00FFCC"));
            tv.setTextSize(12);
            tv.setPadding(0, 8, 0, 4);

            // Create the plot view
            ECGPlotView plot = new ECGPlotView(this);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                heightPx
            );
            lp.setMargins(0, 0, 0, 8);
            plot.setLayoutParams(lp);

            ecgPlotViews[i] = plot;

            lepodGraphsContainer.addView(tv);
            lepodGraphsContainer.addView(plot);
        }
    }

    @Override
    protected void onDestroy() {
        if (bleService != null) bleService.disconnect();
        if (lepodPollRunnable != null) {
            lepodPollHandler.removeCallbacks(lepodPollRunnable);
        }
        super.onDestroy();
    }
}
