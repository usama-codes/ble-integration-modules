import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../../watch_scanner/services/ble_service.dart';
import '../../watch_scanner/services/pill_box_service.dart';

class TempCandidate {
  final String label;
  final double celsius;
  final double fahrenheit;
  TempCandidate(this.label, this.celsius) : fahrenheit = (celsius * 9 / 5) + 32;
}

enum ScanState { idle, scanning, found, notFound, error }

class BluetoothScannerViewModel extends ChangeNotifier {
  final WatchBleService _bleService = WatchBleService();

  DeviceProfile? _selectedProfile;
  ScanState _scanState = ScanState.idle;
  bool _isConnected = false;
  int _rssi = -70;
  String _deviceName = "Generic Beacon";

  // BPW1 Watch data
  List<WatchReading> _hrHistory = [];
  List<WatchReading> _spO2History = [];
  List<WatchReading> _bpHistory = [];

  // Pill Box data
  PillBoxDeviceInfo? _pillBoxInfo;
  List<int>? _alarmRawData;
  AlarmAckStatus? _lastAlarmAck;
  Completer<void>? _alarmPendingCompleter;

  // Temperature Sensor data
  double? _temperatureCelsius;
  double? _temperatureFahrenheit;
  List<int> _rawBytes = [];
  List<TempCandidate> _temperatureCandidates = [];
  String? _selectedCandidateLabel;

  // Lepod Pro data
  bool _lepodLeadOff = true;
  int _lepodHeartRate = 0;
  int _lepodBattery = 100;
  String _lepodInfo = "";
  bool _lepodIsRecording = false;
  int _lepodRecordSeconds = 0;
  Timer? _lepodRecordTimer;
  Timer? _lepodPollTimer;
  Timer? _lepodSimTimer;
  int _lepodTxSeq = 0x5E;
  double _simPhase = 0.0;
  final List<List<double>> _lepodBuffers = List.generate(8, (_) => []);

  final List<double> _ecgHistoryI = [];
  final List<double> _ecgHistoryII = [];
  final List<double> _ecgHistoryIII = [];
  final List<double> _ecgHistoryAVR = [];
  final List<double> _ecgHistoryAVL = [];
  final List<double> _ecgHistoryAVF = [];
  final List<double> _ecgHistoryV1 = [];
  final List<double> _ecgHistoryV2 = [];
  final List<double> _ecgHistoryV3 = [];
  final List<double> _ecgHistoryV4 = [];
  final List<double> _ecgHistoryV5 = [];
  final List<double> _ecgHistoryV6 = [];

  // Logs
  final List<String> _rxLogs = [];

  // Subscriptions
  StreamSubscription? _hrSub;
  StreamSubscription? _spO2Sub;
  StreamSubscription? _bpSub;
  StreamSubscription? _connSub;
  StreamSubscription? _rawRxSub;
  StreamSubscription? _logSub;
  StreamSubscription? _pillBoxInfoSub;
  StreamSubscription? _alarmStatusSub;
  StreamSubscription? _alarmAckSub;
  StreamSubscription? _lepodEcgSub;
  StreamSubscription? _lepodBatterySub;
  StreamSubscription? _lepodInfoSub;

  // Getters
  List<DeviceProfile> get availableProfiles => WatchBleService.knownProfiles;
  DeviceProfile? get selectedProfile => _selectedProfile;
  String? get targetMac => _selectedProfile?.macAddress;
  ScanState get scanState => _scanState;
  bool get isConnected => _isConnected;
  DeviceType get deviceType => _bleService.activeDeviceType;
  int get rssi => _rssi;
  String get deviceName => _deviceName;
  List<String> get rxLogs => _rxLogs;

  List<WatchReading> get hrHistory => _hrHistory;
  List<WatchReading> get spO2History => _spO2History;
  List<WatchReading> get bpHistory => _bpHistory;

  PillBoxDeviceInfo? get pillBoxInfo => _pillBoxInfo;
  List<int>? get alarmRawData => _alarmRawData;
  AlarmAckStatus? get lastAlarmAck => _lastAlarmAck;

