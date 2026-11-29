import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../utils/id_format.dart';
import '../../models/item.dart';
import '../../providers/household_provider.dart';
import '../../services/item_service.dart';
import '../../widgets/qr_code_widget.dart';
import 'package:organizer/l10n/app_localizations.dart';

/// Full-screen camera scanner for QR codes and DataMatrix codes.
///
/// Parses the format "ORG:{type}:{number}" and navigates to the
/// corresponding detail screen within the current household context.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: [
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
    ],
    detectionSpeed: DetectionSpeed.normal,
  );

  final _itemService = ItemService();
  String? _lastScanResult;
  Timer? _resultClearTimer;
  bool _isProcessing = false;

  @override
  void dispose() {
    _resultClearTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final size = MediaQuery.sizeOf(context);
    final scanAreaSize = size.width * 0.7;

    return Scaffold(
      body: Stack(
        children: [
          // Camera preview
          // Camera preview. Only codes inside the frame count; the frame is
          // the same rectangle the overlay cuts out.
          LayoutBuilder(
            builder: (context, constraints) => MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              scanWindow: scanFrame(constraints.biggest, scanAreaSize),
            ),
          ),

          // Dark overlay with scan area cutout
          _ScanOverlay(scanAreaSize: scanAreaSize),

          // Top bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                      iconSize: 28,
                    ),
                    Expanded(
                      child: Text(
                        l.scanCode,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 48), // Balance the close button
                  ],
                ),
              ),
            ),
          ),

          // Bottom controls
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Last scan result
                    if (_lastScanResult != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.qr_code_scanner,
                              color: Colors.greenAccent,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _lastScanResult!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Control buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Torch toggle
                        _ControlButton(
                          icon: Icons.flash_on,
                          label: l.scanTorch,
                          onPressed: () => _controller.toggleTorch(),
                        ),
                        // Camera flip
                        _ControlButton(
                          icon: Icons.cameraswitch,
                          label: l.scanFlip,
                          onPressed: () => _controller.switchCamera(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;
      if (rawValue == null || rawValue.isEmpty) continue;

      _isProcessing = true;
      final parsed = QrCodeData.tryParse(rawValue);
      if (parsed != null) {
        _showResult(parsed.displayLabel);
        _resolveAndNavigate(parsed, externalBarcode: null);
      } else {
        _showResult(rawValue);
        _resolveAndNavigate(null, externalBarcode: rawValue);
      }
      return;
    }
  }

  void _showResult(String result) {
    _resultClearTimer?.cancel();
    setState(() => _lastScanResult = result);
    _resultClearTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _lastScanResult = null);
    });
  }

  Future<void> _navigateTo(String route) async {
    await _controller.stop();
    if (mounted) await context.push(route);
    if (mounted) _controller.start();
  }

  Future<void> _resolveAndNavigate(
    QrCodeData? parsed, {
    required String? externalBarcode,
  }) async {
    final householdProvider =
        Provider.of<HouseholdProvider>(context, listen: false);
    final household = householdProvider.currentHousehold;

    if (household == null) {
      _showError(AppLocalizations.of(context)!.noHouseholdSelectedError);
      _isProcessing = false;
      return;
    }

    // Capture localized strings before any async gap.
    final noItemFoundMsg = AppLocalizations.of(context)!.noItemFoundForCode;
    final entityNotFoundMsg = AppLocalizations.of(context)!.entityNotFound;
    final failedToLookUpMsg = AppLocalizations.of(context)!.failedToLookUpCode;
    final multipleMsg = AppLocalizations.of(context)!.multipleItemsForCode;

    try {
      // External barcode (e.g. EAN on food products)
      if (externalBarcode != null) {
        final items = await _itemService.findAllByExternalBarcode(
          household.id,
          externalBarcode,
        );
        if (items.isEmpty) {
          _showError(noItemFoundMsg);
          return;
        }
        if (items.length == 1) {
          await _navigateTo('/items/${items.first.id}');
          return;
        }
        // Multiple items share this barcode — let user pick
        await _controller.stop();
        if (!mounted) return;
        final picked = await showModalBottomSheet<Item>(
          context: context,
          builder: (ctx) => _ItemPickerSheet(
            title: multipleMsg,
            items: items,
          ),
        );
        if (mounted && picked != null) {
          await context.push('/items/${picked.id}');
        }
        if (mounted) _controller.start();
        return;
      }

      final supabase = Supabase.instance.client;
      final containerNum = parsed!.number.toUpperCase();

      switch (parsed.type) {
        case QrEntityType.cabinet:
          final rows = await supabase
              .from('cabinets')
              .select()
              .eq('household_id', household.id)
              .eq('container_number', containerNum)
              .limit(1);
          if ((rows as List).isNotEmpty) {
            final cabinet = Cabinet.fromJson(rows.first);
            await _navigateTo('/cabinets/${cabinet.id}');
            return;
          }
          break;

        case QrEntityType.box:
          final rows = await supabase
              .from('boxes')
              .select()
              .eq('household_id', household.id)
              .eq('container_number', containerNum)
              .limit(1);
          if ((rows as List).isNotEmpty) {
            final box = ItemBox.fromJson(rows.first);
            await _navigateTo('/boxes/${box.id}');
            return;
          }
          break;

        case QrEntityType.item:
          final rows = await supabase
              .from('items')
              .select()
              .eq('household_id', household.id)
              .eq('item_number', parsed.number)
              .limit(1);
          if ((rows as List).isNotEmpty) {
            final item = Item.fromJson(rows.first);
            await _navigateTo('/items/${item.id}');
            return;
          }
          break;
      }

      _showError(entityNotFoundMsg);
    } catch (e) {
      _showError(failedToLookUpMsg);
    } finally {
      await Future.delayed(const Duration(milliseconds: 500));
      _isProcessing = false;
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// The square in which codes are read, within a camera view of [size].
Rect scanFrame(Size size, double scanAreaSize) => Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2 - 40),
      width: scanAreaSize,
      height: scanAreaSize,
    );

