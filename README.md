# Aether Link (BLE Diagnostics & Health Hub)

A cross-platform Bluetooth Low Energy (BLE) ecosystem for scanning, connecting, and communicating with healthcare and sensor devices. 

It provides real-time dashboard analytics, device telemetry parsing, and custom command protocols across three application targets: **Flutter (Mobile)**, **Native Android (Java)**, and **Java Swing (Desktop)**.

---

## 📱 Supported Devices

1. **BPW1 Health Watch**: Real-time heart rate, blood oxygen (SpO2), and blood pressure telemetry.
2. **Hipee Smart Pill Box**: Double-stage commit alarm configurations, time synchronization, and hardware status logs.
3. **BLE Temperature Sensor**: Multi-endian and float-based real-time ambient temperature parsing.
4. **Lepod Pro ECG**: Multi-lead real-time ECG signal decompression (12 leads: I, II, III, aVR, aVL, aVF, V1-V6) and streaming.

---

## 📂 Project Structure

* **`lib/`**: The cross-platform **Flutter** application codebase (uses `flutter_blue_plus` for BLE).
* **`android_native_java/`**: The **Native Android** Java codebase (uses native Android BLE GATT client).
* **`java_desktop/`**: The **Java Swing Desktop** app (spawns a Python `ble_bridge.py` subprocess running `bleak` for BLE bridging).

---

## 🚀 How to Run

### 1. Flutter Mobile Application
Ensure you have the Flutter SDK installed:
```bash
# Get dependencies
flutter pub get

# Run application (connect your Android/iOS device)
flutter run
```

### 2. Native Android Java App
Ensure you have the Android SDK configured:
```bash
cd android_native_java

# Build and install debug APK onto connected device
./gradlew installDebug
```
## 🔒 License
Private / Proprietary. All rights reserved.
