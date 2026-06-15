import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../viewmodel/bluetooth_scanner_viewmodel.dart';
import '../../watch_scanner/services/ble_service.dart';
import '../../watch_scanner/services/pill_box_service.dart';

class BluetoothScannerView extends StatefulWidget {
  const BluetoothScannerView({super.key});

  @override
  State<BluetoothScannerView> createState() => _BluetoothScannerViewState();
}

class _BluetoothScannerViewState extends State<BluetoothScannerView> {
  final TextEditingController _alarmHourController = TextEditingController(text: "10");
  final TextEditingController _alarmMinuteController = TextEditingController(text: "30");
  int _selectedAlarmSlot = 1;

  @override
  void dispose() {
    _alarmHourController.dispose();
    _alarmMinuteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BluetoothScannerViewModel>();
    final isLepod = vm.isConnected && vm.deviceType == DeviceType.lepodPro;

    return Scaffold(
      backgroundColor: isLepod ? Colors.white : null,
      bottomNavigationBar: null,
      body: Container(
        decoration: isLepod ? null : const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: isLepod ? EdgeInsets.zero : const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isLepod) ...[
                  _buildHeader(),
                  const SizedBox(height: 20),
                  _buildConnectionCard(vm),
                  const SizedBox(height: 20),
                ],
                if (vm.scanState == ScanState.scanning) _buildScanningIndicator(),
                if (vm.isConnected) ...[
                  if (vm.deviceType == DeviceType.bpw1Watch)
                    _buildWatchDashboard(vm)
                  else if (vm.deviceType == DeviceType.hipeePillBox)
                    _buildPillBoxDashboard(vm)
                  else if (vm.deviceType == DeviceType.tempSensor)
                    _buildTemperatureDashboard(vm)
                  else if (vm.deviceType == DeviceType.lepodPro)
                    _buildLepodProDashboard(vm)
                  else
                    _buildGenericDeviceCard(vm),
                ] else if (vm.scanState == ScanState.notFound)
                  _buildErrorCard("Device not found. Check the MAC address and make sure the device is in range."),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Header ---
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "AETHER LINK",
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            foreground: Paint()
              ..shader = const LinearGradient(
                colors: [Color(0xFF00FFCC), Color(0xFF00B4DB)],
              ).createShader(const Rect.fromLTWH(0.0, 0.0, 200.0, 70.0)),
          ),
        ),
        const Text(
          "Next-Gen BLE Diagnostics & Health Hub",
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
      ],
    );
  }

  // --- Connection Card ---
  Widget _buildConnectionCard(BluetoothScannerViewModel vm) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Device Connection", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          DropdownButtonFormField<DeviceProfile>(
            value: vm.selectedProfile,
            dropdownColor: const Color(0xFF203A43),
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration("Select Device"),
            items: vm.availableProfiles.map((p) => DropdownMenuItem(value: p, child: Text(p.name))).toList(),
            onChanged: vm.isConnected ? null : (v) { if (v != null) vm.setSelectedProfile(v); },
          ),
          const SizedBox(height: 8),
          Text("MAC: ${vm.targetMac ?? 'None'}", style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: vm.isConnected ? Colors.redAccent : const Color(0xFF00FFCC),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () => vm.isConnected ? vm.disconnectDevice() : vm.startScan(),
              child: Text(
                vm.isConnected ? "DISCONNECT" : (vm.scanState == ScanState.scanning ? "CONNECTING..." : "CONNECT"),
                style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Scanning Indicator ---
  Widget _buildScanningIndicator() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF00FFCC))),
          SizedBox(height: 10),
          Text("Scanning & connecting via Bluetooth...", style: TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  // --- Error Card ---
  Widget _buildErrorCard(String message) {
    return _GlassCard(
      borderColor: Colors.redAccent.withOpacity(0.5),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 36),
          const SizedBox(width: 15),
          Expanded(child: Text(message, style: const TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  // --- Generic Device ---
  Widget _buildGenericDeviceCard(BluetoothScannerViewModel vm) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.bluetooth, color: Color(0xFF00FFCC)),
            SizedBox(width: 10),
            Text("Generic BLE Device", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 15),
          Text("Name: ${vm.deviceName}", style: const TextStyle(color: Colors.white70)),
          Text("MAC: ${vm.targetMac}", style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  // ==========================================
  // TEMPERATURE DASHBOARD
  // ==========================================

  Widget _buildTemperatureDashboard(BluetoothScannerViewModel vm) {
    final hasTemp = vm.temperatureCelsius != null;
    final bytesStr = vm.rawBytes.isEmpty
        ? "No data received yet"
        : vm.rawBytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDeviceSummary(vm),
        const SizedBox(height: 15),
        _GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.thermostat, color: Color(0xFF00FFCC), size: 24),
                  const SizedBox(width: 8),
                  const Text(
                    "Temperature Stream",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (hasTemp) ...[
                Center(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            vm.temperatureCelsius!.toStringAsFixed(1),
                            style: const TextStyle(
                              fontSize: 54,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            " °C",
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00FFCC),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        "${vm.temperatureFahrenheit!.toStringAsFixed(1)} °F",
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 20.0),
                    child: Column(
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Color(0xFF00FFCC)),
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          "Waiting for temperature notifications...",
                          style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Divider(color: Colors.white12),
              const SizedBox(height: 10),
              const Text(
                "RAW PAYLOAD (HEX):",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.white54,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: Text(
                  bytesStr,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF00FFCC),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        _buildConsoleCard(vm),
      ],
    );
  }

  // ==========================================
  // PILL BOX DASHBOARD
  // ==========================================

  Widget _buildPillBoxDashboard(BluetoothScannerViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDeviceSummary(vm),
        const SizedBox(height: 15),
        _buildDeviceInfoCard(vm),
        const SizedBox(height: 15),
        _buildCommandsCard(vm),
        const SizedBox(height: 15),
        _buildAlarmCard(vm),
        const SizedBox(height: 15),
        _buildConsoleCard(vm),
      ],
    );
  }

  // --- Device Summary Bar ---
  Widget _buildDeviceSummary(BluetoothScannerViewModel vm) {
    return _GlassCard(
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFF00FFCC),
            child: Icon(Icons.medication, color: Colors.black),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vm.deviceName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                Text("MAC: ${vm.targetMac}", style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text("CONNECTED", style: TextStyle(color: Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --- Device Info Card (Battery, FW, Serial) ---
  Widget _buildDeviceInfoCard(BluetoothScannerViewModel vm) {
    final info = vm.pillBoxInfo;
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(children: [
                Icon(Icons.info_outline, color: Color(0xFF00FFCC), size: 20),
                SizedBox(width: 8),
                Text("Device Info", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ]),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                onPressed: vm.requestDeviceInfo,
                tooltip: "Refresh Info",
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (info != null) ...[
            // Battery row
            Row(
              children: [
                Icon(
                  info.battery > 60 ? Icons.battery_full :
                  info.battery > 20 ? Icons.battery_3_bar : Icons.battery_alert,
                  color: info.battery > 60 ? Colors.greenAccent :
                         info.battery > 20 ? Colors.orangeAccent : Colors.redAccent,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Battery: ${info.battery}%", style: const TextStyle(color: Colors.white, fontSize: 14)),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: info.battery / 100.0,
                          backgroundColor: Colors.white12,
                          valueColor: AlwaysStoppedAnimation(
                            info.battery > 60 ? Colors.greenAccent :
                            info.battery > 20 ? Colors.orangeAccent : Colors.redAccent,
                          ),
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _infoRow("Firmware", info.firmwareString),
            const SizedBox(height: 6),
            _infoRow("Serial", info.serialHex),
          ] else
            const Text("Waiting for device info...", style: TextStyle(color: Colors.white30, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 13)),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontFamily: "monospace")),
      ],
    );
  }

  // --- Commands Card (Time Sync, etc.) ---
  Widget _buildCommandsCard(BluetoothScannerViewModel vm) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.send, color: Color(0xFF00FFCC), size: 20),
            SizedBox(width: 8),
            Text("Commands", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _cmdButton("🔋 Get Info", vm.requestDeviceInfo),
              _cmdButton("🕐 Sync Time", vm.syncTime),
              _cmdButton("⏰ Get Alarms", vm.requestAlarmStatus),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cmdButton(String label, VoidCallback onTap) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white.withOpacity(0.08),
        foregroundColor: const Color(0xFF00FFCC),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Colors.white12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      onPressed: onTap,
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );
  }

  // --- Alarm Card ---
  Widget _buildAlarmCard(BluetoothScannerViewModel vm) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.alarm, color: Colors.orangeAccent, size: 20),
            SizedBox(width: 8),
            Text("Set Alarm", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 12),

          // Slot selector
          Row(
            children: [
              const Text("Slot:", style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(width: 10),
              DropdownButton<int>(
                value: _selectedAlarmSlot,
                dropdownColor: const Color(0xFF203A43),
                style: const TextStyle(color: Colors.white),
                underline: Container(height: 1, color: Colors.white30),
                items: List.generate(4, (i) => DropdownMenuItem(value: i + 1, child: Text("Slot ${i + 1}"))),
                onChanged: (v) => setState(() => _selectedAlarmSlot = v ?? 1),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Time inputs
          Row(
            children: [
              const Text("Time:", style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(width: 10),
              SizedBox(
                width: 60,
                child: TextField(
                  controller: _alarmHourController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontFamily: "monospace"),
                  decoration: _compactInput("HH"),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(":", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              SizedBox(
                width: 60,
                child: TextField(
                  controller: _alarmMinuteController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontFamily: "monospace"),
                  decoration: _compactInput("MM"),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Send button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orangeAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.alarm_add, size: 20),
              label: const Text("SET ALARM", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
              onPressed: () => _onSetAlarm(vm),
            ),
          ),

          // ACK status
          if (vm.lastAlarmAck != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Icon(
                vm.lastAlarmAck == AlarmAckStatus.success ? Icons.check_circle : Icons.hourglass_bottom,
                color: vm.lastAlarmAck == AlarmAckStatus.success ? Colors.greenAccent : Colors.orangeAccent,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                vm.lastAlarmAck == AlarmAckStatus.success ? "Alarm saved!" :
                vm.lastAlarmAck == AlarmAckStatus.pending ? "Writing to flash..." : "Unknown status",
                style: TextStyle(
                  color: vm.lastAlarmAck == AlarmAckStatus.success ? Colors.greenAccent : Colors.orangeAccent,
                  fontSize: 12,
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  void _onSetAlarm(BluetoothScannerViewModel vm) {
    final hour = int.tryParse(_alarmHourController.text) ?? 0;
    final minute = int.tryParse(_alarmMinuteController.text) ?? 0;

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Invalid time. Use 0-23 for hours and 0-59 for minutes.")),
      );
      return;
    }

    // 1. Construct target DateTime in local timezone today
    final localNow = DateTime.now();
    var alarmTimeLocal = DateTime(
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );

    // If target time is in the past, schedule for tomorrow
    if (alarmTimeLocal.isBefore(localNow)) {
      alarmTimeLocal = alarmTimeLocal.add(const Duration(days: 1));
    }

    // 2. Convert to China Standard Time (GMT+8) timezone-agnostically
    final alarmTimeUtc = alarmTimeLocal.toUtc();
    final alarmTimeCst = alarmTimeUtc.add(const Duration(hours: 8));

    // 3. Calculate seconds since midnight in CST
    final secondsSinceMidnightCst = (alarmTimeCst.hour * 3600) + (alarmTimeCst.minute * 60);

    vm.setAlarm(
      slot: _selectedAlarmSlot,
      enabled: true,
      repeatMode: 0x01,      // once (per snoop log)
      dayOfWeekMask: 0x00,   // today only (per snoop log)
      timeSecondsSinceMidnightCst: secondsSinceMidnightCst,
      ringPattern: 0x7F,     // enable ring (Step 2 commit is 0x7F)
    );
  }

  // --- Console Log ---
  Widget _buildConsoleCard(BluetoothScannerViewModel vm) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(children: [
                Icon(Icons.terminal, color: Color(0xFF00FFCC), size: 20),
                SizedBox(width: 8),
                Text("Live Console", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ]),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white60),
                onPressed: vm.clearLogs,
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text("Clear", style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Console terminal
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            padding: const EdgeInsets.all(8),
            child: vm.rxLogs.isEmpty
                ? const Center(child: Text("No events yet.", textAlign: TextAlign.center, style: TextStyle(color: Colors.white30, fontSize: 12)))
                : ListView.builder(
                    itemCount: vm.rxLogs.length,
                    reverse: true,
                    itemBuilder: (context, index) {
                      final msg = vm.rxLogs[vm.rxLogs.length - 1 - index];
                      Color color = Colors.white60;
                      if (msg.contains("📥") || msg.contains("RX")) color = Colors.greenAccent;
                      if (msg.contains("📤") || msg.contains("TX")) color = const Color(0xFF00FFCC);
                      if (msg.contains("✅")) color = Colors.greenAccent;
                      if (msg.contains("❌") || msg.contains("Error")) color = Colors.redAccent;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: Text(msg, style: TextStyle(color: color, fontSize: 11, fontFamily: "monospace")),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BPW1 WATCH DASHBOARD (unchanged)
  // ==========================================

  Widget _buildWatchDashboard(BluetoothScannerViewModel vm) {
    double currentHR = vm.hrHistory.isNotEmpty ? vm.hrHistory.last.value : 0;
    double currentSpO2 = vm.spO2History.isNotEmpty ? vm.spO2History.last.value : 0;
    double currentSys = vm.bpHistory.isNotEmpty ? vm.bpHistory.last.systolic ?? 0 : 0;
    double currentDia = vm.bpHistory.isNotEmpty ? vm.bpHistory.last.diastolic ?? 0 : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDeviceSummary(vm),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: _buildMetricCard(title: "HEART RATE", value: currentHR > 0 ? "${currentHR.toInt()} bpm" : "--", icon: Icons.favorite, color: Colors.redAccent)),
          const SizedBox(width: 15),
          Expanded(child: _buildMetricCard(title: "BLOOD OXYGEN", value: currentSpO2 > 0 ? "${currentSpO2.toInt()}%" : "--", icon: Icons.opacity, color: Colors.blueAccent)),
        ]),
        const SizedBox(height: 15),
        _buildMetricCard(title: "BLOOD PRESSURE", value: (currentSys > 0 && currentDia > 0) ? "${currentSys.toInt()}/${currentDia.toInt()} mmHg" : "--", icon: Icons.speed, color: Colors.purpleAccent),
      ],
    );
  }

  Widget _buildMetricCard({required String title, required String value, required IconData icon, required Color color}) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Row(children: [Icon(icon, color: color, size: 20), const SizedBox(width: 8), Expanded(child: Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)))])),
          ]),
          const SizedBox(height: 10),
          FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900))),
        ],
      ),
    );
  }

  // --- Helpers ---
  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70),
      enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white30), borderRadius: BorderRadius.circular(12)),
      focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: Color(0xFF00FFCC)), borderRadius: BorderRadius.circular(12)),
    );
  }

  InputDecoration _compactInput(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white30),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white24), borderRadius: BorderRadius.circular(8)),
      focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: Color(0xFF00FFCC)), borderRadius: BorderRadius.circular(8)),
    );
  }
}

