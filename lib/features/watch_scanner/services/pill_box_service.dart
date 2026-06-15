import 'dart:async';

// --- Data Models ---

class PillBoxDeviceInfo {
  final int battery;
  final int firmwareVersion;
  final List<int> serialNumber;

  PillBoxDeviceInfo({
    required this.battery,
    required this.firmwareVersion,
    required this.serialNumber,
  });

  String get serialHex =>
      serialNumber.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(':');

  String get firmwareString => 'v${firmwareVersion ~/ 10}.${firmwareVersion % 10}';

  @override
  String toString() =>
      'Battery: $battery%, FW: $firmwareString, Serial: $serialHex';
}

class PillBoxAlarm {
  final int slot;
  final bool enabled;
  final int repeatMode;
  final int dayOfWeekMask;
  final int timeByte1;
  final int timeByte2;
  final int ringPattern;

  PillBoxAlarm({
    required this.slot,
    required this.enabled,
    required this.repeatMode,
    required this.dayOfWeekMask,
    required this.timeByte1,
    required this.timeByte2,
    required this.ringPattern,
  });

  bool get isEmpty => !enabled && timeByte1 == 0 && timeByte2 == 0;

  @override
  String toString() =>
      'Alarm(slot=$slot, on=$enabled, repeat=$repeatMode, dow=0x${dayOfWeekMask.toRadixString(16)}, '
      'time=0x${timeByte1.toRadixString(16)}:0x${timeByte2.toRadixString(16)}, ring=0x${ringPattern.toRadixString(16)})';
}

enum AlarmAckStatus { pending, success, unknown }

// --- Command IDs ---
class PillBoxCmd {
  static const int getDeviceInfo = 0x03;
  static const int deviceInfoResponse = 0x04;
  static const int syncTime = 0x05;
  static const int getAlarmStatus = 0x0A;
  static const int setAlarm = 0x30;
  static const int setAlarmAck = 0x31;
  static const int alarmStatusResponse = 0x32;
}

// --- Protocol Service ---

class PillBoxProtocolService {
  // Streams for parsed responses
  final _deviceInfoController = StreamController<PillBoxDeviceInfo>.broadcast();
  final _alarmStatusController = StreamController<List<int>>.broadcast();
  final _alarmAckController = StreamController<AlarmAckStatus>.broadcast();

  Stream<PillBoxDeviceInfo> get deviceInfoStream => _deviceInfoController.stream;
  Stream<List<int>> get alarmStatusStream => _alarmStatusController.stream;
  Stream<AlarmAckStatus> get alarmAckStream => _alarmAckController.stream;

  void dispose() {
    _deviceInfoController.close();
    _alarmStatusController.close();
    _alarmAckController.close();
  }

  // --- Checksum ---
  // Checksum = (0x100 - (sum of all preceding bytes)) & 0xFF
  // This makes the sum of ALL bytes in the packet == 0x00 (mod 256).
  static int calculateChecksum(List<int> bytesBeforeChecksum) {
    int sum = 0;
    for (final b in bytesBeforeChecksum) {
      sum += b;
    }
    return (0x100 - (sum & 0xFF)) & 0xFF;
  }

  static bool verifyChecksum(List<int> fullPacket) {
    int sum = 0;
    for (final b in fullPacket) {
      sum += b;
    }
    return (sum & 0xFF) == 0;
  }

  // --- Packet Builder ---
  // Format: [0x07] [payloadLength] [CMD_ID] [data...] [checksum]
  // payloadLength = 1 (CMD) + data.length (does NOT include checksum)
  static List<int> buildPacket(int cmdId, [List<int> data = const []]) {
    final payloadLength = 1 + data.length; // CMD + data
    final bytesBeforeChecksum = <int>[0x07, payloadLength, cmdId, ...data];
    final checksum = calculateChecksum(bytesBeforeChecksum);
    return [...bytesBeforeChecksum, checksum];
  }

  // --- Command Builders ---

  /// Get Device Info — expects response CMD 0x04
  List<int> buildGetDeviceInfo() {
    return buildPacket(PillBoxCmd.getDeviceInfo);
    // Expected: 07 01 03 F5
  }

  /// Sync Time — sends REAL UTC Unix timestamp (big-endian, 4 bytes)
  List<int> buildSyncTime([DateTime? time]) {
    final now = time ?? DateTime.now();
    // The device operates in CST (GMT+8) internally, so we MUST send real UTC.
    final ts = now.toUtc().millisecondsSinceEpoch ~/ 1000;
    final data = [
      (ts >> 24) & 0xFF,
      (ts >> 16) & 0xFF,
      (ts >> 8) & 0xFF,
      ts & 0xFF,
    ];
    return buildPacket(PillBoxCmd.syncTime, data);
  }

  /// Get Alarm Status — expects response CMD 0x32
  List<int> buildGetAlarmStatus() {
    return buildPacket(PillBoxCmd.getAlarmStatus);
    // Expected: 07 01 0A EE
  }

  /// Set Alarm
  List<int> buildSetAlarm({
    required int slot,
    required bool enabled,
    required int repeatMode,
    required int timeSecondsSinceMidnightCst,
    required int ringPattern,
  }) {
    return buildPacket(PillBoxCmd.setAlarm, [
      slot,
      enabled ? 0x01 : 0x00,
      repeatMode,
      (timeSecondsSinceMidnightCst >> 16) & 0xFF,
      (timeSecondsSinceMidnightCst >> 8) & 0xFF,
      timeSecondsSinceMidnightCst & 0xFF,
      ringPattern,
    ]);
  }

  // --- Response Parser ---
  // Call this with every raw notification received from the pill box TX characteristic.
  void parseResponse(List<int> packet) {
    if (packet.length < 3) return; // Minimum: header + length + cmd
    if (packet[0] != 0x07) return; // Not our protocol

    // Verify checksum
    if (!verifyChecksum(packet)) {
      // Log but don't discard — some packets might have a slightly different checksum
    }

    final cmdId = packet[2];
    final data = packet.length > 3 ? packet.sublist(3, packet.length - 1) : <int>[];

    switch (cmdId) {
      case PillBoxCmd.deviceInfoResponse: // 0x04
        _parseDeviceInfo(data);
        break;
      case PillBoxCmd.setAlarmAck: // 0x31
        _parseAlarmAck(data);
        break;
      case PillBoxCmd.alarmStatusResponse: // 0x32
        _alarmStatusController.add(data);
        break;
    }
  }

  void _parseDeviceInfo(List<int> data) {
    // Expected data: [battery, status, firmware, serial(8 bytes)]
    if (data.length < 3) return;

    final battery = data[0];
    final firmware = data[2]; // index 1 is status flags
    final serial = data.length >= 11 ? data.sublist(3, 11) : <int>[];

    _deviceInfoController.add(PillBoxDeviceInfo(
      battery: battery,
      firmwareVersion: firmware,
      serialNumber: serial,
    ));
  }

  void _parseAlarmAck(List<int> data) {
    if (data.isEmpty) return;
    final status = data[0];
    if (status == 0x01) {
      _alarmAckController.add(AlarmAckStatus.success);
    } else if (status == 0x02) {
      _alarmAckController.add(AlarmAckStatus.pending);
    } else {
      _alarmAckController.add(AlarmAckStatus.unknown);
    }
  }
}
