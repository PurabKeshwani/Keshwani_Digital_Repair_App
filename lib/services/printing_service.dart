import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_printlink/flutter_printlink.dart';

export 'package:flutter_printlink/flutter_printlink.dart'; // Export for usage in UI

class PrintingService {
  // Singleton
  static final PrintingService _instance = PrintingService._internal();
  factory PrintingService() => _instance;
  PrintingService._internal();

  PrinterDevice? _connectedDevice;
  PrinterDevice? get connectedDevice => _connectedDevice;

  bool _isConnected = false;
  Future<bool> get isConnected => Future.value(
    _isConnected,
  ); // Maintain local state for sync access or check status

  /// Initialize and listen to status updates
  void init() {
    // Listen to status changes
    FlutterThermalPrinter.onStatusChanged.listen((status) {
      _isConnected = status.isConnected;
      debugPrint(
        "Printer Status: isConnected=$_isConnected, error=${status.errors}",
      );
    });

    // Initial check
    checkConnection();
  }

  /// Check actual connection status from native side
  Future<bool> checkConnection() async {
    try {
      final isValid = await FlutterThermalPrinter.isConnectionValid();
      _isConnected = isValid;
      return isValid;
    } catch (e) {
      debugPrint("Check connection error: $e");
      return false;
    }
  }

  /// Enumerate available printers
  /// [type] defaults to bluetooth2 (Classic) as per typical thermal printers
  Future<List<PrinterDevice>> getDevices({
    PrinterConnectionType type = PrinterConnectionType.bluetooth2,
  }) async {
    try {
      final devices = await FlutterThermalPrinter.enumeratePrinters(type);
      return devices;
    } catch (e) {
      debugPrint("Error enumerating devices: $e");
      return [];
    }
  }

  /// Connect to a specific printer
  Future<bool> connect(PrinterDevice device) async {
    try {
      final result = await FlutterThermalPrinter.openPrinter(device);
      if (result) {
        _connectedDevice = device;
        _isConnected = true;
      }
      return result;
    } catch (e) {
      debugPrint("Connection error: $e");
      return false;
    }
  }

  /// Disconnect from the current printer
  Future<void> disconnect() async {
    try {
      await FlutterThermalPrinter.closePrinter();
      _connectedDevice = null;
      _isConnected = false;
    } catch (e) {
      debugPrint("Disconnect error: $e");
    }
  }

  /// Set Label Mode (required before printing labels on some printers)
  Future<void> setLabelMode() async {
    try {
      await FlutterThermalPrinter.setLabelMode();
    } catch (e) {
      debugPrint("Error setting label mode: $e");
    }
  }

  /// Print image bytes
  /// [width] and [height] are optional but recommended for labels
  Future<void> printImage(
    Uint8List imageBytes, {
    int width = 400,
    int height = 200,
  }) async {
    if (!_isConnected) throw Exception("Printer not connected");

    try {
      // Ensure label mode
      await setLabelMode();

      // Delay for mode switch
      await Future.delayed(const Duration(milliseconds: 200));

      await FlutterThermalPrinter.printImage(
        imageBytes,
        width: width,
        height: height,
      );
    } catch (e) {
      debugPrint("Print error: $e");
      rethrow;
    }
  }
}