// --- Glassmorphic Container ---
class _GlassCard extends StatelessWidget {
  final Widget child;
  final Color? borderColor;

  const _GlassCard({required this.child, this.borderColor});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor ?? Colors.white.withOpacity(0.1), width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

// ==========================================
// LEPOD PRO GRAPH & DASHBOARD COMPONENTS
// ==========================================

class EcgGridPainter extends CustomPainter {
  const EcgGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paintThin = Paint()
      ..color = Colors.red.withOpacity(0.08)
      ..strokeWidth = 0.5;
    final paintThick = Paint()
      ..color = Colors.red.withOpacity(0.25)
      ..strokeWidth = 1.0;

    double gridSpacing = 5.0; // 5px = 1mm, 5 small boxes = 1 major box (5mm = 1mV)
    int gridCountX = (size.width / gridSpacing).ceil();
    int gridCountY = (size.height / gridSpacing).ceil();

    for (int i = 0; i <= gridCountX; i++) {
      double x = i * gridSpacing;
      if (i % 5 == 0) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paintThick);
      } else {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paintThin);
      }
    }

    for (int i = 0; i <= gridCountY; i++) {
      double y = i * gridSpacing;
      if (i % 5 == 0) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paintThick);
      } else {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paintThin);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class EcgWavePainter extends CustomPainter {
  final List<double> points;

  const EcgWavePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final paint = Paint()
      ..color = Colors.red
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    double midY = size.height / 2.0;
    double scale = 25.0; // 1 mV = 5 small grid boxes (25.0 pixels)
    double dx = size.width / 700.0;

    path.moveTo(0, midY - points[0] * scale);

    for (int i = 1; i < points.length; i++) {
      double x = i * dx;
      double y = midY - points[i] * scale;
      y = y.clamp(2.0, size.height - 2.0);
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant EcgWavePainter oldDelegate) {
    return true;
  }
}

