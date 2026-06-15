import 'dart:async';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'pill_box_service.dart';

enum DeviceType { generic, bpw1Watch, hipeePillBox, tempSensor, lepodPro }

class DeviceProfile {
  final String name;
  final String macAddress;
  final String serviceUuid;
  final String notifyUuid;
  final String writeUuid;
  final DeviceType type;

  const DeviceProfile({
    required this.name,
    required this.macAddress,
    required this.serviceUuid,
    required this.notifyUuid,
    required this.writeUuid,
    required this.type,
  });
}

class WatchReading {
  final DateTime timestamp;
  final double value;
  final double? systolic;
  final double? diastolic;

  WatchReading({
    required this.timestamp,
    required this.value,
    this.systolic,
    this.diastolic,
  });
}

class LepodEcgData {
  final bool leadOff;
  final int heartRate;
  final List<List<double>> channels;
  LepodEcgData({
    required this.leadOff,
    required this.heartRate,
    required this.channels,
  });
}

class WatchBleService {
  static const DeviceProfile bpw1Profile = DeviceProfile(
    name: "BPW1 Health Watch",
    macAddress: "41:42:D2:A9:A8:3C",
    serviceUuid: "81eea001-e735-49ec-8a11-7e32cae1e14e",
    notifyUuid: "81eea002-e735-49ec-8a11-7e32cae1e14e",
    writeUuid: "81eea003-e735-49ec-8a11-7e32cae1e14e",
    type: DeviceType.bpw1Watch,
  );

  static const DeviceProfile hipeeProfile = DeviceProfile(
    name: "Hipee Smart Pill Box",
    macAddress: "E0:80:9E:1C:63:45",
    serviceUuid: "6e400001-b5a3-f393-e0a9-e50e24dcca9f",
    notifyUuid: "6e400003-b5a3-f393-e0a9-e50e24dcca9f",
    writeUuid: "6e400002-b5a3-f393-e0a9-e50e24dcca9f",
    type: DeviceType.hipeePillBox,
  );

  static const DeviceProfile tempSensorProfile = DeviceProfile(
    name: "Temperature Sensor",
    macAddress: "A4:C1:00:00:01:C8",
    serviceUuid: "0000ffe0-0000-1000-8000-00805f9b34fb",
    notifyUuid: "0000ffe1-0000-1000-8000-00805f9b34fb",
    writeUuid: "0000ffe2-0000-1000-8000-00805f9b34fb",
    type: DeviceType.tempSensor,
  );

  static const DeviceProfile lepodProProfile = DeviceProfile(
    name: "Lepod Pro",
    macAddress: "D4:79:6B:AB:20:D9",
    serviceUuid: "14839ac4-7d7e-415c-9a42-167340cf2339",
    notifyUuid: "0734594a-a8e7-4b1a-a6b1-cd5243059a57",
    writeUuid: "8b00ace7-eb0b-49b0-bbe9-9aee0a26e1a3",
    type: DeviceType.lepodPro,
  );

  static const List<DeviceProfile> knownProfiles = [bpw1Profile, hipeeProfile, tempSensorProfile, lepodProProfile];

  BluetoothDevice? connectedDevice;
  DeviceType activeDeviceType = DeviceType.generic;
  BluetoothCharacteristic? writeCharacteristic;
  BluetoothCharacteristic? notifyCharacteristic;
  StreamSubscription<BluetoothConnectionState>? _connectionStateSubscription;

  final List<int> _rxBuffer = [];

  // Protocol service for Hipee Pill Box
  final PillBoxProtocolService pillBoxProtocol = PillBoxProtocolService();

  // Streams
  final _heartRateController = StreamController<List<WatchReading>>.broadcast();
  final _bloodOxygenController = StreamController<List<WatchReading>>.broadcast();
  final _bloodPressureController = StreamController<List<WatchReading>>.broadcast();
  final _connectionStateController = StreamController<bool>.broadcast();
  final _rawRxController = StreamController<List<int>>.broadcast();
  final _logController = StreamController<String>.broadcast();