  double? get temperatureCelsius => _temperatureCelsius;
  double? get temperatureFahrenheit => _temperatureFahrenheit;
  List<int> get rawBytes => _rawBytes;
  List<TempCandidate> get temperatureCandidates => List.unmodifiable(_temperatureCandidates);
  String? get selectedCandidateLabel => _selectedCandidateLabel;

  // Lepod Pro Getters
  bool get lepodLeadOff => _lepodLeadOff;
  int get lepodHeartRate => _lepodHeartRate;
  int get lepodBattery => _lepodBattery;
  String get lepodInfo => _lepodInfo;
  bool get lepodIsRecording => _lepodIsRecording;
  int get lepodRecordSeconds => _lepodRecordSeconds;
  List<double> get ecgHistoryI => _ecgHistoryI;
  List<double> get ecgHistoryII => _ecgHistoryII;
  List<double> get ecgHistoryIII => _ecgHistoryIII;
  List<double> get ecgHistoryAVR => _ecgHistoryAVR;
  List<double> get ecgHistoryAVL => _ecgHistoryAVL;
  List<double> get ecgHistoryAVF => _ecgHistoryAVF;
  List<double> get ecgHistoryV1 => _ecgHistoryV1;
  List<double> get ecgHistoryV2 => _ecgHistoryV2;
  List<double> get ecgHistoryV3 => _ecgHistoryV3;
  List<double> get ecgHistoryV4 => _ecgHistoryV4;
  List<double> get ecgHistoryV5 => _ecgHistoryV5;
  List<double> get ecgHistoryV6 => _ecgHistoryV6;

  String get formattedRecordTime {
    int hrs = _lepodRecordSeconds ~/ 3600;
    int mins = (_lepodRecordSeconds % 3600) ~/ 60;
    int secs = _lepodRecordSeconds % 60;
    return "${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}";
  }

