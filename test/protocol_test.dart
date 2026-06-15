import 'package:flutter_test/flutter_test.dart';
import 'package:ble_mac_scanner/features/watch_scanner/services/ble_service.dart';

void main() {
  group('BPW1 BLE Protocol Tests', () {
    late WatchBleService bleService;

    setUp(() {
      bleService = WatchBleService();
    });

    test('Checksum validation test', () {
      final packet = [0xE0, 0x00, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00];
      final sumcheck = bleService.calculateSumcheck(packet);
      expect(sumcheck, 0xE7);
    });

    test('Command packet build test', () {
      final packet = bleService.buildCommandPacket(0x06, 0x04, [0x01]);
      expect(packet[0], 0xE0);
      expect(packet[3], 0xF2); // Correct checksum for length 6 is 0xF2
      expect(packet[4], 0x06);
      expect(packet[6], 0x04);
      expect(packet[9], 0x01);
    });

    test('Heart Rate notification parsing test', () async {
      final timeStampHigh = (13514 >> 8) & 0xFF;
      final timeStampLow = 13514 & 0xFF;
      
      final secondsBytes = [0x00, 0x00, 0x00, 0x00]; 
      final hrValue = 85;

      final keyValue = [
        timeStampHigh,
        timeStampLow,
        0x00, 
        0x01, 
        ...secondsBytes,
        0x01, 
        0x00, 0x00, 
        hrValue
      ];

      final packet = bleService.buildCommandPacket(0x03, 0x00, keyValue);

      List<WatchReading>? parsedReadings;
      bleService.heartRateStream.listen((readings) {
        parsedReadings = readings;
      });

      bleService.parseIncomingNotification(packet);

      // Allow event loop to dispatch the stream event
      await Future.delayed(Duration.zero);

      expect(parsedReadings, isNotNull);
      expect(parsedReadings!.length, 1);
      expect(parsedReadings![0].value, 85);
      expect(parsedReadings![0].timestamp.year, 2026);
      expect(parsedReadings![0].timestamp.month, 6);
      expect(parsedReadings![0].timestamp.day, 10);
    });
  });

  group('Lepod Pro BLE Protocol Tests', () {
    late WatchBleService bleService;

    setUp(() {
      bleService = WatchBleService();
    });

    test('CRC-8 CCITT validation test', () {
      final syncTimeTxData = [0xa5, 0xec, 0x13, 0x00, 0x5e, 0x07, 0x00, 0xea, 0x07, 0x06, 0x0b, 0x0f, 0x22, 0x36];
      final crc1 = bleService.calculateCrc8(syncTimeTxData);
      expect(crc1, 0x8F);

      final batteryTxData = [0xa5, 0x09, 0x06, 0x00, 0x5f, 0x00, 0x00]; // wait, battery tx is a509f6005f0000 (complement of 09 is f6)
      final batteryTxBytes = [0xa5, 0x09, 0xF6, 0x00, 0x5f, 0x00, 0x00];
      final crc2 = bleService.calculateCrc8(batteryTxBytes);
      expect(crc2, 0xC6);
    });

    test('Packet builder validation test', () {
      final packet = bleService.buildLepodPacket(0x09, 0x5F, []);
      expect(packet[0], 0xA5);
      expect(packet[1], 0x09);
      expect(packet[2], 0xF6); // ~0x09
      expect(packet[3], 0x00); // Req
      expect(packet[4], 0x5F); // Seq
      expect(packet[5], 0x00); // Length LSB
      expect(packet[6], 0x00); // Length MSB
      expect(packet[7], 0xC6); // CRC-8
    });

    test('Lepod Decompression logic test', () {
      final decompressor = LepodDecompressor(8);
      final waveBytes = [
        0x00, 0x00, 0x00, 0x00, 0xB2, 0x8E, 0x04, 0x00
      ];
      final List<List<int>> decoded = [];
      for (final b in waveBytes) {
        final f = decompressor.decodeByte(b);
        if (f != null) {
          decoded.add(f);
        }
      }
      expect(decoded.length, 1);
      expect(decoded[0], [0, 0, 0, 0, -78, -114, 4, 0]);
    });
  });
}