  // Lepod Pro streams
  final _lepodBuffer = <int>[];
  final _lepodEcgController = StreamController<LepodEcgData>.broadcast();
  final _lepodBatteryController = StreamController<int>.broadcast();
  final _lepodInfoController = StreamController<String>.broadcast();
  LepodDecompressor? _lepodDecompressor;

  Stream<List<WatchReading>> get heartRateStream => _heartRateController.stream;
  Stream<List<WatchReading>> get bloodOxygenStream => _bloodOxygenController.stream;
  Stream<List<WatchReading>> get bloodPressureStream => _bloodPressureController.stream;
  Stream<bool> get connectionStateStream => _connectionStateController.stream;
  Stream<List<int>> get rawRxStream => _rawRxController.stream;
  Stream<String> get logStream => _logController.stream;

  Stream<LepodEcgData> get lepodEcgStream => _lepodEcgController.stream;
  Stream<int> get lepodBatteryStream => _lepodBatteryController.stream;
  Stream<String> get lepodInfoStream => _lepodInfoController.stream;

  void log(String msg) {
    print(msg);
    _logController.add(msg);
  }

  void dispose() {
    _connectionStateSubscription?.cancel();
    _heartRateController.close();
    _bloodOxygenController.close();
    _bloodPressureController.close();
    _connectionStateController.close();
    _rawRxController.close();
    _logController.close();
    _lepodEcgController.close();
    _lepodBatteryController.close();
    _lepodInfoController.close();
    pillBoxProtocol.dispose();
  }

  // --- BPW1 Watch Checksum ---
  int calculateSumcheck(List<int> packet) {
    int sum = 0;
    for (int i = 0; i < packet.length; i++) {
      if (i == 3) continue;
      sum += packet[i];
    }
    return sum & 0xFF;
  }

  // --- BPW1 Watch Packet Generator ---
  List<int> buildCommandPacket(int cmd, int key, List<int> keyValue) {
    int totalLen = 9 + keyValue.length;
    int lengthField = totalLen - 4;

    List<int> packet = List.filled(totalLen, 0);
    packet[0] = 0xE0;
    packet[1] = (lengthField >> 8) & 0x01;
    packet[2] = lengthField & 0xFF;
    packet[3] = 0x00;
    packet[4] = cmd;
    packet[5] = 0x00;
    packet[6] = key;
    packet[7] = (keyValue.length >> 8) & 0x01;
    packet[8] = keyValue.length & 0xFF;

    for (int i = 0; i < keyValue.length; i++) {
      packet[9 + i] = keyValue[i];
    }

    packet[3] = calculateSumcheck(packet);
    return packet;
  }

  bool _uuidMatch(String discovered, String target) {
    final d = discovered.toLowerCase().replaceAll('-', '').trim();
    final t = target.toLowerCase().replaceAll('-', '').trim();
    if (d.isEmpty || t.isEmpty) return false;
    return d == t || d.contains(t) || t.contains(d);
  }

