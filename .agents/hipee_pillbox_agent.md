# Hipee Smart Pill Box BLE Protocol Specification

This document contains the exact technical specification for communicating with the Hipee Smart Pill Box over BLE.

## GATT Profile Configuration
* **Service UUID**: `6e400001-b5a3-f393-e0a9-e50e24dcca9f`
* **Notify Characteristic UUID**: `6e400003-b5a3-f393-e0a9-e50e24dcca9f` (Listen for status/ACKs)
* **Write Characteristic UUID**: `6e400002-b5a3-f393-e0a9-e50e24dcca9f` (Send command packets - write *without* response)

---

## Packet Construction
Commands are structured as custom packets of variable lengths:
`[0x07] [Payload Length] [CMD_ID] [Data Bytes...] [Checksum]`

* **Header**: `0x07`
* **Payload Length**: `1` (for CMD_ID) + number of data bytes (does *not* include the checksum byte).
* **CMD_ID**: The command identifier byte.
* **Checksum**: Calculated so that the sum of all bytes in the final packet equals `0` (modulo 256).
  `Checksum = (0x100 - (sum of all preceding bytes)) & 0xFF`

### Checksum Example (Dart):
```dart
int calculateChecksum(List<int> bytesBeforeChecksum) {
  int sum = 0;
  for (final b in bytesBeforeChecksum) {
    sum += b;
  }
  return (0x100 - (sum & 0xFF)) & 0xFF;
}
```

---

## Command Reference (HEX Payloads)
* **Get Device Info** (expects response CMD `0x04`):
  `07 01 03 F5` (checksum = 0xF5)
* **Get Alarm Status** (expects response CMD `0x32`):
  `07 01 0A EE` (checksum = 0xEE)
* **Sync Time** (sends current Unix timestamp in little-endian format, 4 bytes):
  `07 05 05 [TS3] [TS2] [TS1] [TS0] [Checksum]`
* **Set Alarm** (CMD `0x30`):
  `07 0A 30 [Slot] [Enabled] [Repeat] [DOW] [TimeSecHigh] [TimeSecLow] [Ring] [Checksum]`
  * **Slot**: `0x01` to `0x04`
  * **Enabled**: `0x01` (ON) / `0x00` (OFF)
  * **TimeSec**: 16-bit integer representing seconds since midnight in China Standard Time (CST, GMT+8).
  * **Ring**: Ring Pattern (e.g. `0x7F` to sound, `0x00` to silence).

### Alarms Scheduling Note (Dual-Stage Commit):
Writing alarms to the flash memory of the Pill Box requires a two-stage write sequence:
1. Write the packet with `ringPattern = 0x00` (prepares/writes to flash).
2. Wait `300` milliseconds.
3. Write the exact same packet with `ringPattern = 0x7F` (or final pattern) to commit the alarm.

---

## Response Parsing
Incoming responses arrive on the **Notify UUID** and start with `0x07`.

### 1. Device Info Response (CMD `0x04`)
Data segment format: `[battery, status, firmware, serial(8 bytes)]`
* **Battery %**: `data[0]`
* **Firmware Version**: `data[2]` (formatted as `v{fw ~/ 10}.{fw % 10}`)
* **Serial Number**: `data.sublist(3, 11)` (8 bytes)

### 2. Set Alarm ACK (CMD `0x31`)
Data segment format: `[status_code]`
* `0x01` - Success
* `0x02` - Pending flash write
* `0x03` - Unknown/Failed

### 3. Alarm Status List Response (CMD `0x32`)
Data segment represents the binary structure of scheduled alarms.
