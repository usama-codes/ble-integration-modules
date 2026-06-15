# Pill Box BLE Communication Protocol

> Reverse-engineered from HCI snoop log captured between **Samsung phone** (`SamsungElect_ba:71:a8`) and **Pill Box** (`c5:e0:f5:c2:21:15`) via WeChat mini-app.

---

## 1. Connection Overview

| Property | Value |
|---|---|
| Transport | Bluetooth Low Energy (BLE) |
| Phone Role | Central (Master) |
| Pill Box Role | Peripheral (Slave) |
| Pill Box MAC | `c5:e0:f5:c2:21:15` (Random address) |
| Connection Handle | `0x0041` |
| Connection Interval | Negotiated to 20ms–60ms range |

---

## 2. GATT Service Map

The pill box exposes **4 services**:

| # | Handle Range | UUID | Name |
|---|---|---|---|
| 1 | `0x0001`–`0x0009` | `0x1800` | **Generic Access** (standard) |
| 2 | `0x000A`–`0x000D` | `0x1801` | **Generic Attribute** (standard) |
| 3 | `0x000E`–`0x0011` | `0xFE59` | **Nordic Secure DFU** (firmware update, ignore for app) |
| 4 | `0x0012`–`0xFFFF` | `6e400001-b5a3-f393-e0a9-e50e24dcca9f` | **Nordic UART Service (NUS)** ⭐ |

> [!IMPORTANT]
> Service #4 (NUS) is the **only service you need** for app communication. It is a Nordic UART Service — a standard pattern where BLE acts as a virtual serial port.

---

## 3. NUS (Nordic UART Service) — Handle Layout

The NUS service UUID `6e400001-b5a3-f393-e0a9-e50e24dcca9f` contains two characteristics:

| Handle | UUID | Properties | Purpose | Direction |
|---|---|---|---|---|
| `0x0013` (decl) / **`0x0014`** (value) | `6e400002-b5a3-f393-e0a9-e50e24dcca9f` | Write, Write No Response | **RX Characteristic** (Phone → Pill Box) | You **WRITE** commands here |
| `0x0015` (decl) / **`0x0016`** (value) | `6e400003-b5a3-f393-e0a9-e50e24dcca9f` | Notify | **TX Characteristic** (Pill Box → Phone) | You **RECEIVE** notifications here |
| **`0x0017`** | `0x2902` | — | **CCCD** (Client Characteristic Configuration Descriptor) | Write `0x0100` to **enable notifications** |

### Summary of Data Flow
```
Phone → Pill Box:  Write to handle 0x0014 (WRITE_CMD, no response needed)
Pill Box → Phone:  Notifications from handle 0x0016 (after enabling CCCD at 0x0017)
```

---

## 4. Application-Layer Packet Format

All data written to `0x0014` and received from `0x0016` follows a **custom binary packet format**:

```
┌──────────┬──────────┬────────────┬───────────────┬──────────┐
│ Header   │ Payload  │ Command ID │   Payload     │ Checksum │
│ (1 byte) │ Length   │ (1 byte)   │   (N bytes)   │ (1 byte) │
│          │ (1 byte) │            │               │          │
└──────────┴──────────┴────────────┴───────────────┴──────────┘
   0x07      N+1        CMD_ID       data...         XOR/CRC
```

| Field | Size | Description |
|---|---|---|
| **Header** | 1 byte | Always `0x07` — identifies this as an app-layer packet |
| **Payload Length** | 1 byte | Number of bytes following (includes CMD_ID + data + checksum) |
| **Command ID** | 1 byte | The command/response type (see table below) |
| **Payload Data** | Variable | Command-specific data |
| **Checksum** | 1 byte | Last byte of every packet — likely XOR of all preceding bytes |

---

## 5. Command Reference Table

### 5.1 Commands Sent: Phone → Pill Box (Write to `0x0014`)

| Timestamp | Raw Hex | CMD ID | Meaning | Decoded Payload |
|---|---|---|---|---|
| 19.665s | `07 01 03 F5` | `0x03` | **Get Device Info** | No payload. Checksum: `0xF5` |
| 19.733s | `07 05 05 6A 2A 48 7F 94` | `0x05` | **Sync Time** | `6A 2A 48 7F` = Unix timestamp (little-endian) = likely current time. Checksum: `0x94` |
| 19.949s | `07 01 0A EE` | `0x0A` | **Get Alarm Status** | No payload. Checksum: `0xEE` |
| 66.678s | `07 08 30 01 01 01 00 C0 30 00 CE` | `0x30` | **Set Alarm** | See alarm format below |
| 67.672s | `07 08 30 01 01 01 00 C0 30 7F 4F` | `0x30` | **Set Alarm (confirm)** | Same alarm, with ring pattern `0x7F` |

### 5.2 Notifications Received: Pill Box → Phone (from `0x0016`)