  // --- Connect to device ---
  Future<bool> connect(DeviceProfile profile) async {
    _connectionStateController.add(false);

    try {
      // Scan for device
      BluetoothDevice? targetDevice;
      log("Starting scan for ${profile.name} (Target MAC: ${profile.macAddress}, UUID: ${profile.serviceUuid})...");
      var subscription = FlutterBluePlus.scanResults.listen((results) {
        for (ScanResult r in results) {
          final cleanDeviceMac = r.device.remoteId.str.replaceAll(':', '').toUpperCase();
          final cleanProfileMac = profile.macAddress.replaceAll(':', '').toUpperCase();
          final macMatch = cleanDeviceMac == cleanProfileMac;
          
          final devName = r.device.platformName.toLowerCase();
          final advName = r.advertisementData.advName.toLowerCase();
          bool nameMatch = false;

          // Log scanned device info for diagnostics
          if (devName.isNotEmpty || advName.isNotEmpty || macMatch) {
            log("Scanned: ${r.device.remoteId.str} | DevName: '$devName' | AdvName: '$advName' | ServiceUUIDs: ${r.advertisementData.serviceUuids}");
          }

          if (profile.type == DeviceType.lepodPro) {
            nameMatch = devName.contains("lepod") || advName.contains("lepod") || devName.contains("viatom") || advName.contains("viatom");
          } else if (profile.type == DeviceType.hipeePillBox) {
            nameMatch = devName.contains("hipee") || advName.contains("pill");
          } else if (profile.type == DeviceType.bpw1Watch) {
            // Enforce strict MAC address matching for BPW1, ignore name/service fallback
            nameMatch = false;
          } else if (profile.type == DeviceType.tempSensor) {
            nameMatch = devName.contains("temp") || devName.contains("sensor") || advName.contains("temp");
          }

          final serviceMatch = r.advertisementData.serviceUuids.any(
            (uuid) => _uuidMatch(uuid.toString(), profile.serviceUuid)
          );

          if (profile.type == DeviceType.bpw1Watch) {
            if (macMatch) {
              log("Matched BPW1 by MAC address: ${r.device.remoteId.str}");
              targetDevice = r.device;
              break;
            }
          } else {
            if (macMatch || nameMatch || serviceMatch) {
              log("Matched device: ${r.device.remoteId.str} by MAC: $macMatch, Name: $nameMatch, Service: $serviceMatch");
              targetDevice = r.device;
              break;
            }
          }
        }
      });

      try {
        await FlutterBluePlus.stopScan();
      } catch (e) {
        log("Error stopping scan: $e");
      }

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
      await Future.delayed(const Duration(seconds: 5));
      await subscription.cancel();

      if (targetDevice == null) {
        log("Device not found during scan. Trying direct instantiation from MAC Address (${profile.macAddress})...");
        try {
          targetDevice = BluetoothDevice.fromId(profile.macAddress);
          log("Successfully instantiated device from MAC: ${targetDevice!.remoteId.str}");
        } catch (e) {
          log("Could not instantiate device from MAC Address: $e");
          return false;
        }
      }
      connectedDevice = targetDevice;

      _connectionStateSubscription?.cancel();
      _connectionStateSubscription = connectedDevice!.connectionState.listen((BluetoothConnectionState state) {
        if (state == BluetoothConnectionState.disconnected) {
          _connectionStateController.add(false);
          writeCharacteristic = null;
          notifyCharacteristic = null;
        } else if (state == BluetoothConnectionState.connected) {
          _connectionStateController.add(true);
        }
      });

      await connectedDevice!.connect(license: License.free, autoConnect: false);

      // MTU: Skip for Hipee (crashes with large MTU), request for others
      if (profile.type != DeviceType.hipeePillBox) {
        try {
          await connectedDevice!.requestMtu(512);
        } catch (e) {
          log("MTU request failed: $e");
        }
      }

      // Discover services
      log("Discovering services...");
      List<BluetoothService> services = await connectedDevice!.discoverServices();
      log("Discovered ${services.length} services.");

      for (BluetoothService service in services) {
        final sUuid = service.uuid.toString().toLowerCase();
        log("Service: $sUuid");
        for (BluetoothCharacteristic c in service.characteristics) {
          final cUuid = c.uuid.toString().toLowerCase();
          final props = <String>[];
          if (c.properties.read) props.add("R");
          if (c.properties.write || c.properties.writeWithoutResponse) props.add("W");
          if (c.properties.notify || c.properties.indicate) props.add("N");
          log("  - Char: $cUuid [${props.join('')}]");
        }

        bool isTargetService = _uuidMatch(sUuid, profile.serviceUuid);

        if (isTargetService) {
          activeDeviceType = profile.type;
          for (BluetoothCharacteristic c in service.characteristics) {
            final cUuid = c.uuid.toString().toLowerCase();
            
            bool isWriteChar = _uuidMatch(cUuid, profile.writeUuid);
            bool isNotifyChar = _uuidMatch(cUuid, profile.notifyUuid);

            if (isWriteChar) {
              writeCharacteristic = c;
              log("Write characteristic found: ${c.uuid}");
            } else if (isNotifyChar) {
              notifyCharacteristic = c;
              log("Notify characteristic found: ${c.uuid}");
              await notifyCharacteristic!.setNotifyValue(true);
              log("Notifications enabled.");
              notifyCharacteristic!.lastValueStream.listen((value) {
                if (value.isNotEmpty) {
                  _rawRxController.add(value);
                  final hex = value.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
                  log("RX: $hex");
                }
                if (activeDeviceType == DeviceType.bpw1Watch) {
                  parseIncomingNotification(value);
                } else if (activeDeviceType == DeviceType.hipeePillBox) {
                  pillBoxProtocol.parseResponse(value);
                } else if (activeDeviceType == DeviceType.lepodPro) {
                  parseLepodNotification(value);
                }
              });
            }
          }
        }
      }

      if (activeDeviceType == DeviceType.generic) {
        activeDeviceType = DeviceType.generic;
      }

      // --- Hipee: Run initialization sequence from protocol doc ---
      if (activeDeviceType == DeviceType.hipeePillBox && writeCharacteristic != null) {
        await _runPillBoxInitSequence();
      }

      _connectionStateController.add(true);
      return true;
    } catch (e) {
      log("Connection error: $e");
      _connectionStateController.add(false);
      return false;
    }
  }

