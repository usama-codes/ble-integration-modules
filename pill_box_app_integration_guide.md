# Smart Pill Box BLE Integration Guide

This document provides the exact protocol specification, connection state workflow, and packet structures required to build the mobile application for communicating with the Smart Pill Box (MAC: `c5:e0:f5:c2:21:15`).

---

## 1. Connection & Service Specs
- **Service UUID (Nordic UART Service - NUS):** `6e400001-b5a3-f393-e0a9-e50e24dcca9f`
- **RX Characteristic UUID (Phone → Pill Box):** `6e400002-b5a3-f393-e0a9-e50e24dcca9f` (Write / Write No Response)
- **TX Characteristic UUID (Pill Box → Phone):** `6e400003-b5a3-f393-e0a9-e50e24dcca9f` (Notify)
- **Notification CCCD Handle:** `0x0017` (Descriptor `0x2902`). You must write `0x0100` to this descriptor to enable notifications before sending any commands.

---

## 2. Packet Format & Checksum Algorithm

All application-layer packets conform to the following byte layout:

| Byte Offset | Field | Description |
|---|---|---|
| `0` | **Header** | Always `0x07` |
| `1` | **Length** | Number of bytes following (CMD_ID + Payload + Checksum) |
| `2` | **CMD_ID** | Command identifier |
| `3` to `N+2` | **Payload** | Data bytes (optional) |
| `N+3` | **Checksum** | Verification byte |

### Checksum Formula
The checksum is calculated as the **two's complement of the sum of all preceding bytes** in the packet:
$$\text{Checksum} = (256 - \sum(\text{all preceding bytes})) \pmod{256}$$

#### Dart / Flutter Implementation:
```dart
int calculateChecksum(List<int> packetWithoutChecksum) {
  int sum = packetWithoutChecksum.reduce((a, b) => a + b);
  return (256 - (sum & 0xFF)) & 0xFF;
}
```

---

## 3. Essential Commands & Workflows

### 3.1 Time Synchronization (`0x05`)
Before setting or configuring alarms, you must synchronize the phone's system time to the device.
- **Direction:** Phone → Pill Box (Write to `0x0014`)
- **Format:** `07 05 05 [4-byte Big-Endian Unix Timestamp] [Checksum]`
- **Example (Sync to June 11, 2026 12:17:33 PM):**
  - Timestamp: `1781162253` (`0x6A2A610D`)
  - Packet: `07 05 05 6A 2A 61 0D ED`

### 3.2 Setting an Alarm (`0x30`) — The 2-Step Write (CRITICAL)
Setting an alarm on this device requires a strict **two-step handshaking sequence**. Failing to complete both steps will cause the alarm to not be stored or ring on the device.

```mermaid
sequenceDiagram
  participant App as Mobile App
  participant PB as Pill Box
  Note over App, PB: Step 1: Write Alarm with Ring Pattern 0x00
  App->>PB: Write [07 08 30 slot enabled repeat dow time_bytes 00 chk]
  PB-->>App: Notification: [07 02 31 02 C4] (status=02: writing/pending)
  
  Note over App, PB: Step 2: Write Alarm with Ring Pattern 0x7F
  App->>PB: Write [07 08 30 slot enabled repeat dow time_bytes 7F chk]
  PB-->>App: Notification: [07 02 31 01 C5] (status=01: success/saved)
```

#### Alarm Time Byte Encoding
The time is encoded as a **2-byte Big-Endian integer representing seconds since midnight in China Standard Time (GMT+8 / Beijing Time)**.
- **Conversion Formula:**
  - Convert the target alarm time to GMT+8.
  - Calculate seconds since midnight: $\text{seconds} = (\text{hour} \times 3600) + (\text{minute} \times 60)$.
  - Pack into 2 bytes (Big-Endian).

*Example for 12:20 PM Local Time (assuming phone is in GMT+5):*
1. Local Time: `12:20` (GMT+5)
2. Target Time in GMT+8: `15:20` (GMT+8)
3. Seconds since midnight: $(15 \times 3600) + (20 \times 60) = 55200$ seconds.
4. Hex representation: `55200` = `0xD7A0`
5. Step 1 Packet: `07 08 30 01 01 01 00 D7 A0 00 47`
6. Step 2 Packet: `07 08 30 01 01 01 00 D7 A0 7F C8`

### 3.3 Deleting an Alarm (`0x0B`)
- **Direction:** Phone → Pill Box
- **Format:** `07 02 0B [slot_id] [Checksum]`
- **Example (Delete Alarm Slot 1):**
  - Packet: `07 02 0B 01 EB`

### 3.4 Getting Alarm Status (`0x0A`)
- **Direction:** Phone → Pill Box
- **Request Format:** `07 01 0A EE`
- **Response Format (`0x32` Notification from `0x0016`):**
  `07 08 32 [slot_id] [enabled] [4-byte Big-Endian Unix Timestamp] [ring_pattern] [Checksum]`
- **Example Response (Alarm active at 12:20 PM):**
  - Packet: `07 08 32 01 01 6A 2A 61 A0 01 27`
  - Timestamp `0x6A2A61A0` = `1781162400` (June 11, 2026 12:20:00 PM local time).