/// Overlay that darkens the screen outside the scan area.
class _ScanOverlay extends StatelessWidget {
  final double scanAreaSize;

  const _ScanOverlay({required this.scanAreaSize});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ScanOverlayPainter(scanAreaSize: scanAreaSize),
      child: const SizedBox.expand(),
    );
  }
}

class _ScanOverlayPainter extends CustomPainter {
  final double scanAreaSize;

  _ScanOverlayPainter({required this.scanAreaSize});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = scanFrame(size, scanAreaSize);

    // Dark overlay
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)),
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12))),
      ),
      Paint()..color = Colors.black54,
    );

    // Border
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Corner accents
    const cornerLength = 24.0;
    const cornerWidth = 4.0;
    final cornerPaint = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = cornerWidth
      ..strokeCap = StrokeCap.round;

    // Top-left
    canvas.drawLine(
      Offset(rect.left + 12, rect.top),
      Offset(rect.left + 12 + cornerLength, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.top + 12),
      Offset(rect.left, rect.top + 12 + cornerLength),
      cornerPaint,
    );

    // Top-right
    canvas.drawLine(
      Offset(rect.right - 12, rect.top),
      Offset(rect.right - 12 - cornerLength, rect.top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.top + 12),
      Offset(rect.right, rect.top + 12 + cornerLength),
      cornerPaint,
    );

    // Bottom-left
    canvas.drawLine(
      Offset(rect.left + 12, rect.bottom),
      Offset(rect.left + 12 + cornerLength, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.bottom - 12),
      Offset(rect.left, rect.bottom - 12 - cornerLength),
      cornerPaint,
    );

    // Bottom-right
    canvas.drawLine(
      Offset(rect.right - 12, rect.bottom),
      Offset(rect.right - 12 - cornerLength, rect.bottom),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.bottom - 12),
      Offset(rect.right, rect.bottom - 12 - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filled(
          onPressed: onPressed,
          icon: Icon(icon),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white24,
            foregroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}

class _ItemPickerSheet extends StatelessWidget {
  final String title;
  final List<Item> items;

  const _ItemPickerSheet({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          ...items.map(
            (item) => ListTile(
              leading: Text(
                toAlphaCode(item.itemNumber),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              title: Text(item.title),
              subtitle: item.description.isNotEmpty ? Text(item.description) : null,
              onTap: () => Navigator.of(context).pop(item),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
