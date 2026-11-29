import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'label_renderer.dart';

/// A Brother printer as found by the native search.
class BrotherPrinter {
  /// `bluetooth` (paired, classic), `ble` or `wifi`.
  final String type;

  /// Serial number, BLE name or IP address, depending on [type].
  final String address;
  final String model;
  final String name;

  const BrotherPrinter({
    required this.type,
    required this.address,
    required this.model,
    required this.name,
  });

  factory BrotherPrinter.fromMap(Map<dynamic, dynamic> map) => BrotherPrinter(
        type: map['type'] as String? ?? '',
        address: map['address'] as String? ?? '',
        model: map['model'] as String? ?? '',
        name: map['name'] as String? ?? '',
      );

  Map<String, String> toMap() =>
      {'type': type, 'address': address, 'model': model, 'name': name};
}

/// What the printer reports about itself before printing.
class BrotherStatus {
  final int tapeMm;
  final bool tapeKnown;
  final bool isLabelPrinter;

  /// Error key such as `noTape` or `coverOpen`, null when ready.
  final String? printerError;

  const BrotherStatus({
    required this.tapeMm,
    required this.tapeKnown,
    required this.isLabelPrinter,
    this.printerError,
  });
}

/// A failed printer call. [code] is one of: `connect`, `status`, `noTape`,
/// `coverOpen`, `busy`, `jam`, `battery`, `unknownTape`, `unsupportedModel`,
/// `canceled`, `printer`, `print`, `badArguments`.
class BrotherPrintException implements Exception {
  final String code;
  final String detail;

  const BrotherPrintException(this.code, [this.detail = '']);

  @override
  String toString() => 'BrotherPrintException($code, $detail)';
}

/// Talks to Brother label printers through the native Brother Print SDK.
/// Only available on iOS; see `ios/Runner/BrotherLabelPrinter.swift`.
class BrotherPrintService {
  BrotherPrintService._();
  static final BrotherPrintService instance = BrotherPrintService._();

  static const _channel = MethodChannel('de.larsln.organizer/brother');
  static const _prefsKey = 'brother_printer';

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Printers that are reachable right now: paired Bluetooth printers that
  /// are switched on, plus a BLE scan of [bleSeconds].
  Future<List<BrotherPrinter>> search({double bleSeconds = 4}) async {
    final found = await _channel
        .invokeListMethod<Map>('search', {'bleSeconds': bleSeconds});
    return (found ?? const []).map(BrotherPrinter.fromMap).toList();
  }

  /// Opens the system dialog for pairing a Bluetooth printer.
  Future<List<BrotherPrinter>> pair() async {
    final found = await _channel.invokeListMethod<Map>('pair');
    return (found ?? const []).map(BrotherPrinter.fromMap).toList();
  }

  Future<BrotherStatus> status(BrotherPrinter printer) async {
    final answer = await _call('status', printer.toMap());
    return BrotherStatus(
      tapeMm: answer['tapeMm'] as int? ?? 0,
      tapeKnown: answer['tapeKnown'] as bool? ?? false,
      isLabelPrinter: answer['isLabelPrinter'] as bool? ?? false,
      printerError: answer['printerError'] as String?,
    );
  }

  /// Prints one label bitmap on the tape that is loaded.
  Future<void> printPng(
    BrotherPrinter printer,
    Uint8List png, {
    int copies = 1,
  }) async {
    await _call('print', {...printer.toMap(), 'png': png, 'copies': copies});
  }

  Future<Map<dynamic, dynamic>> _call(
      String method, Map<String, Object> args) async {
    final answer = await _channel.invokeMapMethod<dynamic, dynamic>(method, args);
    if (answer == null || answer['ok'] != true) {
      throw BrotherPrintException(
        answer?['error'] as String? ?? 'print',
        answer?['detail'] as String? ?? '',
      );
    }
    return answer;
  }

  // ── Remembered printer ────────────────────────────────────────────

  Future<BrotherPrinter?> savedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return null;
    try {
      final printer = BrotherPrinter.fromMap(jsonDecode(raw) as Map);
      return printer.address.isEmpty ? null : printer;
    } on FormatException {
      return null;
    }
  }

  Future<void> savePrinter(BrotherPrinter printer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(printer.toMap()));
  }

  /// The label format last printed for containers or for items.
  Future<LabelFormat?> savedFormat({required bool item}) async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_formatKey(item));
    for (final f in LabelFormat.values) {
      if (f.name == name) return f;
    }
    return null;
  }

  Future<void> saveFormat(LabelFormat format, {required bool item}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_formatKey(item), format.name);
  }

  static String _formatKey(bool item) =>
      item ? 'brother_format_item' : 'brother_format_container';

  /// Tape width the printer reported last time, for the preview.
  Future<int?> lastTapeMm() async =>
      (await SharedPreferences.getInstance()).getInt('brother_tape_mm');

  Future<void> saveTapeMm(int mm) async =>
      (await SharedPreferences.getInstance()).setInt('brother_tape_mm', mm);

  Future<void> forgetPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
