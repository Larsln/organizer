import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:organizer/l10n/app_localizations.dart';

import '../services/brother_print_service.dart';
import '../services/label_renderer.dart';
import '../theme/app_theme.dart';

/// Prints one label on a Brother label printer.
///
/// Shows the label in the chosen format. On "print" it connects to the
/// remembered printer (or searches for one), reads which tape is loaded,
/// draws the label for that tape and prints it.
class BrotherPrintSheet extends StatefulWidget {
  /// Content of the Data Matrix code, e.g. `ORG:B:42`.
  final String data;

  /// The short code printed in plain text next to it.
  final String code;

  /// Printed under the code in the full format.
  final String title;

  /// Items remember their own format and start without the title.
  final bool isItem;

  const BrotherPrintSheet({
    super.key,
    required this.data,
    required this.code,
    required this.title,
    this.isItem = false,
  });

  static Future<void> show(
    BuildContext context, {
    required String data,
    required String code,
    required String title,
    bool isItem = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BrotherPrintSheet(
          data: data, code: code, title: title, isItem: isItem),
    );
  }

  @override
  State<BrotherPrintSheet> createState() => _BrotherPrintSheetState();
}

enum _Phase {
  ready,
  searching,
  picking,
  connecting,
  printing,
  done,
  notFound,
  error
}

class _BrotherPrintSheetState extends State<BrotherPrintSheet> {
  final _service = BrotherPrintService.instance;

  _Phase _phase = _Phase.ready;
  LabelFormat _format = LabelFormat.full;
  List<BrotherPrinter> _printers = const [];
  BrotherPrinter? _printer;
  String? _errorCode;
  int _tapeMm = 0;
  Uint8List? _preview;

  @override
  void initState() {
    super.initState();
    _format = widget.isItem ? LabelFormat.code : LabelFormat.full;
    _restore();
  }

  Future<void> _restore() async {
    final format = await _service.savedFormat(item: widget.isItem);
    final tape = await _service.lastTapeMm();
    if (!mounted) return;
    setState(() {
      if (format != null) _format = format;
      // Until the printer answers, preview on the tape used last time.
      _tapeMm = tape ?? (widget.isItem ? 12 : 24);
    });
    await _renderPreview();
  }

  Future<Uint8List> _render() => LabelRenderer.renderPng(
        data: widget.data,
        code: widget.code,
        title: widget.title,
        tapeMm: _tapeMm,
        format: _format,
      );

  Future<void> _renderPreview() async {
    final png = await _render();
    if (mounted) setState(() => _preview = png);
  }

  void _chooseFormat(LabelFormat format) {
    setState(() => _format = format);
    _renderPreview();
  }

  bool get _busy =>
      _phase == _Phase.searching ||
      _phase == _Phase.connecting ||
      _phase == _Phase.printing ||
      _phase == _Phase.done;

  void _set(_Phase phase, {String? errorCode}) {
    if (!mounted) return;
    setState(() {
      _phase = phase;
      _errorCode = errorCode;
    });
  }

  Future<void> _start() async {
    final saved = await _service.savedPrinter();
    if (saved != null) {
      await _print(saved);
    } else {
      await _search();
    }
  }

  Future<void> _search() async {
    _set(_Phase.searching);
    try {
      _usePrinters(await _service.search());
    } on PlatformException {
      _set(_Phase.error, errorCode: 'connect');
    } on MissingPluginException {
      _set(_Phase.error, errorCode: 'unsupportedModel');
    }
  }

  Future<void> _pair() async {
    try {
      final paired = await _service.pair();
      if (paired.isNotEmpty) {
        _usePrinters(paired);
      } else {
        await _search();
      }
    } on PlatformException {
      _set(_Phase.notFound);
    }
  }

  void _usePrinters(List<BrotherPrinter> found) {
    if (!mounted) return;
    if (found.isEmpty) {
      _set(_Phase.notFound);
    } else if (found.length == 1) {
      _print(found.first);
    } else {
      setState(() {
        _printers = found;
        _phase = _Phase.picking;
      });
    }
  }

  Future<void> _print(BrotherPrinter printer) async {
    if (!mounted) return;
    setState(() {
      _printer = printer;
      _phase = _Phase.connecting;
      _errorCode = null;
    });

    try {
      final status = await _service.status(printer);
      if (status.printerError != null) {
        throw BrotherPrintException(status.printerError!);
      }
      if (!status.isLabelPrinter) {
        throw const BrotherPrintException('unsupportedModel');
      }
      if (!status.tapeKnown) throw const BrotherPrintException('unknownTape');

      _tapeMm = status.tapeMm;
      final png = await _render();
      if (!mounted) return;
      setState(() {
        _preview = png;
        _phase = _Phase.printing;
      });

      await _service.printPng(printer, png);
      await _service.savePrinter(printer);
      await _service.saveFormat(_format, item: widget.isItem);
      await _service.saveTapeMm(status.tapeMm);
      _set(_Phase.done);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (mounted && _phase == _Phase.done) Navigator.of(context).pop();
    } on BrotherPrintException catch (e) {
      _set(_Phase.error, errorCode: e.code);
    } on PlatformException {
      _set(_Phase.error, errorCode: 'print');
    } on MissingPluginException {
      _set(_Phase.error, errorCode: 'unsupportedModel');
    }
  }