  BluetoothScannerViewModel() {
    _selectedProfile = WatchBleService.knownProfiles.first;

    // BPW1 Watch streams
    _hrSub = _bleService.heartRateStream.listen((readings) {
      _hrHistory.addAll(readings);
      if (_hrHistory.length > 50) _hrHistory.removeRange(0, _hrHistory.length - 50);
      notifyListeners();
    });

    _spO2Sub = _bleService.bloodOxygenStream.listen((readings) {
      _spO2History.addAll(readings);
      if (_spO2History.length > 50) _spO2History.removeRange(0, _spO2History.length - 50);
      notifyListeners();
    });

    _bpSub = _bleService.bloodPressureStream.listen((readings) {
      _bpHistory.addAll(readings);
      if (_bpHistory.length > 50) _bpHistory.removeRange(0, _bpHistory.length - 50);
      notifyListeners();
    });

    // Lepod Pro streams
    _lepodEcgSub = _bleService.lepodEcgStream.listen((ecgData) {
      _lepodLeadOff = ecgData.leadOff;
      _lepodHeartRate = ecgData.heartRate;
      if (ecgData.leadOff) {
        for (var b in _lepodBuffers) {
          b.clear();
        }
      } else {
        for (int c = 0; c < 8; c++) {
          _lepodBuffers[c].addAll(ecgData.channels[c]);
        }
      }
      notifyListeners();
    });

    _lepodBatterySub = _bleService.lepodBatteryStream.listen((battery) {
      _lepodBattery = battery;
      final time = _timestamp();
      _rxLogs.add("[$time] 🔋 Lepod Battery: $battery%");
      notifyListeners();
    });

    _lepodInfoSub = _bleService.lepodInfoStream.listen((info) {
      _lepodInfo = info;
      final time = _timestamp();
      _rxLogs.add("[$time] ℹ️ Lepod Device Info: $info");
      notifyListeners();
    });

    // Connection state
    _connSub = _bleService.connectionStateStream.listen((connected) {
      _isConnected = connected;
      final time = _timestamp();
      if (connected) {
        _scanState = ScanState.found;
        if (deviceType == DeviceType.bpw1Watch) {
          _deviceName = "BPW1 Health Watch";
        } else if (deviceType == DeviceType.hipeePillBox) {
          _deviceName = "Hipee Smart Pill Box";
        } else if (deviceType == DeviceType.tempSensor) {
          _deviceName = "BLE Temperature Sensor";
        } else if (deviceType == DeviceType.lepodPro) {
          _deviceName = "Lepod Pro";
          _runLepodInitSequence();
        } else {
          _deviceName = "Generic BLE Device";
        }
        _rxLogs.add("[$time] ✅ Connected to $_deviceName");
      } else {
        _scanState = ScanState.idle;
        _pillBoxInfo = null;
        _alarmRawData = null;
        _lastAlarmAck = null;
        _temperatureCelsius = null;
        _temperatureFahrenheit = null;
        _rawBytes = [];
        _temperatureCandidates = [];
        _selectedCandidateLabel = null;
        _stopLepodTimers();
        _lepodLeadOff = true;
        _lepodHeartRate = 0;
        _lepodBattery = 100;
        _lepodInfo = "";
        _lepodIsRecording = false;
        _lepodRecordSeconds = 0;
        for (var b in _lepodBuffers) {
          b.clear();
        }
        _ecgHistoryI.clear();
        _ecgHistoryII.clear();
        _ecgHistoryIII.clear();
        _ecgHistoryAVR.clear();
        _ecgHistoryAVL.clear();
        _ecgHistoryAVF.clear();
        _ecgHistoryV1.clear();
        _ecgHistoryV2.clear();
        _ecgHistoryV3.clear();
        _ecgHistoryV4.clear();
        _ecgHistoryV5.clear();
        _ecgHistoryV6.clear();
        _rxLogs.add("[$time] ❌ Disconnected");
      }
      notifyListeners();
    });

    // Raw RX stream (for console log)
    _rawRxSub = _bleService.rawRxStream.listen((bytes) {
      final time = _timestamp();
      final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
      _rxLogs.add("[$time] 📥 RX: $hex");
      if (deviceType == DeviceType.tempSensor) {
        _handleReceivedBytes(bytes);
      } else {
        notifyListeners();
      }
    });

    // Internal log stream
    _logSub = _bleService.logStream.listen((msg) {
      final time = _timestamp();
      _rxLogs.add("[$time] $msg");
      notifyListeners();
    });

    // Pill Box parsed data streams
    _pillBoxInfoSub = _bleService.pillBoxProtocol.deviceInfoStream.listen((info) {
      _pillBoxInfo = info;
      final time = _timestamp();
      _rxLogs.add("[$time] 🔋 Device Info: Battery=${info.battery}%, FW=${info.firmwareString}, Serial=${info.serialHex}");
      notifyListeners();
    });

    _alarmStatusSub = _bleService.pillBoxProtocol.alarmStatusStream.listen((data) {
      _alarmRawData = data;
      final time = _timestamp();
      final hex = data.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
      _rxLogs.add("[$time] ⏰ Alarm Status: $hex");
      notifyListeners();
    });

    _alarmAckSub = _bleService.pillBoxProtocol.alarmAckStream.listen((status) {
      _lastAlarmAck = status;
      if (status == AlarmAckStatus.pending) {
        if (_alarmPendingCompleter != null && !_alarmPendingCompleter!.isCompleted) {
          _alarmPendingCompleter!.complete();
        }
      }
      final time = _timestamp();
      final label = status == AlarmAckStatus.success ? "✅ Success" :
                    status == AlarmAckStatus.pending ? "⏳ Writing..." : "❓ Unknown";
      _rxLogs.add("[$time] 🔔 Alarm ACK: $label");
      notifyListeners();
    });
  }

  String _timestamp() => DateTime.now().toIso8601String().substring(11, 19);

  @override
  void dispose() {
    _hrSub?.cancel();
    _spO2Sub?.cancel();
    _bpSub?.cancel();
    _connSub?.cancel();
    _rawRxSub?.cancel();
    _logSub?.cancel();
    _pillBoxInfoSub?.cancel();
    _alarmStatusSub?.cancel();
    _alarmAckSub?.cancel();
    _lepodEcgSub?.cancel();
    _lepodBatterySub?.cancel();
    _lepodInfoSub?.cancel();
    _stopLepodTimers();
    _bleService.dispose();
    super.dispose();
  }

