import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class PrinterException implements Exception {
  const PrinterException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PrinterService {
  static final PrinterService _instance = PrinterService._internal();
  factory PrinterService() => _instance;
  PrinterService._internal();

  String? _connectedDeviceName;
  String? _connectedDeviceAddress;

  String? get connectedDeviceName => _connectedDeviceName;

  Future<bool> get isConnected async {
    if (kIsWeb) return false;
    return PrintBluetoothThermal.connectionStatus;
  }

  Future<List<BluetoothInfo>> getAvailablePrinters() async {
    if (kIsWeb) {
      throw const PrinterException('Printer Bluetooth tidak didukung di web.');
    }

    if (Platform.isAndroid) {
      if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) {
        throw const PrinterException(
          'Izin Bluetooth ditolak. Aktifkan izin Bluetooth untuk aplikasi ini.',
        );
      }
    } else if (Platform.isIOS) {
      // Scanning prompts iOS to request Bluetooth access when it is not granted.
      final devices = await PrintBluetoothThermal.pairedBluetooths;
      if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) {
        throw const PrinterException(
          'Izin Bluetooth ditolak. Aktifkan akses Bluetooth di Pengaturan iPhone.',
        );
      }
      if (!await PrintBluetoothThermal.bluetoothEnabled) {
        throw const PrinterException(
          'Bluetooth tidak aktif. Aktifkan Bluetooth lalu coba lagi.',
        );
      }
      if (devices.isEmpty) {
        throw const PrinterException(
          'Printer Bluetooth LE tidak terdeteksi. Pastikan printer menyala dan mendukung iOS.',
        );
      }
      return devices;
    } else if (!Platform.isMacOS && !Platform.isWindows) {
      throw const PrinterException('Platform ini tidak mendukung printer Bluetooth.');
    }

    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw const PrinterException(
        'Bluetooth tidak aktif. Aktifkan Bluetooth lalu coba lagi.',
      );
    }

    final devices = await PrintBluetoothThermal.pairedBluetooths;
    if (devices.isEmpty) {
      throw const PrinterException(
        'Printer tidak ditemukan. Pair printer di pengaturan Bluetooth, lalu coba lagi.',
      );
    }
    return devices;
  }

  Future<void> connectPrinter(BluetoothInfo device) async {
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw const PrinterException(
        'Bluetooth tidak aktif. Aktifkan Bluetooth lalu coba lagi.',
      );
    }

    if (!Platform.isIOS &&
        !Platform.isMacOS &&
        !Platform.isWindows &&
        !await PrintBluetoothThermal.isPermissionBluetoothGranted) {
      throw const PrinterException(
        'Izin Bluetooth ditolak. Aktifkan izin Bluetooth untuk aplikasi ini.',
      );
    }

    if (await PrintBluetoothThermal.connectionStatus &&
        _connectedDeviceAddress == device.macAdress) {
      _connectedDeviceName = device.name;
      return;
    }

    if (await PrintBluetoothThermal.connectionStatus) {
      await PrintBluetoothThermal.disconnect;
    }

    final connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: device.macAdress,
    );
    if (!connected || !await PrintBluetoothThermal.connectionStatus) {
      _connectedDeviceName = null;
      _connectedDeviceAddress = null;
      throw PrinterException('Tidak dapat terhubung ke printer "${device.name}".');
    }

    _connectedDeviceName = device.name;
    _connectedDeviceAddress = device.macAdress;
  }

  Future<void> disconnectPrinter() async {
    if (await PrintBluetoothThermal.connectionStatus &&
        !await PrintBluetoothThermal.disconnect) {
      throw const PrinterException('Gagal memutus koneksi printer Bluetooth.');
    }
    _connectedDeviceName = null;
    _connectedDeviceAddress = null;
  }

  Future<void> printReceipt({
    required String plainText58mm,
    String? escPosHex,
  }) async {
    if (!await PrintBluetoothThermal.connectionStatus) {
      _connectedDeviceName = null;
      _connectedDeviceAddress = null;
      throw const PrinterException(
        'Printer belum terhubung. Hubungkan printer sebelum mencetak.',
      );
    }

    List<int> bytes = [];
    bytes.addAll([27, 64]);

    if (escPosHex != null && escPosHex.trim().isNotEmpty) {
      bytes.addAll(hexToBytes(escPosHex));
    } else {
      final sanitized = plainText58mm
          .replaceAll('–', '-')
          .replaceAll('—', '-')
          .replaceAll('“', '"')
          .replaceAll('”', '"')
          .replaceAll('‘', "'")
          .replaceAll('’', "'");
      bytes.addAll(utf8.encode(sanitized));
    }

    if (bytes.isEmpty) {
      throw const PrinterException('Data struk kosong, tidak ada yang dicetak.');
    }

    // Send in chunks (e.g. 128 bytes per chunk) to prevent Bluetooth buffer overflow on thermal printers
    const chunkSize = 128;
    bool success = true;

    for (var i = 0; i < bytes.length; i += chunkSize) {
      final end = (i + chunkSize < bytes.length) ? i + chunkSize : bytes.length;
      final chunk = bytes.sublist(i, end);

      final sent = await PrintBluetoothThermal.writeBytes(chunk);
      if (!sent) {
        success = false;
        break;
      }
      await Future.delayed(const Duration(milliseconds: 25));
    }

    if (!success) {
      throw const PrinterException(
        'Printer menolak data struk. Pastikan kertas terpasang, penutup printer tertutup rapat, dan printer menyala.',
      );
    }
  }

  List<int> hexToBytes(String hex) {
    final normalized = hex.replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty ||
        normalized.length.isOdd ||
        !RegExp(r'^[0-9a-fA-F]+$').hasMatch(normalized)) {
      throw const PrinterException('Data ESC/POS tidak valid.');
    }

    return [
      for (var i = 0; i < normalized.length; i += 2)
        int.parse(normalized.substring(i, i + 2), radix: 16),
    ];
  }

  Future<void> copyReceiptToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }
}
