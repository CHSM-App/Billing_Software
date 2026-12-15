import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, rootBundle;

import '../services/printer_service.dart';
import '../services/raster_lab.dart' show RasterEncoding;
import '../storage.dart' show getLogoBytes;

/// iOS-only experiment: prints the same long receipt with different Bluetooth
/// send methods and logs the timings, to find which one is actually faster on
/// real printers. The real bill path is not affected.
class IosPrintBenchScreen extends StatefulWidget {
  const IosPrintBenchScreen({super.key});

  @override
  State<IosPrintBenchScreen> createState() => _IosPrintBenchScreenState();
}

class _IosPrintBenchScreenState extends State<IosPrintBenchScreen> {
  IosPrintMethod _method = IosPrintMethod.a;
  bool _raster = true;
  RasterEncoding _encoding = RasterEncoding.compact;
  bool _textItems = false;
  int _paperDots = 576;
  final _burst = TextEditingController(text: '16');
  final _delay = TextEditingController(text: '6');
  final _stripFeed = TextEditingController(text: '24');
  bool _busy = false;
  final List<String> _log = [];

  @override
  void dispose() {
    _burst.dispose();
    _delay.dispose();
    _stripFeed.dispose();
    super.dispose();
  }

  /// The shop logo, or the app logo when none is saved, so the test always
  /// carries an image like a real bill with a logo.
  Future<ui.Image> _logo() async {
    final bytes = await getLogoBytes() ??
        (await rootBundle.load('assets/logo.png')).buffer.asUint8List();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 600);
    return (await codec.getNextFrame()).image;
  }

  Future<void> _print() async {
    setState(() => _busy = true);
    final stripFeed = int.tryParse(_stripFeed.text) ?? 24;
    final image = '${_encoding.label}'
        '${_encoding == RasterEncoding.columns ? ' feed $stripFeed' : ''}'
        '${_textItems ? ' + text items' : ''}';
    var tag = '${_raster ? image : 'text'} ${_paperDots == 576 ? '80' : '58'}mm';
    try {
      final svc = PrinterService.instance;
      final bytes =
          await svc.buildBenchPayload(
          raster: _raster,
          paperDots: _paperDots,
          encoding: _encoding,
          textItems: _textItems,
          stripFeed: stripFeed,
          logo: _raster ? await _logo() : null);
      tag += ' · ${(bytes.length / 1024).toStringAsFixed(1)} KB';
      final line = await svc.iosBenchPrint(_method, bytes,
          burst: int.tryParse(_burst.text) ?? 16,
          delayMs: int.tryParse(_delay.text) ?? 6);
      _log.insert(0, '✅ $line · $tag');
    } catch (e) {
      _log.insert(0, '❌ ${_method.name.toUpperCase()} · $tag · $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('iOS Print Speed Test'),
        actions: [
          IconButton(
            tooltip: 'Copy log',
            icon: const Icon(Icons.copy),
            onPressed: _log.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: _log.join('\n')));
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Log copied')));
                  },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<IosPrintMethod>(
            initialValue: _method,
            decoration: const InputDecoration(labelText: 'Method'),
            items: [
              for (final m in IosPrintMethod.values)
                DropdownMenuItem(value: m, child: Text(m.label)),
            ],
            onChanged: _busy ? null : (m) => setState(() => _method = m!),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Raster (like bills)')),
              ButtonSegment(value: false, label: Text('Text')),
            ],
            selected: {_raster},
            onSelectionChanged: (s) => setState(() => _raster = s.first),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<RasterEncoding>(
            initialValue: _encoding,
            decoration: const InputDecoration(labelText: 'Image encoding'),
            items: [
              for (final e in RasterEncoding.values)
                DropdownMenuItem(value: e, child: Text(e.label)),
            ],
            onChanged: _raster && !_busy
                ? (e) => setState(() => _encoding = e!)
                : null,
          ),
          if (_encoding == RasterEncoding.columns)
            TextField(
              controller: _stripFeed,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Strip feed (raise if lines overlap, lower if gaps)'),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Text item rows'),
            subtitle: const Text('Items in printer font, rest as image'),
            value: _textItems,
            onChanged: _raster ? (v) => setState(() => _textItems = v) : null,
          ),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 384, label: Text('58 mm')),
              ButtonSegment(value: 576, label: Text('80 mm')),
            ],
            selected: {_paperDots},
            onSelectionChanged: (s) => setState(() => _paperDots = s.first),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _burst,
                enabled: _method == IosPrintMethod.d,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Burst (D)'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: _delay,
                enabled: _method == IosPrintMethod.e,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Delay ms (E)'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _print,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.print),
            label: Text(_busy ? 'Printing…' : 'Print test receipt'),
          ),
          const SizedBox(height: 12),
          Text(
            'Run each method 2× (the 2nd run shows reconnect cost). For D/E, '
            '"send" only means queued — also time when the paper stops, and '
            'check the receipt ends with "*** END ***" with no garbled lines.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(height: 32),
          for (final l in _log)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SelectableText(l,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