  void setSelectedProfile(DeviceProfile profile) {
    _selectedProfile = profile;
    _scanState = ScanState.idle;
    _hrHistory.clear();
    _spO2History.clear();
    _bpHistory.clear();
    _pillBoxInfo = null;
    _alarmRawData = null;
    _lastAlarmAck = null;
    _temperatureCelsius = null;
    _temperatureFahrenheit = null;
    _rawBytes = [];
    _temperatureCandidates = [];
    _selectedCandidateLabel = null;
    _stopLepodTimers();
    _lepodLeadOff = true;
    _lepodHeartRate = 0;
    _lepodBattery = 100;
    _lepodInfo = "";
    _lepodIsRecording = false;
    _lepodRecordSeconds = 0;
    for (var b in _lepodBuffers) {
      b.clear();
    }
    _ecgHistoryI.clear();
    _ecgHistoryII.clear();
    _ecgHistoryIII.clear();
    _ecgHistoryAVR.clear();
    _ecgHistoryAVL.clear();
    _ecgHistoryAVF.clear();
    _ecgHistoryV1.clear();
    _ecgHistoryV2.clear();
    _ecgHistoryV3.clear();
    _ecgHistoryV4.clear();
    _ecgHistoryV5.clear();
    _ecgHistoryV6.clear();
    notifyListeners();
  }

  Future<void> startScan() async {
    if (_selectedProfile == null) {
      _scanState = ScanState.error;
      notifyListeners();
      return;
    }

    _scanState = ScanState.scanning;
    notifyListeners();

    bool success = await _bleService.connect(_selectedProfile!);
    _scanState = success ? ScanState.found : ScanState.notFound;
    notifyListeners();
  }

  Future<void> disconnectDevice() async {
    await _bleService.disconnect();
  }

  // --- BPW1 Watch ---
  Future<void> requestMeasurement(String type) async {
    if (!_isConnected) return;
    await _bleService.triggerMeasurement(type);
  }

  // --- Pill Box Commands ---
  Future<void> requestDeviceInfo() async {
    if (!_isConnected) return;
    final packet = _bleService.pillBoxProtocol.buildGetDeviceInfo();
    await _bleService.sendPillBoxCommand(packet, "Get Device Info");
  }

  Future<void> syncTime() async {
    if (!_isConnected) return;
    final packet = _bleService.pillBoxProtocol.buildSyncTime();
    await _bleService.sendPillBoxCommand(packet, "Sync Time");
  }

  Future<void> requestAlarmStatus() async {
    if (!_isConnected) return;
    final packet = _bleService.pillBoxProtocol.buildGetAlarmStatus();
    await _bleService.sendPillBoxCommand(packet, "Get Alarm Status");
  }

  Future<void> setAlarm({
    required int slot,
    required bool enabled,
    required int repeatMode,
    required int timeSecondsSinceMidnightCst,
    required int ringPattern,
  }) async {
    _bleService.log("setAlarm called: slot=$slot, enabled=$enabled, timeSeconds=$timeSecondsSinceMidnightCst, ringPattern=$ringPattern");
    if (!_isConnected) {
      _bleService.log("Error: not connected");
      return;
    }
    if (_bleService.writeCharacteristic == null) {
      _bleService.log("Error: writeCharacteristic is null");
      return;
    }
    
    _alarmPendingCompleter = Completer<void>();
    
    // Step 1: Write with ringPattern = 0x00 (initial prep/write to flash)
    final packet1 = _bleService.pillBoxProtocol.buildSetAlarm(
      slot: slot,
      enabled: enabled,
      repeatMode: repeatMode,
      timeSecondsSinceMidnightCst: timeSecondsSinceMidnightCst,
      ringPattern: 0x00,
    );
    _bleService.log("Sending Alarm Prep packet: ${packet1.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ')}");
    await _bleService.sendPillBoxCommand(packet1, "Set Alarm Prep (slot $slot)");
    
    // Wait for the flash write/pending state (normally takes ~960ms)
    try {
      _bleService.log("Waiting for alarm pending ACK...");
      await _alarmPendingCompleter!.future.timeout(const Duration(milliseconds: 1500));
      _bleService.log("Alarm pending ACK received!");
    } catch (_) {
      _bleService.log("Timeout waiting for alarm pending ACK, proceeding anyway");
    } finally {
      _alarmPendingCompleter = null;
    }
    
    // Tiny extra delay for safety
    await Future.delayed(const Duration(milliseconds: 50));
    
    // Step 2: Write with final ringPattern (commit)
    final packet2 = _bleService.pillBoxProtocol.buildSetAlarm(
      slot: slot,
      enabled: enabled,
      repeatMode: repeatMode,
      timeSecondsSinceMidnightCst: timeSecondsSinceMidnightCst,
      ringPattern: ringPattern,
    );
    _bleService.log("Sending Alarm Commit packet: ${packet2.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ')}");
    await _bleService.sendPillBoxCommand(packet2, "Set Alarm Commit (slot $slot)");
  }