| Timestamp | Raw Hex | CMD ID | Meaning | Decoded Payload |
|---|---|---|---|---|
| 19.717s | `07 0C 04 64 00 11 01 02 03 04 05 06 07 08 50` | `0x04` | **Device Info Response** | See below |
| 20.896s | `07 08 32 00 00 00 00 00 00 00 BF` | `0x32` | **Alarm Status Response** | All zeros = no alarms set |
| 67.647s | `07 02 31 02 C4` | `0x31` | **Alarm Set ACK** | Status `0x02` = writing/pending |
| 67.788s | `07 02 31 01 C5` | `0x31` | **Alarm Set ACK** | Status `0x01` = ✅ success |

---

## 6. Detailed Command Decoding

### 6.1 Get Device Info (CMD `0x03`) → Response (CMD `0x04`)

**Request:** `07 01 03 F5`
- Minimal packet, just asks the pill box to identify itself.

**Response:** `07 0C 04 64 00 11 01 02 03 04 05 06 07 08 50`

| Byte(s) | Value | Meaning |
|---|---|---|
| `07` | Header | Packet marker |
| `0C` | 12 | Payload length (12 bytes follow) |
| `04` | CMD | Device Info Response |
| `64` | 100 | **Battery level** (100%) |
| `00` | 0 | Status flags |
| `11` | 17 | **Firmware version** (v1.7 or v17) |
| `01 02 03 04 05 06 07 08` | — | **Device serial / hardware ID** (8 bytes) |
| `50` | — | Checksum |

### 6.2 Sync Time (CMD `0x05`)

**Request:** `07 05 05 6A 2A 48 7F 94`

| Byte(s) | Value | Meaning |
|---|---|---|
| `07` | Header | Packet marker |
| `05` | 5 | Payload length |
| `05` | CMD | Sync Time command |
| `6A 2A 48 7F` | timestamp | **Unix timestamp** (little-endian, 4 bytes) |
| `94` | — | Checksum |

### 6.3 Get Alarm Status (CMD `0x0A`) → Response (CMD `0x32`)

**Request:** `07 01 0A EE`

**Response:** `07 08 32 00 00 00 00 00 00 00 BF`
- All zeros indicates no alarms are currently configured.
- Each alarm slot likely occupies specific byte positions.

### 6.4 Set Alarm (CMD `0x30`) → ACK (CMD `0x31`)

**Request (first attempt):** `07 08 30 01 01 01 00 C0 30 00 CE`