class _BlinkingDot extends StatefulWidget {
  const _BlinkingDot();

  @override
  State<_BlinkingDot> createState() => _BlinkingDotState();
}

class _BlinkingDotState extends State<_BlinkingDot> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 10,
        height: 10,
        decoration: const BoxDecoration(
          color: Colors.red,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

extension _LepodProDashboard on _BluetoothScannerViewState {
  Widget _buildLepodProDashboard(BluetoothScannerViewModel vm) {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "ECG",
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.notifications, color: Colors.grey[200], size: 28),
                    const SizedBox(width: 16),
                    const Icon(Icons.favorite, color: Colors.red, size: 28),
                    const SizedBox(width: 8),
                    Text(
                      vm.lepodLeadOff ? "--" : "${vm.lepodHeartRate}",
                      style: const TextStyle(
                        color: Colors.orange,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Container(
            height: 520,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.symmetric(horizontal: BorderSide(color: Colors.grey[200]!, width: 1.5)),
            ),
            child: Stack(
              children: [
                SingleChildScrollView(
                  child: CustomPaint(
                    painter: const EcgGridPainter(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                          child: Text(
                            "5mm/mV",
                            style: TextStyle(
                              color: Colors.blue,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        _buildEcgLeadRow("I", vm.ecgHistoryI),
                        _buildEcgLeadRow("II", vm.ecgHistoryII),
                        _buildEcgLeadRow("III", vm.ecgHistoryIII),
                        _buildEcgLeadRow("aVR", vm.ecgHistoryAVR),
                        _buildEcgLeadRow("aVL", vm.ecgHistoryAVL),
                        _buildEcgLeadRow("aVF", vm.ecgHistoryAVF),
                        _buildEcgLeadRow("V1", vm.ecgHistoryV1),
                        _buildEcgLeadRow("V2", vm.ecgHistoryV2),
                        _buildEcgLeadRow("V3", vm.ecgHistoryV3),
                        _buildEcgLeadRow("V4", vm.ecgHistoryV4),
                        _buildEcgLeadRow("V5", vm.ecgHistoryV5),
                        _buildEcgLeadRow("V6", vm.ecgHistoryV6),
                      ],
                    ),
                  ),
                ),

                if (vm.lepodLeadOff)
                  Positioned.fill(
                    child: ClipRRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                        child: Container(
                          color: Colors.white.withOpacity(0.85),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 48),
                              const SizedBox(height: 12),
                              const Text(
                                "LEADS OFF",
                                style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32.0),
                                child: Text(
                                  "Please touch both metal electrodes with your fingers or attach the device chest strap to start real-time ECG streaming.",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey[700], fontSize: 13, height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),



          if (vm.lepodIsRecording) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const _BlinkingDot(),
                        const SizedBox(width: 8),
                        Text(
                          vm.formattedRecordTime,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: vm.stopLepodRecording,
                      child: const Text("Stop", style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          ],

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            child: _buildLepodConsoleCard(vm),
          ),
        ],
      ),
    );
  }

  Widget _buildLepodConsoleCard(BluetoothScannerViewModel vm) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 3))
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(children: [
                Icon(Icons.terminal, color: Color(0xFF00FFCC), size: 18),
                SizedBox(width: 8),
                Text("Live Diagnostic Logs", style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
              ]),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white60),
                onPressed: vm.clearLogs,
                icon: const Icon(Icons.delete_outline, size: 14),
                label: const Text("Clear", style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
             height: 150,
             decoration: BoxDecoration(
               color: Colors.black.withOpacity(0.35),
               borderRadius: BorderRadius.circular(10),
               border: Border.all(color: Colors.white10),
             ),
             padding: const EdgeInsets.all(8),
             child: vm.rxLogs.isEmpty
                 ? const Center(child: Text("Waiting for diagnostics. Polling device...", style: TextStyle(color: Colors.white30, fontSize: 11)))
                 : ListView.builder(
                     itemCount: vm.rxLogs.length,
                     reverse: true,
                     itemBuilder: (context, index) {
                       final msg = vm.rxLogs[vm.rxLogs.length - 1 - index];
                       Color color = Colors.white60;
                       if (msg.contains("📥") || msg.contains("RX")) color = Colors.greenAccent;
                       if (msg.contains("📤") || msg.contains("TX")) color = const Color(0xFF00FFCC);
                       if (msg.contains("✅")) color = Colors.greenAccent;
                       if (msg.contains("❌") || msg.contains("Error")) color = Colors.redAccent;
                       if (msg.contains("🔋")) color = Colors.amberAccent;
                       return Padding(
                         padding: const EdgeInsets.symmetric(vertical: 1),
                         child: Text(msg, style: TextStyle(color: color, fontSize: 10, fontFamily: "monospace")),
                       );
                     },
                   ),
          ),
        ],
      ),
    );
  }

  Widget _buildEcgLeadRow(String leadName, List<double> history) {
    return Container(
      height: 100,
      margin: EdgeInsets.zero,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black12, width: 0.5)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 4,
            top: 50.0 - 25.0,
            height: 25.0,
            width: 10,
            child: Container(
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: Colors.black87, width: 1.5),
                  top: BorderSide(color: Colors.black87, width: 1.5),
                  right: BorderSide(color: Colors.black87, width: 1.5),
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            top: 52,
            child: const Text(
              "1mV",
              style: TextStyle(color: Colors.black54, fontSize: 8, fontWeight: FontWeight.bold),
            ),
          ),

          Positioned.fill(
            child: CustomPaint(
              painter: EcgWavePainter(history),
            ),
          ),
          
          Positioned(
            left: 6,
            top: 6,
            child: Text(
              leadName,
              style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

}