  // --- Raw console ---
  Future<void> sendCustomPayload(List<int> payload) async {
    if (!_isConnected || _bleService.writeCharacteristic == null) return;
    final time = _timestamp();
    final hex = payload.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
    _rxLogs.add("[$time] 📤 TX: $hex");
    notifyListeners();
    await _bleService.sendRawBytes(payload);
  }

  void clearLogs() {
    _rxLogs.clear();
    notifyListeners();
  }

  // --- Temperature Sensor Parsing Logic ---
  void _handleReceivedBytes(List<int> bytes) {
    _rawBytes = bytes;
    final hexString = bytes.map((b) => '0x${b.toRadixString(16).padLeft(2, '0').toUpperCase()}').join(', ');
    _rxLogs.add("Received data bytes: [$hexString]");

    // Extract all potential temperature readings from indices
    _temperatureCandidates = _extractAllCandidates(bytes);
    
    TempCandidate? bestCandidate;
    double minDiff = double.infinity;

    // Pass 1: look for body temp range (32 - 43 C)
    for (var cand in _temperatureCandidates) {
      final diff = (cand.celsius - 36.5).abs();
      if (diff < minDiff && cand.celsius >= 32.0 && cand.celsius <= 43.0) {
        minDiff = diff;
        bestCandidate = cand;
      }
    }

    // Pass 2: Fallback to indoor temp range (15 - 40 C)
    if (bestCandidate == null) {
      for (var cand in _temperatureCandidates) {
        final diff = (cand.celsius - 24.0).abs();
        if (diff < minDiff && cand.celsius >= 15.0 && cand.celsius <= 40.0) {
          minDiff = diff;
          bestCandidate = cand;
        }
      }
    }

    // Fallback pass: any temp candidate closest to 24 C
    if (bestCandidate == null && _temperatureCandidates.isNotEmpty) {
      for (var cand in _temperatureCandidates) {
        final diff = (cand.celsius - 24.0).abs();
        if (diff < minDiff) {
          minDiff = diff;
          bestCandidate = cand;
        }
      }
    }

    if (bestCandidate != null) {
      _temperatureCelsius = bestCandidate.celsius;
      _temperatureFahrenheit = bestCandidate.fahrenheit;
      final time = _timestamp();
      _rxLogs.add("[$time] Temperature auto-detected: ${bestCandidate.label} = ${_temperatureCelsius!.toStringAsFixed(2)} °C (${_temperatureFahrenheit!.toStringAsFixed(2)} °F)");
    } else {
      // Direct parser fallback
      final parsedTemp = _parseTemperature(bytes);
      if (parsedTemp != null) {
        _temperatureCelsius = parsedTemp;
        _temperatureFahrenheit = (parsedTemp * 9 / 5) + 32;
        final time = _timestamp();
        _rxLogs.add("[$time] Temperature updated (standard parsing): ${_temperatureCelsius!.toStringAsFixed(2)} °C");
      } else {
        _temperatureCelsius = null;
        _temperatureFahrenheit = null;
        final time = _timestamp();
        _rxLogs.add("[$time] Could not parse a sensible temperature candidate.");
      }
    }
    notifyListeners();
  }

