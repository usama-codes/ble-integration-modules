package com.example.native_ble;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@SuppressLint("MissingPermission")
public class AndroidBleService {
    private final Context context;
    private BluetoothAdapter bluetoothAdapter;
    private BluetoothLeScanner scanner;
    private BluetoothGatt gatt;
    private BluetoothGattCharacteristic writeCharacteristic;
    private BluetoothGattCharacteristic notifyCharacteristic;

    private boolean connected = false;
    private final Handler handler = new Handler(Looper.getMainLooper());

    private final BleCallback callback;

    public interface BleCallback {
        void onLog(String msg);
        void onConnectionStateChange(boolean connected);
        void onNotificationReceived(List<Integer> bytes);
        void onScanDeviceFound(String name, String mac);
    }

    public AndroidBleService(Context context, BleCallback callback) {
        this.context = context;
        this.callback = callback;
        initBluetooth();
    }

    private void initBluetooth() {
        try {
            bluetoothAdapter = BluetoothAdapter.getDefaultAdapter();
            if (bluetoothAdapter == null) {
                callback.onLog("BLE hardware not available.");
            } else if (bluetoothAdapter.isEnabled()) {
                scanner = bluetoothAdapter.getBluetoothLeScanner();
                if (scanner == null) {
                    callback.onLog("BLE scanner not available.");
                }
            }
        } catch (Exception e) {
            callback.onLog("Failed to initialize BLE: " + e.getMessage());
        }
    }

    public void startScan() {

        if (bluetoothAdapter != null && !bluetoothAdapter.isEnabled()) {
            callback.onLog("Bluetooth is off. Cannot scan.");
            return;
        }

        if (scanner == null && bluetoothAdapter != null) {
            scanner = bluetoothAdapter.getBluetoothLeScanner();
        }

        if (scanner == null) {
            callback.onLog("Scanner is unavailable.");
            return;
        }

        callback.onLog("Scanning for BLE devices...");
        scanner.startScan(scanCallback);
        // Stop scan after 5 seconds
        handler.postDelayed(this::stopScan, 5000);
    }

    public void stopScan() {
        if (scanner == null) return;
        scanner.stopScan(scanCallback);
        callback.onLog("Scan stopped.");
    }

    private final ScanCallback scanCallback = new ScanCallback() {
        @Override
        public void onScanResult(int callbackType, ScanResult result) {
            BluetoothDevice device = result.getDevice();
            String name = device.getName() != null ? device.getName() : "Unknown";
            callback.onScanDeviceFound(name, device.getAddress());
        }
    };

    public void connect(String mac, String serviceUuid, String writeUuid, String notifyUuid) {
        if (bluetoothAdapter != null && !bluetoothAdapter.isEnabled()) {
            callback.onLog("Bluetooth is turned off. Cannot connect.");
            callback.onConnectionStateChange(false);
            return;
        }

        callback.onLog("Connecting to: " + mac);
        BluetoothDevice device = bluetoothAdapter.getRemoteDevice(mac);
        
        BluetoothGattCallback gattCallback = new BluetoothGattCallback() {
            @Override
            public void onConnectionStateChange(BluetoothGatt gatt, int status, int newState) {
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    callback.onLog("GATT Error: " + status);
                }
                if (newState == BluetoothProfile.STATE_CONNECTED) {
                    callback.onLog("Connected. Discovering services...");
                    gatt.discoverServices();
                } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                    connected = false;
                    callback.onConnectionStateChange(false);
                }
            }

            @Override
            public void onServicesDiscovered(BluetoothGatt gatt, int status) {
                if (status == BluetoothGatt.GATT_SUCCESS) {
                    BluetoothGattService service = gatt.getService(UUID.fromString(serviceUuid));
                    if (service != null) {
                        writeCharacteristic = service.getCharacteristic(UUID.fromString(writeUuid));
                        notifyCharacteristic = service.getCharacteristic(UUID.fromString(notifyUuid));

                        if (notifyCharacteristic != null) {
                            gatt.setCharacteristicNotification(notifyCharacteristic, true);
                            android.bluetooth.BluetoothGattDescriptor descriptor = notifyCharacteristic.getDescriptor(
                                    UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
                            );
                            if (descriptor != null) {
                                descriptor.setValue(android.bluetooth.BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
                                gatt.writeDescriptor(descriptor);
                            }
                            callback.onLog("Notifications set up successfully.");
                        }
                    }
                    connected = true;
                    callback.onConnectionStateChange(true);
                } else {
                    callback.onLog("Service discovery failed!");
                }
            }

            @Override
            public void onCharacteristicChanged(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic) {
                byte[] raw = characteristic.getValue();
                List<Integer> list = new ArrayList<>();
                for (byte b : raw) {
                    list.add(b & 0xFF);
                }
                callback.onNotificationReceived(list);
            }
        };

        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M) {
            gatt = device.connectGatt(context, false, gattCallback, BluetoothDevice.TRANSPORT_LE);
        } else {
            gatt = device.connectGatt(context, false, gattCallback);
        }
    }

    public void write(List<Integer> bytes) {

        if (gatt == null || writeCharacteristic == null) {
            callback.onLog("Write failed: not connected.");
            return;
        }

        byte[] raw = new byte[bytes.size()];
        for (int i = 0; i < bytes.size(); i++) {
            raw[i] = bytes.get(i).byteValue();
        }

        writeCharacteristic.setValue(raw);
        writeCharacteristic.setWriteType(BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE);
        gatt.writeCharacteristic(writeCharacteristic);
    }

    public void disconnect() {

        if (gatt != null) {
            gatt.disconnect();
            gatt.close();
            gatt = null;
            connected = false;
            callback.onConnectionStateChange(false);
        }
    }

}
