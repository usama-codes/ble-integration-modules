# BLE Temperature Sensor Protocol Specification

This document contains the exact technical specification for communicating with and parsing data from the BLE Temperature Sensor.

## GATT Profile Configuration
* **Service UUID**: `0000ffe0-0000-1000-8000-00805f9b34fb`
* **Notify Characteristic UUID**: `0000ffe1-0000-1000-8000-00805f9b34fb` (Listen for temperature streams)
* **Write Characteristic UUID**: `0000ffe2-0000-1000-8000-00805f9b34fb` (Commands, if supported)

---

## Temperature Parsing Formats

### 1. Standard Health Thermometer Profile (0x2A1C)
If the payload is at least 5 bytes:
* **Byte 0 (Flags)**: Bit 0 determines units:
  * `0` = Celsius
  * `1` = Fahrenheit
* **Bytes 1-3 (Mantissa)**: 24-bit signed integer (Little Endian):
  `mantissa = bytes[1] | (bytes[2] << 8) | (bytes[3] << 16)`
  If `mantissa >= 0x800000`, convert to signed: `mantissa = mantissa - 0x1000000`
* **Byte 4 (Exponent)**: 8-bit signed integer:
  `exponent = bytes[4]`
  If `exponent >= 128`, convert to signed: `exponent = exponent - 256`
* **Temperature Value**:
  `Value = mantissa * 10^(exponent)`
  If flags bit 0 is `1` (Fahrenheit), convert to Celsius: `Celsius = (Value - 32) * 5 / 9`

---

### 2. Custom Telemetry (Sliding-Byte Candidates Fallback)
If the device sends raw data packets, the temperature value can be extracted using a sliding-window parser to scan for reasonable values.

#### 16-bit Sliding-Window Parsing
Iterate through all overlapping 2-byte windows (indices `i` to `i+1`):
* **Big Endian (BE)**: `raw = (bytes[i] << 8) | bytes[i + 1]`
* **Little Endian (LE)**: `raw = (bytes[i + 1] << 8) | bytes[i]`
* Convert `raw` to a 16-bit signed integer (if `raw >= 32768`, subtract `65536`).
* Test two scaling divisors (`/10.0` and `/100.0`):
  * `Value = signedRaw / 10.0`
  * `Value = signedRaw / 100.0`
* **Validation boundary**: Any calculated value between `-30.0°C` and `80.0°C` is registered as a candidate.

#### Float32 Sliding-Window Parsing
Iterate through all overlapping 4-byte windows (indices `i` to `i+3`):
* Parse 4 bytes as standard IEEE 754 Float32 (in both Big Endian and Little Endian format).
* **Validation boundary**: Any resulting float value between `-30.0°C` and `80.0°C` (excluding NaNs) is registered as a candidate.

---

## Best-Candidate Heuristics (Auto-Detection)
To automatically select the correct candidate among noise:
1. Filter candidates within a reasonable indoor ambient temperature range: `15.0°C` to `40.0°C`.
2. Select the candidate that is closest to `24.0°C` (the standard indoor baseline).
3. If no candidate falls in the `15.0°C` to `40.0°C` range, fallback to selecting the absolute closest candidate to `24.0°C` from the entire list.