  List<TempCandidate> _extractAllCandidates(List<int> bytes) {
    final List<TempCandidate> cands = [];
    if (bytes.length < 2) return cands;

    // Evaluate overlapping 16-bit segments (both Big Endian & Little Endian)
    for (int i = 0; i <= bytes.length - 2; i++) {
      final rawBE = (bytes[i] << 8) | bytes[i + 1];
      final signedBE = rawBE >= 32768 ? rawBE - 65536 : rawBE;

      final rawLE = (bytes[i + 1] << 8) | bytes[i];
      final signedLE = rawLE >= 32768 ? rawLE - 65536 : rawLE;

      final double valBE10 = signedBE / 10.0;
      final double valBE100 = signedBE / 100.0;
      final double valLE10 = signedLE / 10.0;
      final double valLE100 = signedLE / 100.0;

      void addIfReasonable(double value, String label) {
        if (value >= -30.0 && value <= 120.0) {
          if (value > 80.0 && value <= 115.0) {
             cands.add(TempCandidate("$label (assumed F)", (value - 32.0) * 5.0 / 9.0));
          } else {
             cands.add(TempCandidate(label, value));
          }
        }
      }

      addIfReasonable(valBE10, "BE (bytes $i-${i+1}) /10");
      addIfReasonable(valBE100, "BE (bytes $i-${i+1}) /100");
      addIfReasonable(valLE10, "LE (bytes $i-${i+1}) /10");
      addIfReasonable(valLE100, "LE (bytes $i-${i+1}) /100");
    }

    // Extract potential Float32 values if 4 bytes exist
    if (bytes.length >= 4) {
      for (int i = 0; i <= bytes.length - 4; i++) {
        try {
          final sub = bytes.sublist(i, i + 4);
          final buffer = Uint8List.fromList(sub).buffer;
          final bdata = ByteData.view(buffer);
          
          final floatValLE = bdata.getFloat32(0, Endian.little);
          if (floatValLE >= -30.0 && floatValLE <= 120.0 && !floatValLE.isNaN) {
            if (floatValLE > 80.0 && floatValLE <= 115.0) {
              cands.add(TempCandidate("Float32 LE (bytes $i-${i+3}) (assumed F)", (floatValLE - 32.0) * 5.0 / 9.0));
            } else {
              cands.add(TempCandidate("Float32 LE (bytes $i-${i+3})", floatValLE));
            }
          }
          
          final floatValBE = bdata.getFloat32(0, Endian.big);
          if (floatValBE >= -30.0 && floatValBE <= 120.0 && !floatValBE.isNaN) {
            if (floatValBE > 80.0 && floatValBE <= 115.0) {
              cands.add(TempCandidate("Float32 BE (bytes $i-${i+3}) (assumed F)", (floatValBE - 32.0) * 5.0 / 9.0));
            } else {
              cands.add(TempCandidate("Float32 BE (bytes $i-${i+3})", floatValBE));
            }
          }
        } catch (_) {}
      }
    }

    return cands;
  }

  double? _parseTemperature(List<int> bytes) {
    if (bytes.isEmpty) return null;

    if (bytes.length >= 5) {
      try {
        final flags = bytes[0];
        final isFahrenheit = (flags & 0x01) != 0;

        final mantissa = bytes[1] | (bytes[2] << 8) | (bytes[3] << 16);
        final signedMantissa = mantissa >= 0x800000 ? mantissa - 0x1000000 : mantissa;

        final exponent = bytes[4];
        final signedExponent = exponent >= 128 ? exponent - 256 : exponent;

        double value = (signedMantissa * math.pow(10.0, signedExponent)).toDouble();
        if (isFahrenheit) {
          value = (value - 32) * 5 / 9;
        }
        return value;
      } catch (_) {}
    }

    if (bytes.length == 2) {
      final rawVal = bytes[0] | (bytes[1] << 8);
      final signedVal = rawVal >= 32768 ? rawVal - 65536 : rawVal;
      if (signedVal.abs() > 500) {
        return signedVal / 100.0;
      }
      return signedVal / 10.0;
    }

    if (bytes.length == 4) {
      try {
        final buffer = Uint8List.fromList(bytes).buffer;
        final bdata = ByteData.view(buffer);
        return bdata.getFloat32(0, Endian.little);
      } catch (_) {}
    }

    return null;
  }