  /// Runs the protocol initialization sequence:
  /// 1. Get Device Info
  /// 2. Sync Time
  /// 3. Get Alarm Status
  Future<void> _runPillBoxInitSequence() async {
    try {
      // Step 1: Get Device Info
      final infoPacket = pillBoxProtocol.buildGetDeviceInfo();
      await _writeToPillBox(infoPacket, "Get Device Info");
      await Future.delayed(const Duration(milliseconds: 200));

      // Step 2: Sync Time
      final timePacket = pillBoxProtocol.buildSyncTime();
      await _writeToPillBox(timePacket, "Sync Time");
      await Future.delayed(const Duration(milliseconds: 200));

      // Step 3: Get Alarm Status
      final alarmPacket = pillBoxProtocol.buildGetAlarmStatus();
      await _writeToPillBox(alarmPacket, "Get Alarm Status");
    } catch (e) {
      log("Init sequence error: $e");
    }
  }

  /// Write a packet to the Pill Box write characteristic.
  /// Uses writeWithoutResponse per the protocol doc (WRITE_CMD).
  Future<void> _writeToPillBox(List<int> packet, String label) async {
    if (writeCharacteristic == null) return;
    final hex = packet.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
    log("TX ($label): $hex");
    try {
      await writeCharacteristic!.write(packet, withoutResponse: true);
    } catch (e) {
      // Fall back to write-with-response if write-without-response fails
      log("writeWithoutResponse failed, retrying with response: $e");
      try {
        await writeCharacteristic!.write(packet, withoutResponse: false);
      } catch (e2) {
        log("Write failed: $e2");
      }
    }
  }

  /// Public method: send a pill box command
  Future<void> sendPillBoxCommand(List<int> packet, String label) async {
    await _writeToPillBox(packet, label);
  }

  /// Public method: send arbitrary raw bytes
  Future<void> sendRawBytes(List<int> bytes) async {
    await _writeToPillBox(bytes, "Raw");
  }

