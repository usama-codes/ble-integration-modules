# BPW1 Health Watch BLE Protocol Specification

This document contains the exact technical specification for communicating with the BPW1 Health Watch over BLE.

## GATT Profile Configuration
* **Service UUID**: `81eea001-e735-49ec-8a11-7e32cae1e14e`
* **Notify Characteristic UUID**: `81eea002-e735-49ec-8a11-7e32cae1e14e` (Listen for measurements)
* **Write Characteristic UUID**: `81eea003-e735-49ec-8a11-7e32cae1e14e` (Send trigger commands)

---

## Packet Construction
Commands are structured as custom packets of variable lengths:
`[Header] [Length High] [Length Low] [Checksum] [CMD] [0x00] [Key] [Val Len High] [Val Len Low] [Val Bytes...]`

* **Header**: `0xE0`
* **Length**: Total Packet Length - 4 (16-bit integer, Big Endian)
* **Checksum**: 8-bit sumcheck of all packet bytes *excluding* the Checksum byte itself (at index 3).
* **CMD**: `0x06` for sending commands.
* **Key**: The sensor metrics to trigger:
  * `0x04` - Heart Rate
  * `0x05` - Blood Pressure
  * `0x06` - Blood Oxygen (SpO2)
* **Value**: Set to `[0x01]` (1 byte) to start the measurement.

### Sumcheck Calculation Example (Dart):
```dart
int calculateSumcheck(List<int> packet) {
  int sum = 0;
  for (int i = 0; i < packet.length; i++) {
    if (i == 3) continue; // Skip checksum byte itself
    sum += packet[i];
  }
  return sum & 0xFF;
}
```

---

## Trigger Commands Reference (HEX Payloads)
* **Trigger Heart Rate Measurement**:
  `E0 00 06 E5 06 00 04 00 01 01` (length field = 6, checksum = 0xE5)
* **Trigger Blood Oxygen (SpO2) Measurement**:
  `E0 00 06 E7 06 00 06 00 01 01` (length field = 6, checksum = 0xE7)
* **Trigger Blood Pressure Measurement**:
  `E0 00 06 E6 06 00 05 00 01 01` (length field = 6, checksum = 0xE6)

---

## Response Parsing
Incoming notifications arrive on the **Notify UUID** and follow the same packet envelope starting with `0xE0`. The watch response uses CMD code `0x03` (historical/active data sync).

### 1. Extract Header & Key
Parse the `CMD` (index 4) and verify it is `0x03`. Inspect `Key` (index 6):
* `0x00` - Heart Rate data
* `0x01` - Blood Pressure data
* `0x02` - Blood Oxygen (SpO2) data

### 2. Decode Timestamp & Item Count
The `keyValue` payload begins at index 9:
* **Base Date**:
  * `timestampVal = (keyValue[0] << 8) | keyValue[1]`
  * `year = 2000 + ((timestampVal >> 9) & 0x3F)`
  * `month = (timestampVal >> 5) & 0x0F`
  * `day = timestampVal & 0x1F`
* **Item Count**: `count = keyValue[3]`

### 3. Decode Measurements
Iterate `count` times. Each reading is an **8-byte block** starting at index `4 + (i * 8)` within `keyValue`:
* **Time**: Seconds from midnight:
  `seconds = (block[0] << 24) | (block[1] << 16) | (block[2] << 8) | block[3]`
  Add these `seconds` to the base date to get the final `DateTime` of the reading.
* **Value Decoding**:
  * **Heart Rate (Key 0x00)**: value is `block[7]` (bpm).
  * **Blood Oxygen (Key 0x02)**: value is `block[7]` (%).
  * **Blood Pressure (Key 0x01)**:
    * Systolic: `block[6]` (mmHg).
    * Diastolic: `block[7]` (mmHg).