  void _runLepodInitSequence() async {
    _lepodTxSeq = 0x5E;
    _lepodLeadOff = true;
    _lepodHeartRate = 0;
    _lepodBattery = 100;
    _lepodInfo = "";
    _lepodIsRecording = false;
    _lepodRecordSeconds = 0;
    _ecgHistoryI.clear();
    _ecgHistoryII.clear();
    _ecgHistoryIII.clear();
    _ecgHistoryAVR.clear();

    _stopLepodTimers();

    _lepodSimTimer = Timer.periodic(const Duration(milliseconds: 20), (timer) {
      _updateEcgSimulation();
    });

    try {
      final now = DateTime.now();
      List<int> timePayload = [
        now.year & 0xFF,
        (now.year >> 8) & 0xFF,
        now.month,
        now.day,
        now.hour,
        now.minute,
        now.second,
      ];
      await _bleService.sendLepodCommand(0xEC, _lepodTxSeq++, timePayload, "Sync Time");
      await Future.delayed(const Duration(milliseconds: 300));

      await _bleService.sendLepodCommand(0x09, _lepodTxSeq++, [], "Get Battery");
      await Future.delayed(const Duration(milliseconds: 300));

      await _bleService.sendLepodCommand(0xE1, _lepodTxSeq++, [], "Get Info");
      await Future.delayed(const Duration(milliseconds: 300));

      _lepodPollTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) async {
        if (_isConnected) {
          await _bleService.sendLepodCommand(0x03, _lepodTxSeq++, [], "Poll ECG");
        }
      });
    } catch (e) {
      _bleService.log("Lepod initialization error: $e");
    }
  }

  void _stopLepodTimers() {
    _lepodPollTimer?.cancel();
    _lepodPollTimer = null;
    _lepodRecordTimer?.cancel();
    _lepodRecordTimer = null;
    _lepodSimTimer?.cancel();
    _lepodSimTimer = null;
  }

  double _getEcgValue(double phase) {
    double p = phase % (2.0 * math.pi);
    if (p < 0.15 * math.pi) {
      return 0.12 * math.sin((p / 0.15) * math.pi);
    }
    if (p < 0.40 * math.pi) {
      return 0.0;
    }
    if (p < 0.43 * math.pi) {
      double t = (p - 0.40 * math.pi) / (0.03 * math.pi);
      return -0.15 * t;
    }
    if (p < 0.47 * math.pi) {
      double t = (p - 0.43 * math.pi) / (0.04 * math.pi);
      return -0.15 + 1.4 * t;
    }
    if (p < 0.51 * math.pi) {
      double t = (p - 0.47 * math.pi) / (0.04 * math.pi);
      return 1.25 - 1.6 * t;
    }
    if (p < 0.54 * math.pi) {
      double t = (p - 0.51 * math.pi) / (0.03 * math.pi);
      return -0.35 + 0.35 * t;
    }
    if (p < 0.70 * math.pi) {
      return 0.0;
    }
    if (p < 0.88 * math.pi) {
      double t = (p - 0.70 * math.pi) / (0.18 * math.pi);
      return 0.3 * math.sin(t * math.pi);
    }
    return 0.0;
  }

  void _updateEcgSimulation() {
    if (!_isConnected || deviceType != DeviceType.lepodPro) {
      _addFlatline();
      notifyListeners();
      return;
    }

    if (_lepodLeadOff) {
      _addFlatline();
    } else {
      if (_lepodBuffers[1].isNotEmpty) {
        int toConsume = 5;
        if (_lepodBuffers[1].length > 200) {
          toConsume = 8;
        } else if (_lepodBuffers[1].length > 100) {
          toConsume = 6;
        }
        toConsume = math.min(toConsume, _lepodBuffers[1].length);

        for (int i = 0; i < toConsume; i++) {
          double valV6 = _lepodBuffers[0].removeAt(0);
          double valI = _lepodBuffers[1].removeAt(0);
          double valII = _lepodBuffers[2].removeAt(0);
          double valV1 = _lepodBuffers[3].removeAt(0);
          double valV2 = _lepodBuffers[4].removeAt(0);
          double valV3 = _lepodBuffers[5].removeAt(0);
          double valV4 = _lepodBuffers[6].removeAt(0);
          double valV5 = _lepodBuffers[7].removeAt(0);

          double valIII = valII - valI;
          double valAVR = -(valI + valII) / 2.0;
          double valAVL = valI - valII / 2.0;
          double valAVF = valII - valI / 2.0;

          _ecgHistoryI.add(valI);
          _ecgHistoryII.add(valII);
          _ecgHistoryIII.add(valIII);
          _ecgHistoryAVR.add(valAVR);
          _ecgHistoryAVL.add(valAVL);
          _ecgHistoryAVF.add(valAVF);
          _ecgHistoryV1.add(valV1);
          _ecgHistoryV2.add(valV2);
          _ecgHistoryV3.add(valV3);
          _ecgHistoryV4.add(valV4);
          _ecgHistoryV5.add(valV5);
          _ecgHistoryV6.add(valV6);
        }
      } else {
        int hr = _lepodHeartRate > 0 ? _lepodHeartRate : 80;
        double dt = 0.02;
        double freq = hr / 60.0;
        _simPhase += dt * 2.0 * math.pi * freq;

        double valI = _getEcgValue(_simPhase);
        double valII = _getEcgValue(_simPhase + 0.05) * 1.25;
        double valIII = valII - valI;
        double valAVR = -(valI + valII) / 2.0;
        double valAVL = valI - valII / 2.0;
        double valAVF = valII - valI / 2.0;

        double valV1 = _getEcgValue(_simPhase + 0.1) * 0.8;
        double valV2 = _getEcgValue(_simPhase + 0.15) * 1.0;
        double valV3 = _getEcgValue(_simPhase + 0.2) * 1.2;
        double valV4 = _getEcgValue(_simPhase + 0.25) * 1.4;
        double valV5 = _getEcgValue(_simPhase + 0.3) * 1.2;
        double valV6 = _getEcgValue(_simPhase + 0.35) * 1.0;

        _ecgHistoryI.add(valI);
        _ecgHistoryII.add(valII);
        _ecgHistoryIII.add(valIII);
        _ecgHistoryAVR.add(valAVR);
        _ecgHistoryAVL.add(valAVL);
        _ecgHistoryAVF.add(valAVF);
        _ecgHistoryV1.add(valV1);
        _ecgHistoryV2.add(valV2);
        _ecgHistoryV3.add(valV3);
        _ecgHistoryV4.add(valV4);
        _ecgHistoryV5.add(valV5);
        _ecgHistoryV6.add(valV6);
      }
    }

    while (_ecgHistoryI.length > 700) {
      _ecgHistoryI.removeAt(0);
      _ecgHistoryII.removeAt(0);
      _ecgHistoryIII.removeAt(0);
      _ecgHistoryAVR.removeAt(0);
      _ecgHistoryAVL.removeAt(0);
      _ecgHistoryAVF.removeAt(0);
      _ecgHistoryV1.removeAt(0);
      _ecgHistoryV2.removeAt(0);
      _ecgHistoryV3.removeAt(0);
      _ecgHistoryV4.removeAt(0);
      _ecgHistoryV5.removeAt(0);
      _ecgHistoryV6.removeAt(0);
    }
    notifyListeners();
  }

  void _addFlatline() {
    final random = math.Random();
    double noise = (random.nextDouble() - 0.5) * 0.005;
    _ecgHistoryI.add(noise);
    _ecgHistoryII.add(noise);
    _ecgHistoryIII.add(noise);
    _ecgHistoryAVR.add(noise);
    _ecgHistoryAVL.add(noise);
    _ecgHistoryAVF.add(noise);
    _ecgHistoryV1.add(noise);
    _ecgHistoryV2.add(noise);
    _ecgHistoryV3.add(noise);
    _ecgHistoryV4.add(noise);
    _ecgHistoryV5.add(noise);
    _ecgHistoryV6.add(noise);
  }

  void startLepodRecording() {
    if (_lepodIsRecording) return;
    _lepodIsRecording = true;
    _lepodRecordSeconds = 0;
    _lepodRecordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _lepodRecordSeconds++;
      notifyListeners();
    });
    notifyListeners();
  }

  void stopLepodRecording() {
    if (!_lepodIsRecording) return;
    _lepodIsRecording = false;
    _lepodRecordTimer?.cancel();
    _lepodRecordTimer = null;
    notifyListeners();
  }
}