| Byte | Offset | Value | Meaning |
|---|---|---|---|
| `07` | 0 | Header | Packet marker |
| `08` | 1 | 8 | Payload length |
| `30` | 2 | CMD | Set Alarm command |
| `01` | 3 | 1 | **Alarm slot** (slot #1) |
| `01` | 4 | 1 | **Enabled** (1=on, 0=off) |
| `01` | 5 | 1 | **Repeat mode** (1=once, other values for daily/weekly) |
| `00` | 6 | 0 | **Day-of-week mask** (0=today only) |
| `C0` | 7 | 192 | Unknown / padding |
| `30` | 8 | 48 | Possibly related to time encoding |
| `00` | 9 | 0 | **Ring pattern** (0=silent? or initial write) |
| `CE` | 10 | — | Checksum |

**Request (confirmation):** `07 08 30 01 01 01 00 C0 30 7F 4F`
- Same alarm configuration but with ring pattern byte `0x7F` (= enable sound/vibration).

> [!TIP]
> **Time encoding hypothesis:** The alarm was set for 10:40 AM. Byte offset 7–8 (`C0 30`) may encode the time. `0xC0` = 192, and when combined: `192 * 256 + 48 = 49200` could represent seconds-since-midnight (but 10:40 AM = 38400s). Alternatively, `0x30` = 48 (minutes past something) and `0xC0` could be a flags byte. More captures at different alarm times would confirm the exact encoding.

**ACK (pending):** `07 02 31 02 C4` → Status `0x02` = writing to flash
**ACK (success):** `07 02 31 01 C5` → Status `0x01` = alarm saved successfully

---

## 7. Checksum Calculation

The last byte of each packet appears to be a checksum. Based on analysis:

```
Packet: 07 01 03 F5
XOR:    07 ^ 01 ^ 03 = 05  → F5 ≠ 05

Sum:    07 + 01 + 03 = 0B  → complement? 0xFF - 0x0B = 0xF4 ≠ 0xF5
Sum mod 256 + 1?  0x0B + 1 = 0x0C ≠ 0xF5
```

> [!WARNING]
> The exact checksum algorithm needs verification with more packet samples. It may be a CRC-8 or a custom polynomial. For initial testing, you can try sending packets with the checksum bytes observed here and validate responses. Once you have a working connection, you can experiment with varying payloads to reverse the checksum.

---

## 8. Connection Workflow for Your App

Here is the exact step-by-step sequence to replicate in your Flutter/mobile app:

```mermaid
sequenceDiagram
    participant App as Your App (Central)
    participant PB as Pill Box (Peripheral)
    
    Note over App: 1. Scan for BLE devices
    App->>PB: Connect to c5:e0:f5:c2:21:15
    PB-->>App: LE Connection Complete (handle 0x0041)
    
    Note over App: 2. Discover GATT Services
    App->>PB: Discover Services
    PB-->>App: NUS Service UUID 6e400001-...
    
    Note over App: 3. Enable Notifications
    App->>PB: Write 0x0100 to CCCD (handle 0x0017)
    PB-->>App: Write Response (ACK)
    
    Note over App: 4. Get Device Info
    App->>PB: Write 07 01 03 F5 to handle 0x0014
    PB-->>App: Notification: 07 0C 04 64 00 11 ... (battery, FW, serial)
    
    Note over App: 5. Sync Time
    App->>PB: Write 07 05 05 [timestamp] [chk] to 0x0014
    
    Note over App: 6. Get Current Alarms
    App->>PB: Write 07 01 0A EE to 0x0014
    PB-->>App: Notification: 07 08 32 [alarm data] [chk]
    
    Note over App: 7. Set Alarm (e.g., 10:40 AM)
    App->>PB: Write 07 08 30 [slot] [enabled] [repeat] [dow] [time] [ring] [chk]
    PB-->>App: Notification: 07 02 31 02 C4 (writing...)
    PB-->>App: Notification: 07 02 31 01 C5 (success!)
    
    Note over App: 8. Disconnect when done
    App->>PB: Disconnect
```

---

## 9. Flutter Implementation Pseudocode

```dart
// UUIDs
const NUS_SERVICE_UUID     = "6e400001-b5a3-f393-e0a9-e50e24dcca9f";
const NUS_RX_CHAR_UUID     = "6e400002-b5a3-f393-e0a9-e50e24dcca9f"; // Write to pill box
const NUS_TX_CHAR_UUID     = "6e400003-b5a3-f393-e0a9-e50e24dcca9f"; // Receive from pill box

// Connection Flow
1. flutterBluePlus.startScan(withServices: [NUS_SERVICE_UUID]);
2. device.connect();
3. services = device.discoverServices();
4. nusService = services.findByUUID(NUS_SERVICE_UUID);
5. rxChar = nusService.characteristics.findByUUID(NUS_RX_CHAR_UUID);
6. txChar = nusService.characteristics.findByUUID(NUS_TX_CHAR_UUID);
7. txChar.setNotifyValue(true);  // This writes 0x0100 to CCCD
8. txChar.onValueReceived.listen((data) => handleNotification(data));

// Send Commands
rxChar.write([0x07, 0x01, 0x03, 0xF5]);           // Get device info
rxChar.write([0x07, 0x01, 0x0A, 0xEE]);           // Get alarm status
rxChar.write([0x07, 0x08, 0x30, ...alarmBytes]);   // Set alarm
```

---

## 10. Known Command IDs Summary

| CMD ID | Direction | Name | Description |
|---|---|---|---|
| `0x03` | Phone → Box | GET_DEVICE_INFO | Request battery, FW version, serial |
| `0x04` | Box → Phone | DEVICE_INFO_RSP | Response with device details |
| `0x05` | Phone → Box | SYNC_TIME | Send current Unix timestamp |
| `0x0A` | Phone → Box | GET_ALARM_STATUS | Request all alarm configurations |
| `0x30` | Phone → Box | SET_ALARM | Configure an alarm slot |
| `0x31` | Box → Phone | SET_ALARM_ACK | Acknowledgement (01=success, 02=pending) |
| `0x32` | Box → Phone | ALARM_STATUS_RSP | Current alarm configuration data |

---

## 11. Session Timeline

| Time | Event |
|---|---|
| 18.627s | BLE connection established |
| 18.802s | GATT service discovery begins |
| 19.015s | All 4 services discovered |
| 19.491s | Full characteristic discovery complete |
| 19.552s | Notifications enabled (CCCD write) |
| 19.665s | App requests device info → receives battery=100%, FW=17 |
| 19.733s | App syncs time to pill box |
| 19.949s | App requests alarm status → all empty |
| 66.678s | **User sets alarm at 10:40 AM** (first write) |
| 67.647s | Pill box ACK: writing to flash |
| 67.672s | App confirms alarm with ring pattern |
| 67.788s | Pill box ACK: **alarm saved successfully** |
| 514.154s | Disconnect initiated (~8.5 min session) |
| 516.141s | Disconnection complete |

---

## 12. Open Questions / Next Steps

> [!NOTE]
> To fully complete the protocol, the following would help:
> 1. **Checksum algorithm** — Capture more packets to reverse-engineer the exact checksum (CRC-8, XOR variant, or custom).
> 2. **Time encoding in alarm** — Set alarms at different times (e.g., 12:00, 15:30) and compare the bytes at offset 7-8 to determine the encoding.
> 3. **Alarm dismiss event** — The lid-open event that dismisses the alarm was not captured as a separate BLE notification in this session (it may have been handled locally by the pill box).
> 4. **Multiple alarm slots** — Try setting alarms in slot 2, 3, etc. to confirm the slot byte at offset 3.
> 5. **Day-of-week repeat** — Test daily/weekly repeat to decode the repeat mode and day mask bytes.