  /// Public method: send a Lepod Pro command packet
  Future<void> sendLepodCommand(int cmd, int seq, List<int> payload, String label) async {
    if (connectedDevice == null || writeCharacteristic == null) return;
    List<int> packet = buildLepodPacket(cmd, seq, payload);
    final hex = packet.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
    log("TX ($label): $hex");
    try {
      // Per snoop log, Lepod commands are sent via Write Command (withoutResponse: true)
      await writeCharacteristic!.write(packet, withoutResponse: true);
    } catch (e) {
      log("Lepod write failed, trying with response: $e");
      try {
        await writeCharacteristic!.write(packet, withoutResponse: false);
      } catch (e2) {
        log("Lepod write with response failed: $e2");
      }
    }
  }

  Future<void> disconnect() async {
    _connectionStateSubscription?.cancel();
    _connectionStateSubscription = null;
    if (connectedDevice != null) {
      try {
        await connectedDevice!.disconnect();
      } catch (_) {}
    }
    connectedDevice = null;
    writeCharacteristic = null;
    notifyCharacteristic = null;
    _rxBuffer.clear();
    _lepodDecompressor = null;
    _connectionStateController.add(false);
  }

  // --- BPW1 Watch: Send measurement trigger ---
  Future<void> triggerMeasurement(String type) async {
    if (connectedDevice == null || writeCharacteristic == null) return;

    int key = 0x04;
    if (type == "blood_pressure") key = 0x05;
    if (type == "blood_oxygen") key = 0x06;

    List<int> packet = buildCommandPacket(0x06, key, [0x01]);
    try {
      await writeCharacteristic!.write(packet, withoutResponse: false);
    } catch (e) {
      log("Measurement trigger error: $e");
    }
  }

  // --- BPW1 Watch: Notification Parser ---
  void parseIncomingNotification(List<int> packet) {
    _rxBuffer.addAll(packet);

    while (_rxBuffer.isNotEmpty) {
      if (_rxBuffer[0] != 0xE0) {
        _rxBuffer.removeAt(0);
        continue;
      }
      if (_rxBuffer.length < 3) break;

      int lengthField = ((_rxBuffer[1] & 0x01) << 8) | _rxBuffer[2];
      int totalLen = lengthField + 4;

      if (_rxBuffer.length < totalLen) break;

      List<int> fullPacket = _rxBuffer.sublist(0, totalLen);
      _rxBuffer.removeRange(0, totalLen);
      _processCompletePacket(fullPacket);
    }
  }

  void _processCompletePacket(List<int> packet) {
    int receivedSumcheck = packet[3];
    int calculated = calculateSumcheck(packet);
    if (receivedSumcheck != calculated) return;

    int cmd = packet[4];
    int key = packet[6];
    if (cmd != 0x03) return;

    int valLen = (packet[7] << 8) | packet[8];
    List<int> keyValue = packet.sublist(9, 9 + valLen);
    if (keyValue.length < 4) return;

    int timestampVal = (keyValue[0] << 8) | keyValue[1];
    int year = 2000 + ((timestampVal >> 9) & 0x3F);
    int month = (timestampVal >> 5) & 0x0F;
    int day = timestampVal & 0x1F;
    int count = keyValue[3];

    DateTime date = DateTime(year, month, day);
    List<WatchReading> readings = [];
    int itemOffset = 4;

    for (int i = 0; i < count; i++) {
      if (itemOffset + 8 > keyValue.length) break;
      List<int> itemBytes = keyValue.sublist(itemOffset, itemOffset + 8);
      int secondsFromMidnight = (itemBytes[0] << 24) | (itemBytes[1] << 16) | (itemBytes[2] << 8) | itemBytes[3];
      DateTime itemTime = date.add(Duration(seconds: secondsFromMidnight));

      if (key == 0x00) {
        readings.add(WatchReading(timestamp: itemTime, value: itemBytes[7].toDouble()));
      } else if (key == 0x01) {
        readings.add(WatchReading(
          timestamp: itemTime,
          value: itemBytes[6].toDouble(),
          systolic: itemBytes[6].toDouble(),
          diastolic: itemBytes[7].toDouble(),
        ));
      } else if (key == 0x02) {
        readings.add(WatchReading(timestamp: itemTime, value: itemBytes[7].toDouble()));
      }
      itemOffset += 8;
    }

    if (key == 0x00) _heartRateController.add(readings);
    if (key == 0x01) _bloodPressureController.add(readings);
    if (key == 0x02) _bloodOxygenController.add(readings);
  }

