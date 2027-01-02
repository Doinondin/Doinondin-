import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:gal/gal.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'calculation_screens.dart';

class QrGeneratorScreen extends StatefulWidget {
  const QrGeneratorScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<QrGeneratorScreen> createState() => _QrGeneratorScreenState();
}

class _QrGeneratorScreenState extends State<QrGeneratorScreen> {
  final _text = TextEditingController();
  bool _isSaving = false;
  Color _backgroundColor = Colors.white;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _text.text.trim();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _text,
          onChanged: (_) => setState(() {}),
          minLines: 2,
          maxLines: 5,
          decoration: fieldDecoration(
            tr(
              'Text, URL or other QR content',
              'লেখা, URL বা QR-এর বিষয়বস্তু',
              widget.bengali,
            ),
          ),
        ),
        const SizedBox(height: 20),
        DropdownButtonFormField<Color>(
          initialValue: _backgroundColor,
          decoration: fieldDecoration(
            tr('QR background', 'QR পটভূমি', widget.bengali),
          ),
          items: const [
            DropdownMenuItem(value: Color(0xFFFFFFFF), child: Text('White')),
            DropdownMenuItem(value: Color(0xFFE8F5F2), child: Text('Mint')),
            DropdownMenuItem(
              value: Color(0xFFE3F2FD),
              child: Text('Light blue'),
            ),
          ],
          onChanged: (value) =>
              setState(() => _backgroundColor = value ?? Colors.white),
        ),
        const SizedBox(height: 12),
        if (value.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: QrImageView(
                  data: value,
                  version: QrVersions.auto,
                  size: 232,
                  backgroundColor: _backgroundColor,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
            ),
          )
        else
          Card(
            child: SizedBox(
              height: 190,
              child: Center(
                child: Text(
                  tr(
                    'Enter content to preview your QR code',
                    'QR কোড দেখতে বিষয়বস্তু লিখুন',
                    widget.bengali,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: value.isEmpty || _isSaving ? null : _saveImage,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded),
                label: Text(tr('Save image', 'ছবি সংরক্ষণ', widget.bengali)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: value.isEmpty || _isSaving ? null : _shareImage,
                icon: const Icon(Icons.share_rounded),
                label: Text(tr('Share', 'শেয়ার', widget.bengali)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<Uint8List> _renderImage() async {
    final painter = QrPainter(
      data: _text.text.trim(),
      version: QrVersions.auto,
      gapless: false,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Color(0xFF000000),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF000000),
      ),
    );
    const size = 1024;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawColor(_backgroundColor, ui.BlendMode.src);
    painter.paint(canvas, const Size.square(1024));
    final image = await recorder.endRecording().toImage(size, size);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not render QR image');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  Future<File> _writeImage() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}/doinondin-qr-${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(await _renderImage(), flush: true);
    return file;
  }

  Future<void> _saveImage() async {
    setState(() => _isSaving = true);
    try {
      final file = await _writeImage();
      await Gal.putImage(file.path, album: 'Doinondin');
      if (mounted) {
        showToolMessage(
          context,
          tr('Saved to Gallery', 'গ্যালারিতে সংরক্ষিত হয়েছে', widget.bengali),
        );
      }
    } catch (error) {
      if (mounted) {
        showToolMessage(
          context,
          '${tr('Could not save QR image', 'QR ছবি সংরক্ষণ করা যায়নি', widget.bengali)}: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareImage() async {
    setState(() => _isSaving = true);
    try {
      final file = await _writeImage();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          subject: 'Doinondin QR code',
        ),
      );
    } catch (error) {
      if (mounted) {
        showToolMessage(
          context,
          '${tr('Could not share QR image', 'QR ছবি শেয়ার করা যায়নি', widget.bengali)}: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  String? _result;
  bool _handlingDetection = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(_result ?? '');
    final safeUrl =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    return Column(
      children: [
        Expanded(
          flex: 5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.no_photography_outlined, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            '${tr('Camera unavailable or permission denied.', 'ক্যামেরা ব্যবহার করা যাচ্ছে না বা অনুমতি দেওয়া হয়নি।', widget.bengali)}\n${error.errorCode.name}',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  placeholderBuilder: (_) =>
                      const Center(child: CircularProgressIndicator()),
                  overlayBuilder: (context, constraints) => Center(
                    child: Container(
                      width: constraints.maxWidth * 0.72,
                      height: constraints.maxWidth * 0.72,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: tr(
                      'Switch camera',
                      'ক্যামেরা বদলান',
                      widget.bengali,
                    ),
                    onPressed: () => _controller.switchCamera(),
                    icon: const Icon(Icons.cameraswitch_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: _result == null
                ? Center(
                    child: Text(
                      tr(
                        'Point your camera at a QR code',
                        'QR কোডের দিকে ক্যামেরা ধরুন',
                        widget.bengali,
                      ),
                    ),
                  )
                : ListView(
                    children: [
                      Text(
                        tr('Scanned result', 'স্ক্যানের ফলাফল', widget.bengali),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SelectableText(_result!),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => copyToClipboard(
                              context,
                              _result!,
                              widget.bengali,
                            ),
                            icon: const Icon(Icons.copy_rounded),
                            label: Text(tr('Copy', 'কপি', widget.bengali)),
                          ),
                          if (safeUrl)
                            FilledButton.icon(
                              onPressed: () => _openUrl(uri),
                              icon: const Icon(Icons.open_in_new_rounded),
                              label: Text(
                                tr('Open link', 'লিংক খুলুন', widget.bengali),
                              ),
                            ),
                          OutlinedButton.icon(
                            onPressed: _scanAnother,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(
                              tr(
                                'Scan another',
                                'আবার স্ক্যান',
                                widget.bengali,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handlingDetection) return;
    final values = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .whereType<String>();
    if (values.isEmpty || values.first.isEmpty) return;
    _handlingDetection = true;
    setState(() => _result = values.first);
    unawaited(_controller.stop());
  }

  Future<void> _scanAnother() async {
    setState(() {
      _result = null;
      _handlingDetection = false;
    });
    try {
      await _controller.start();
    } catch (error) {
      if (mounted) {
        showToolMessage(
          context,
          '${tr('Could not start camera', 'ক্যামেরা চালু করা যায়নি', widget.bengali)}: $error',
        );
      }
    }
  }

  Future<void> _openUrl(Uri? uri) async {
    if (uri == null) return;
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        showToolMessage(
          context,
          tr(
            'No app could open this link',
            'এই লিংক খোলার অ্যাপ পাওয়া যায়নি',
            widget.bengali,
          ),
        );
      }
    } catch (error) {
      if (mounted) showToolMessage(context, 'Could not open link: $error');
    }
  }
}