  Future<void> _otherPrinter() async {
    await _service.forgetPrinter();
    await _search();
  }

  String _errorText(AppLocalizations l) => switch (_errorCode) {
        'connect' || 'status' => l.brotherErrorConnect(_printer?.name ?? 'Brother'),
        'noTape' => l.brotherErrorNoTape,
        'coverOpen' => l.brotherErrorCoverOpen,
        'busy' => l.brotherErrorBusy,
        'jam' => l.brotherErrorJam,
        'battery' => l.brotherErrorBattery,
        'unknownTape' => l.brotherErrorUnknownTape,
        'unsupportedModel' => l.brotherErrorUnsupported,
        'canceled' => l.brotherErrorCanceled,
        _ => l.brotherErrorGeneric,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.brotherPrintLabel, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            if (_preview != null) ...[
              _LabelPreview(png: _preview!),
              const SizedBox(height: 16),
            ],
            SegmentedButton<LabelFormat>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: LabelFormat.full, label: Text(l.labelFormatFull)),
                ButtonSegment(
                    value: LabelFormat.code, label: Text(l.labelFormatCode)),
                ButtonSegment(
                    value: LabelFormat.mini, label: Text(l.labelFormatMini)),
              ],
              selected: {_format},
              onSelectionChanged:
                  _busy ? null : (s) => _chooseFormat(s.first),
            ),
            if (_phase != _Phase.ready) ...[
              const SizedBox(height: 16),
              _body(l, theme),
            ],
            const SizedBox(height: 20),
            ..._actions(l),
          ],
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l, ThemeData theme) {
    final colors = OrganizerColors.of(context);
    switch (_phase) {
      case _Phase.ready:
        return const SizedBox.shrink();
      case _Phase.searching:
        return _Progress(text: l.brotherSearching);
      case _Phase.connecting:
        return _Progress(text: l.brotherConnecting(_printer?.name ?? 'Brother'));
      case _Phase.printing:
        return _Progress(text: l.brotherPrinting(_tapeMm));
      case _Phase.done:
        return _Message(
          icon: Icons.check_circle,
          color: colors.inPlace,
          text: l.brotherDone,
        );
      case _Phase.notFound:
        return _Message(
          icon: Icons.print_disabled_outlined,
          color: theme.colorScheme.onSurfaceVariant,
          text: l.brotherNoPrinter,
        );
      case _Phase.error:
        return _Message(
          icon: Icons.error_outline,
          color: theme.colorScheme.error,
          text: _errorText(l),
        );
      case _Phase.picking:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.brotherPickPrinter, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            for (final p in _printers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                    p.type == 'wifi' ? Icons.wifi : Icons.bluetooth),
                title: Text(p.name),
                subtitle: p.name == p.address ? null : Text(p.address),
                onTap: () => _print(p),
              ),
          ],
        );
    }
  }

  List<Widget> _actions(AppLocalizations l) {
    switch (_phase) {
      case _Phase.ready:
        return [
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.print),
            label: Text(l.print),
          ),
        ];
      case _Phase.notFound:
        return [
          FilledButton.icon(
            onPressed: _pair,
            icon: const Icon(Icons.bluetooth_searching),
            label: Text(l.brotherPair),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _search, child: Text(l.brotherSearchAgain)),
        ];
      case _Phase.error:
        return [
          if (_printer != null)
            FilledButton(
              onPressed: () => _print(_printer!),
              child: Text(l.retry),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _otherPrinter,
            child: Text(l.brotherOtherPrinter),
          ),
        ];
      case _Phase.picking:
        return [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
        ];
      case _Phase.searching:
      case _Phase.connecting:
      case _Phase.printing:
      case _Phase.done:
        return const [];
    }
  }
}

/// The label as it will come out of the printer: black on white tape.
class _LabelPreview extends StatelessWidget {
  final Uint8List png;

  const _LabelPreview({required this.png});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Image.memory(png, fit: BoxFit.contain, gaplessPlayback: true),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final String text;

  const _Progress({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
        const SizedBox(width: 16),
        Expanded(child: Text(text)),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _Message({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 16),
        Expanded(child: Text(text)),
      ],
    );
  }
}
