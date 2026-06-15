import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'features/bluetooth_scanner/viewmodel/bluetooth_scanner_viewmodel.dart';
import 'features/bluetooth_scanner/view/bluetooth_scanner_view.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => BluetoothScannerViewModel(),
      child: MaterialApp(
        title: 'Aether Link BLE Scanner',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF00FFCC),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        home: const BluetoothScannerView(),
      ),
    );
  }
}