  // --- Lepod Pro Checksum (CRC-8 CCITT, poly=0x07, init=0x00, xor=0x00) ---
  int calculateCrc8(List<int> data) {
    int crc = 0x00;
    for (int b in data) {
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

  // --- Lepod Pro Packet Generator ---
  List<int> buildLepodPacket(int cmd, int seq, List<int> payload) {
    int len = payload.length;
    List<int> packet = [];
    packet.add(0xA5);
    packet.add(cmd);
    packet.add((~cmd) & 0xFF);
    packet.add(0x00); // Req
    packet.add(seq);
    packet.add(len & 0xFF);
    packet.add((len >> 8) & 0xFF);
    packet.addAll(payload);
    packet.add(calculateCrc8(packet));
    return packet;
  }

  // --- Lepod Pro Notification Parser ---
  void parseLepodNotification(List<int> packet) {
    _lepodBuffer.addAll(packet);

    while (_lepodBuffer.isNotEmpty) {
      if (_lepodBuffer[0] != 0xA5) {
        _lepodBuffer.removeAt(0);
        continue;
      }
      if (_lepodBuffer.length < 8) break;

      int cmd = _lepodBuffer[1];
      int notCmd = _lepodBuffer[2];
      if (cmd != ((~notCmd) & 0xFF)) {
        _lepodBuffer.removeAt(0);
        continue;
      }

      int len = _lepodBuffer[5] | (_lepodBuffer[6] << 8);
      int totalLen = 8 + len;

      if (_lepodBuffer.length < totalLen) break;

      List<int> fullPacket = _lepodBuffer.sublist(0, totalLen);
      _lepodBuffer.removeRange(0, totalLen);

      _processLepodPacket(fullPacket);
    }
  }

  void _processLepodPacket(List<int> packet) {
    int receivedCrc = packet.last;
    int calculatedCrc = calculateCrc8(packet.sublist(0, packet.length - 1));
    if (receivedCrc != calculatedCrc) {
      log("Lepod: CRC check failed!");
      return;
    }

    int cmd = packet[1];
    int type = packet[3]; // 0x00=Req, 0x01=Rsp
    if (type != 0x01) return; // Ignore request echo

    int len = packet[5] | (packet[6] << 8);
    List<int> payload = packet.sublist(7, 7 + len);

    if (cmd == 0x03) {
      // ECG packet
      if (payload.length >= 40) {
        int leadType = payload[21];
        int leadOffByte = payload[22];
        bool leadOffLA = (leadOffByte & 0x02) != 0;
        bool leadOffLL = (leadOffByte & 0x04) != 0;
        bool leadOffRA = (leadOffByte & 0x01) != 0;
        bool leadOff = leadOffLA || leadOffLL || leadOffRA;
        int heartRate = payload[24] | (payload[25] << 8);

        List<List<double>> channels = List.generate(8, (_) => []);

        if (!leadOff && payload.length > 40) {
          int expectedChannels = (leadType == 0) ? 8 : 4;
          if (_lepodDecompressor == null || _lepodDecompressor!.channelCount != expectedChannels) {
            _lepodDecompressor = LepodDecompressor(expectedChannels);
          }

          List<int> waveBytes = payload.sublist(40);
          for (int b in waveBytes) {
            List<int>? frame = _lepodDecompressor!.decodeByte(b);
            if (frame != null) {
              if (expectedChannels == 8) {
                for (int c = 0; c < 8; c++) {
                  channels[c].add(frame[c] * 0.0024414062);
                }
              } else {
                channels[0].add(0.0); // V6
                channels[1].add(frame[1] * 0.0024414062); // Lead I
                channels[2].add(frame[2] * 0.0024414062); // Lead II
                channels[3].add(frame[3] * 0.0024414062); // V1
                channels[4].add(0.0); // V2
                channels[5].add(0.0); // V3
                channels[6].add(0.0); // V4
                channels[7].add(frame[0] * 0.0024414062); // V5 (respiration)
              }
            }
          }
        }

        _lepodEcgController.add(LepodEcgData(
          leadOff: leadOff,
          heartRate: heartRate,
          channels: channels,
        ));
      }
    } else if (cmd == 0x09) {
      // Battery
      if (payload.length >= 14) {
        int battery = payload[13];
        _lepodBatteryController.add(battery);
      }
    } else if (cmd == 0xE1) {
      // Device Info
      String infoStr = String.fromCharCodes(payload).trim();
      _lepodInfoController.add(infoStr);
    }
  }
}

class LepodDecompressor {
  final int channelCount;
  int state = 0;
  int channelIndex = 0;
  int bitmask = 0;
  late List<int> lastValues;
  late List<int> currentValues;

  LepodDecompressor(this.channelCount) {
    lastValues = List.filled(channelCount, 0);
    currentValues = List.filled(channelCount, 0);
  }

  List<int>? decodeByte(int b) {
    int signedByte = b;
    if (signedByte > 127) signedByte -= 256;

    switch (state) {
      case 0:
        if (channelCount == 1) {
          if (signedByte == -128) {
            state = 1;
            return null;
          } else if (signedByte == 127) {
            state = 3;
            return null;
          } else if (signedByte == -127) {
            state = 4;
            return null;
          } else {
            lastValues[0] += signedByte;
            currentValues[0] = lastValues[0];
            return List.from(currentValues);
          }
        } else {
          if (signedByte == -128) {
            state = 17;
            bitmask = 0;
            channelIndex = 0;
            return null;
          } else {
            lastValues[channelIndex] += signedByte;
            currentValues[channelIndex] = lastValues[channelIndex];
            channelIndex++;
            if (channelIndex >= channelCount) {
              channelIndex = 0;
              return List.from(currentValues);
            }
            return null;
          }
        }

      case 17:
        bitmask = signedByte;
        if (signedByte != -1 && signedByte != 0) {
          currentValues[0] = 0;
        }
        state = 18;
        return null;

      case 18:
        if ((bitmask & (1 << channelIndex)) != 0) {
          lastValues[channelIndex] = b & 0xFF;
          state = 19;
          return null;
        } else {
          lastValues[channelIndex] += signedByte;
          currentValues[channelIndex] = lastValues[channelIndex];
          channelIndex++;
          if (channelIndex >= channelCount) {
            state = 0;
            channelIndex = 0;
            return List.from(currentValues);
          }
          return null;
        }

      case 19:
        int high = signedByte;
        int low = lastValues[channelIndex];
        int val = low | (high << 8);
        if (val >= 32768) val -= 65536;

        lastValues[channelIndex] = val;
        currentValues[channelIndex] = val;

        state = 18;
        channelIndex++;
        if (channelIndex >= channelCount) {
          state = 0;
          channelIndex = 0;
          return List.from(currentValues);
        }
        return null;

      case 1:
        lastValues[0] = b & 0xFF;
        state = 2;
        return null;
      case 2:
        int val = lastValues[0] | (signedByte << 8);
        if (val >= 32768) val -= 65536;
        lastValues[0] = val;
        currentValues[0] = val;
        state = 0;
        return List.from(currentValues);
      case 3:
        lastValues[0] += 127 + (b & 0xFF);
        currentValues[0] = lastValues[0];
        state = 0;
        return List.from(currentValues);
      case 4:
        lastValues[0] += -127 - (b & 0xFF);
        currentValues[0] = lastValues[0];
        state = 0;
        return List.from(currentValues);
    }
    return null;
  }
}
