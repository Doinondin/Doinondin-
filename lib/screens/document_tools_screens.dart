import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' hide PdfDocument, PdfPage;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../pdf_page_selection.dart';

String tr(bool bengali, String english, String bangla) =>
    bengali ? bangla : english;

Future<Directory> _outputDirectory() async {
  if (Platform.isAndroid) {
    final external = await getExternalStorageDirectory();
    if (external != null) return external;
  }
  return getApplicationDocumentsDirectory();
}

Future<void> _saveBytes(
  BuildContext context,
  List<int> bytes,
  String fileName,
  String successLabel,
) async {
  try {
    final output = await _outputDirectory();
    final file = File('${output.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$successLabel: ${file.path}')));
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('File error: $error')));
  }
}

Future<void> _shareGeneratedBytes(
  List<int> bytes,
  String fileName,
  String mimeType,
) async {
  final output = await _outputDirectory();
  final file = File('${output.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      text: 'Shared from Doinondin',
      files: [XFile(file.path, mimeType: mimeType)],
    ),
  );
}

class DocumentScannerScreen extends StatefulWidget {
  const DocumentScannerScreen({required this.bengali, super.key});

  final bool bengali;

  @override
  State<DocumentScannerScreen> createState() => _DocumentScannerScreenState();
}

class _DocumentScannerScreenState extends State<DocumentScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<img.Image> _pages = [];
  img.Image? _current;
  String _filter = 'Original';
  double _left = 0.0;
  double _top = 0.0;
  double _right = 0.0;
  double _bottom = 0.0;
  double _brightness = 1.0;
  double _contrast = 1.0;
  bool _processing = false;
  List<int>? _lastPdfBytes;

  Future<void> _pick({required bool camera}) async {
    try {
      final picked = camera
          ? await _picker.pickImage(
              source: ImageSource.camera,
              imageQuality: 100,
              maxWidth: 3000,
              maxHeight: 3000,
            )
          : await _picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 100,
              maxWidth: 3000,
              maxHeight: 3000,
            );
      if (picked == null) return;
      setState(() => _processing = true);
      final decoded = img.decodeImage(await picked.readAsBytes());
      if (decoded == null) throw const FormatException('Invalid image file');
      final correction = _detectAndCorrectDocument(decoded);
      if (!mounted) return;
      setState(() {
        _current = correction;
        _left = _top = _right = _bottom = 0;
        _processing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              widget.bengali,
              'Could not scan image: $error',
              'ছবি স্ক্যান করা যায়নি: $error',
            ),
          ),
        ),
      );
    }
  }

  img.Image _detectAndCorrectDocument(img.Image source) {
    var work = source;
    if (work.width > 900 || work.height > 900) {
      work = img.copyResize(
        work,
        width: work.width > work.height ? 900 : null,
        height: work.height >= work.width ? 900 : null,
      );
    }
    final corners = _detectCorners(work);
    final width = math
        .max(
          (corners[1].distanceTo(corners[0])).round(),
          (corners[2].distanceTo(corners[3])).round(),
        )
        .clamp(100, 3000);
    final height = math
        .max(
          (corners[3].distanceTo(corners[0])).round(),
          (corners[2].distanceTo(corners[1])).round(),
        )
        .clamp(100, 3000);
    return _perspectiveTransform(source, corners, width, height);
  }

  List<_Point> _detectCorners(img.Image image) {
    final gray = img.grayscale(img.copyResize(image, width: image.width));
    final sobel = List<double>.filled(image.width * image.height, 0);
    double maxValue = 0;
    for (var y = 1; y < image.height - 1; y++) {
      for (var x = 1; x < image.width - 1; x++) {
        final i = y * image.width + x;
        final gx =
            gray.getPixel(x + 1, y).luminance -
            gray.getPixel(x - 1, y).luminance;
        final gy =
            gray.getPixel(x, y + 1).luminance -
            gray.getPixel(x, y - 1).luminance;
        final value = math.sqrt(gx * gx + gy * gy);
        sobel[i] = value;
        if (value > maxValue) maxValue = value;
      }
    }
    final threshold = maxValue * 0.18;
    double sideEdge(bool left) {
      final start = left ? 1 : image.width ~/ 2;
      final end = left ? image.width ~/ 2 : image.width - 2;
      var bestX = left ? image.width * 0.05 : image.width * 0.95;
      var best = 0.0;
      for (var x = start; x < end; x++) {
        var sum = 0.0;
        for (var y = image.height ~/ 8; y < image.height * 7 ~/ 8; y++) {
          final v = sobel[y * image.width + x];
          if (v > threshold) sum += v;
        }
        if (sum > best) {
          best = sum;
          bestX = x.toDouble();
        }
      }
      return bestX;
    }

    double topBottomEdge(bool top) {
      final start = top ? 1 : image.height ~/ 2;
      final end = top ? image.height ~/ 2 : image.height - 2;
      var bestY = top ? image.height * 0.05 : image.height * 0.95;
      var best = 0.0;
      for (var y = start; y < end; y++) {
        var sum = 0.0;
        for (var x = image.width ~/ 8; x < image.width * 7 ~/ 8; x++) {
          final v = sobel[y * image.width + x];
          if (v > threshold) sum += v;
        }
        if (sum > best) {
          best = sum;
          bestY = y.toDouble();
        }
      }
      return bestY;
    }

    final left = sideEdge(true) / image.width;
    final right = sideEdge(false) / image.width;
    final top = topBottomEdge(true) / image.height;
    final bottom = topBottomEdge(false) / image.height;
    if (right - left < 0.25 || bottom - top < 0.25) {
      return const [
        _Point(0.05, 0.05),
        _Point(0.95, 0.05),
        _Point(0.95, 0.95),
        _Point(0.05, 0.95),
      ];
    }
    return [
      _Point(left, top),
      _Point(right, top),
      _Point(right, bottom),
      _Point(left, bottom),
    ];
  }

  img.Image _perspectiveTransform(
    img.Image source,
    List<_Point> corners,
    int outputWidth,
    int outputHeight,
  ) {
    final dst = [
      _Point(0, 0),
      _Point(outputWidth - 1.0, 0),
      _Point(outputWidth - 1.0, outputHeight - 1.0),
      _Point(0, outputHeight - 1.0),
    ];
    final srcCorners = corners
        .map((point) => _Point(point.x * source.width, point.y * source.height))
        .toList();
    final h = _solveHomography(dst, srcCorners);
    final output = img.Image(width: outputWidth, height: outputHeight);
    for (var y = 0; y < outputHeight; y++) {
      for (var x = 0; x < outputWidth; x++) {
        final denominator = h[6] * x + h[7] * y + 1;
        final sx = (h[0] * x + h[1] * y + h[2]) / denominator;
        final sy = (h[3] * x + h[4] * y + h[5]) / denominator;
        final ix = sx.round().clamp(0, source.width - 1);
        final iy = sy.round().clamp(0, source.height - 1);
        output.setPixel(x, y, source.getPixel(ix, iy));
      }
    }
    return output;
  }

  List<double> _solveHomography(List<_Point> dst, List<_Point> src) {
    final matrix = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final x = dst[i].x;
      final y = dst[i].y;
      final u = src[i].x;
      final v = src[i].y;
      matrix[i * 2] = [x, y, 1, 0, 0, 0, -u * x, -u * y, u];
      matrix[i * 2 + 1] = [0, 0, 0, x, y, 1, -v * x, -v * y, v];
    }
    for (var col = 0; col < 8; col++) {
      var pivot = col;
      for (var row = col + 1; row < 8; row++) {
        if (matrix[row][col].abs() > matrix[pivot][col].abs()) pivot = row;
      }
      final temp = matrix[col];
      matrix[col] = matrix[pivot];
      matrix[pivot] = temp;
      var divisor = matrix[col][col];
      if (divisor.abs() < 1e-9) divisor = 1e-9;
      for (var j = col; j < 9; j++) {
        matrix[col][j] /= divisor;
      }
      for (var row = 0; row < 8; row++) {
        if (row == col) continue;
        final factor = matrix[row][col];
        for (var j = col; j < 9; j++) {
          matrix[row][j] -= factor * matrix[col][j];
        }
      }
    }
    return List.generate(8, (index) => matrix[index][8]);
  }

  img.Image _manualCrop(img.Image source) {
    final x = (_left * source.width).round();
    final y = (_top * source.height).round();
    final right = (source.width * (1 - _right)).round();
    final bottom = (source.height * (1 - _bottom)).round();
    final width = math.max(1, right - x);
    final height = math.max(1, bottom - y);
    return img.copyCrop(source, x: x, y: y, width: width, height: height);
  }

  img.Image _applyFilter(img.Image source) {
    final clone = img.Image.from(source);
    img.adjustColor(clone, brightness: _brightness, contrast: _contrast);
    switch (_filter) {
      case 'Black & White':
        img.grayscale(clone);
        for (final pixel in clone) {
          final value = pixel.luminance < 128 ? 0 : 255;
          pixel.r = value;
          pixel.g = value;
          pixel.b = value;
        }
      case 'Grayscale':
        img.grayscale(clone);
      case 'Auto Enhance':
        img.adjustColor(
          clone,
          contrast: 1.35,
          brightness: 1.08,
          saturation: 1.05,
        );
      case 'Document':
        img.grayscale(clone);
        img.adjustColor(clone, contrast: 1.5, brightness: 1.04);
    }
    return clone;
  }

  void _addPage() {
    if (_current == null) return;
    final page = _applyFilter(_manualCrop(_current!));
    setState(() => _pages.add(page));
  }

  Future<void> _exportPdf() async {
    if (_pages.isEmpty) {
      if (_current != null) _addPage();
      await Future<void>.delayed(Duration.zero);
    }
    if (_pages.isEmpty) return;
    final document = pw.Document();
    for (final page in _pages) {
      final jpg = img.encodeJpg(page, quality: 95);
      final image = pw.MemoryImage(Uint8List.fromList(jpg));
      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(18),
          build: (context) =>
              pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
        ),
      );
    }
    final pdfBytes = await document.save();
    if (!mounted) return;
    _lastPdfBytes = pdfBytes;
    await _saveBytes(
      context,
      pdfBytes,
      'doinondin_scan_${DateTime.now().millisecondsSinceEpoch}.pdf',
      tr(widget.bengali, 'PDF saved', 'PDF সংরক্ষিত'),
    );
  }

  Future<void> _sharePdf() async {
    if (_lastPdfBytes == null) return;
    await _shareGeneratedBytes(
      _lastPdfBytes!,
      'doinondin_scan_${DateTime.now().millisecondsSinceEpoch}.pdf',
      'application/pdf',
    );
  }

  Future<void> _exportJpg(img.Image page) async {
    final bytes = img.encodeJpg(_applyFilter(page), quality: 96);
    await _saveBytes(
      context,
      bytes,
      'doinondin_page_${DateTime.now().millisecondsSinceEpoch}.jpg',
      tr(widget.bengali, 'JPG saved', 'JPG সংরক্ষিত'),
    );
  }

  Future<void> _shareJpg(img.Image page) async {
    await _shareGeneratedBytes(
      img.encodeJpg(_applyFilter(page), quality: 96),
      'doinondin_page_${DateTime.now().millisecondsSinceEpoch}.jpg',
      'image/jpeg',
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = _current == null
        ? null
        : _applyFilter(_manualCrop(_current!));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: _processing ? null : () => _pick(camera: true),
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(tr(widget.bengali, 'Camera', 'ক্যামেরা')),
            ),
            OutlinedButton.icon(
              onPressed: _processing ? null : () => _pick(camera: false),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(tr(widget.bengali, 'Gallery', 'গ্যালারি')),
            ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(
                      title: Text(
                        tr(widget.bengali, 'Photo Editor', 'ফটো এডিটর'),
                      ),
                    ),
                    body: SafeArea(
                      child: PhotoEditorScreen(bengali: widget.bengali),
                    ),
                  ),
                ),
              ),
              icon: const Icon(Icons.auto_fix_high_rounded),
              label: Text(tr(widget.bengali, 'Photo Editor', 'ফটো এডিটর')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_processing) const Center(child: CircularProgressIndicator()),
        if (preview != null)
          Card(
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: preview.width / preview.height,
              child: Image.memory(
                Uint8List.fromList(img.encodeJpg(preview, quality: 90)),
                fit: BoxFit.contain,
              ),
            ),
          ),
        if (preview != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr(
                widget.bengali,
                'Automatic edge detection estimates a rectangular crop. It does not reliably detect skewed corners; the crop sliders adjust the full sides, not individual corners.',
                'স্বয়ংক্রিয় প্রান্ত শনাক্তকরণ আয়তাকার ক্রপ অনুমান করে। এটি হেলানো কোণা নির্ভরযোগ্যভাবে শনাক্ত করে না; ক্রপ স্লাইডার পুরো পাশ সামলায়, আলাদা কোণা নয়।',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (_current != null) ...[
          const SizedBox(height: 12),
          Text(tr(widget.bengali, 'Filter', 'ফিল্টার')),
          DropdownButtonFormField<String>(
            initialValue: _filter,
            items:
                const [
                      'Original',
                      'Auto Enhance',
                      'Document',
                      'Grayscale',
                      'Black & White',
                    ]
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
            onChanged: (value) => setState(() => _filter = value ?? 'Original'),
          ),
          Text(tr(widget.bengali, 'Brightness', 'উজ্জ্বলতা')),
          Slider(
            value: _brightness,
            min: 0.7,
            max: 1.3,
            onChanged: (value) => setState(() => _brightness = value),
          ),
          Text(tr(widget.bengali, 'Contrast', 'কনট্রাস্ট')),
          Slider(
            value: _contrast,
            min: 0.7,
            max: 1.5,
            onChanged: (value) => setState(() => _contrast = value),
          ),
          _cropSlider('Left', _left, (value) => setState(() => _left = value)),
          _cropSlider('Top', _top, (value) => setState(() => _top = value)),
          _cropSlider(
            'Right',
            _right,
            (value) => setState(() => _right = value),
          ),
          _cropSlider(
            'Bottom',
            _bottom,
            (value) => setState(() => _bottom = value),
          ),
          Row(
            children: [
              IconButton(
                tooltip: tr(widget.bengali, 'Rotate', 'ঘোরান'),
                onPressed: () => setState(
                  () => _current = img.copyRotate(_current!, angle: 90),
                ),
                icon: const Icon(Icons.rotate_right_rounded),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _addPage,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(tr(widget.bengali, 'Add page', 'পৃষ্ঠা যোগ')),
              ),
            ],
          ),
        ],
        if (_pages.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            tr(widget.bengali, 'Scanned pages', 'স্ক্যান করা পৃষ্ঠা'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _pages.length,
            onReorderItem: (oldIndex, newIndex) {
              setState(() {
                final page = _pages.removeAt(oldIndex);
                _pages.insert(newIndex, page);
              });
            },
            itemBuilder: (context, index) {
              final page = _pages[index];
              return Card(
                key: ValueKey(index),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Image.memory(
                    Uint8List.fromList(img.encodeJpg(page, quality: 45)),
                    width: 44,
                    height: 58,
                    fit: BoxFit.cover,
                  ),
                  title: Text(
                    '${tr(widget.bengali, 'Page', 'পৃষ্ঠা')} ${index + 1}',
                  ),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: tr(
                          widget.bengali,
                          'Export JPG',
                          'JPG রপ্তানি',
                        ),
                        onPressed: () => _exportJpg(page),
                        icon: const Icon(Icons.image_outlined),
                      ),
                      IconButton(
                        tooltip: tr(widget.bengali, 'Share JPG', 'JPG শেয়ার'),
                        onPressed: () => _shareJpg(page),
                        icon: const Icon(Icons.share_outlined),
                      ),
                      IconButton(
                        tooltip: tr(widget.bengali, 'Delete', 'মুছুন'),
                        onPressed: () => setState(() => _pages.removeAt(index)),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _exportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text(tr(widget.bengali, 'Export PDF', 'PDF রপ্তানি')),
          ),
          if (_lastPdfBytes != null)
            OutlinedButton.icon(
              onPressed: _sharePdf,
              icon: const Icon(Icons.share_outlined),
              label: Text(tr(widget.bengali, 'Share PDF', 'PDF শেয়ার')),
            ),
        ],
      ],
    );
  }

  Widget _cropSlider(String label, double value, ValueChanged<double> changed) {
    return Row(
      children: [
        SizedBox(width: 58, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(0, 0.35),
            max: 0.35,
            onChanged: changed,
          ),
        ),
      ],
    );
  }
}

class PhotoEditorScreen extends StatefulWidget {
  const PhotoEditorScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  final ImagePicker _picker = ImagePicker();
  img.Image? _source;
  img.Image? _preview;
  final List<img.Image> _undo = [];
  final List<img.Image> _redo = [];
  String _filter = 'Original';
  double _brightness = 1;
  double _contrast = 1;
  bool _processing = false;

  Future<void> _pick(bool camera) async {
    try {
      final picked = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 100,
        maxWidth: 4000,
        maxHeight: 4000,
      );
      if (picked == null) return;
      setState(() => _processing = true);
      final decoded = img.decodeImage(await picked.readAsBytes());
      if (decoded == null) throw const FormatException('Invalid image file');
      setState(() {
        _source = decoded;
        _preview = img.Image.from(decoded);
        _undo.clear();
        _redo.clear();
        _processing = false;
        _updatePreview();
      });
    } catch (error) {
      if (mounted) setState(() => _processing = false);
      _showError(error);
    }
  }

  void _remember() {
    if (_preview != null) _undo.add(img.Image.from(_preview!));
    _redo.clear();
  }

  void _updatePreview() {
    if (_source == null) return;
    var result = img.Image.from(_source!);
    img.adjustColor(
      result,
      brightness: _brightness,
      contrast: _contrast,
      saturation: _filter == 'Vintage' ? 0.75 : 1,
    );
    if (_filter == 'Grayscale' || _filter == 'Black & White') {
      img.grayscale(result);
    }
    if (_filter == 'Black & White') {
      for (final pixel in result) {
        final value = pixel.luminance < 128 ? 0 : 255;
        pixel.r = value;
        pixel.g = value;
        pixel.b = value;
      }
    }
    setState(() => _preview = result);
  }

  void _rotate() {
    if (_preview == null) return;
    _remember();
    setState(() {
      _source = img.copyRotate(_preview!, angle: 90);
      _preview = img.Image.from(_source!);
    });
  }

  void _cropSquare() {
    if (_preview == null) return;
    _remember();
    final size = math.min(_preview!.width, _preview!.height);
    final x = (_preview!.width - size) ~/ 2;
    final y = (_preview!.height - size) ~/ 2;
    setState(() {
      _source = img.copyCrop(_preview!, x: x, y: y, width: size, height: size);
      _preview = img.Image.from(_source!);
    });
  }

  void _replaceBorderBackground() {
    if (_preview == null) return;
    _remember();
    final result = img.Image.from(_preview!);
    final base = result.getPixel(0, 0);
    final visited = Uint8List(result.width * result.height);
    final queue = <(int, int)>[(0, 0)];
    while (queue.isNotEmpty) {
      final (x, y) = queue.removeLast();
      if (x < 0 || y < 0 || x >= result.width || y >= result.height) continue;
      final index = y * result.width + x;
      if (visited[index] == 1) continue;
      visited[index] = 1;
      final pixel = result.getPixel(x, y);
      final difference =
          (pixel.r - base.r).abs() +
          (pixel.g - base.g).abs() +
          (pixel.b - base.b).abs();
      if (difference > 75) continue;
      pixel.r = 255;
      pixel.g = 255;
      pixel.b = 255;
      queue
        ..add((x + 1, y))
        ..add((x - 1, y))
        ..add((x, y + 1))
        ..add((x, y - 1));
    }
    setState(() {
      _source = result;
      _preview = img.Image.from(result);
    });
  }

  void _undoAction() {
    if (_undo.isEmpty || _preview == null) return;
    _redo.add(img.Image.from(_preview!));
    final previous = _undo.removeLast();
    setState(() {
      _source = img.Image.from(previous);
      _preview = img.Image.from(previous);
    });
  }

  void _redoAction() {
    if (_redo.isEmpty || _preview == null) return;
    _undo.add(img.Image.from(_preview!));
    final next = _redo.removeLast();
    setState(() {
      _source = img.Image.from(next);
      _preview = img.Image.from(next);
    });
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(widget.bengali, 'Error: $error', 'ত্রুটি: $error')),
      ),
    );
  }

  Future<void> _export() async {
    if (_preview == null) return;
    await _saveBytes(
      context,
      img.encodeJpg(_preview!, quality: 96),
      'doinondin_edited_${DateTime.now().millisecondsSinceEpoch}.jpg',
      tr(widget.bengali, 'Edited photo saved', 'এডিট করা ফটো সংরক্ষিত'),
    );
  }

  Future<void> _share() async {
    if (_preview == null) return;
    await _shareGeneratedBytes(
      img.encodeJpg(_preview!, quality: 96),
      'doinondin_edited_${DateTime.now().millisecondsSinceEpoch}.jpg',
      'image/jpeg',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _processing ? null : () => _pick(true),
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(tr(widget.bengali, 'Camera', 'ক্যামেরা')),
            ),
            OutlinedButton.icon(
              onPressed: _processing ? null : () => _pick(false),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(tr(widget.bengali, 'Gallery', 'গ্যালারি')),
            ),
            IconButton(
              tooltip: tr(widget.bengali, 'Undo', 'পূর্বাবস্থা'),
              onPressed: _undoAction,
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: tr(widget.bengali, 'Redo', 'পুনরায় করুন'),
              onPressed: _redoAction,
              icon: const Icon(Icons.redo_rounded),
            ),
          ],
        ),
        if (_processing) const LinearProgressIndicator(),
        if (_preview != null) ...[
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: _preview!.width / _preview!.height,
              child: Image.memory(
                Uint8List.fromList(img.encodeJpg(_preview!, quality: 90)),
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _filter,
            decoration: InputDecoration(
              labelText: tr(widget.bengali, 'Filter', 'ফিল্টার'),
            ),
            items: const ['Original', 'Grayscale', 'Black & White', 'Vintage']
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) {
              _remember();
              setState(() => _filter = value ?? 'Original');
              _updatePreview();
            },
          ),
          Text(tr(widget.bengali, 'Brightness', 'উজ্জ্বলতা')),
          Slider(
            value: _brightness,
            min: 0.7,
            max: 1.3,
            onChanged: (value) => setState(() {
              _brightness = value;
              _updatePreview();
            }),
          ),
          Text(tr(widget.bengali, 'Contrast', 'কনট্রাস্ট')),
          Slider(
            value: _contrast,
            min: 0.7,
            max: 1.5,
            onChanged: (value) => setState(() {
              _contrast = value;
              _updatePreview();
            }),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _rotate,
                icon: const Icon(Icons.rotate_right_rounded),
                label: Text(tr(widget.bengali, 'Rotate', 'ঘোরান')),
              ),
              OutlinedButton.icon(
                onPressed: _cropSquare,
                icon: const Icon(Icons.crop_square_rounded),
                label: Text(tr(widget.bengali, 'Crop square', 'বর্গাকার কাট')),
              ),
              OutlinedButton.icon(
                onPressed: _replaceBorderBackground,
                icon: const Icon(Icons.format_paint_outlined),
                label: Text(
                  tr(
                    widget.bengali,
                    'Set connected border background to white',
                    'সীমানা-সংযুক্ত পটভূমি সাদা করুন',
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.download_rounded),
                label: Text(tr(widget.bengali, 'Save', 'সংরক্ষণ')),
              ),
              OutlinedButton.icon(
                onPressed: _share,
                icon: const Icon(Icons.share_rounded),
                label: Text(tr(widget.bengali, 'Share', 'শেয়ার')),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Point {
  const _Point(this.x, this.y);
  final double x;
  final double y;

  double distanceTo(_Point other) =>
      math.sqrt(math.pow(x - other.x, 2) + math.pow(y - other.y, 2));
}

class PdfToolsScreen extends StatefulWidget {
  const PdfToolsScreen({required this.bengali, super.key});

  final bool bengali;

  @override
  State<PdfToolsScreen> createState() => _PdfToolsScreenState();
}

class _PdfToolsScreenState extends State<PdfToolsScreen> {
  final List<String> _imagePaths = [];
  final List<String> _pdfPaths = [];
  String? _previewPath;
  String _pageSelection = '';
  bool _working = false;

  Future<List<XFile>?> _pickFiles({
    required FileType type,
    required bool allowMultiple,
    List<String>? allowedExtensions,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: type,
      allowMultiple: allowMultiple,
      withData: false,
      allowedExtensions: allowedExtensions,
    );
    if (result == null) return null;
    return result.files
        .where((file) => file.path != null)
        .map((file) => XFile(file.path!))
        .toList();
  }

  bool _isLarge(List<XFile> files) {
    for (final file in files) {
      final size = File(file.path).lengthSync();
      if (size > 250 * 1024 * 1024) return true;
    }
    return false;
  }

  Future<void> _pickImages() async {
    try {
      final files = await _pickFiles(type: FileType.image, allowMultiple: true);
      if (files == null) return;
      if (_isLarge(files)) throw Exception('An image is larger than 250 MB');
      setState(
        () => _imagePaths
          ..clear()
          ..addAll(files.map((file) => file.path)),
      );
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _pickPdfs() async {
    try {
      final files = await _pickFiles(
        type: FileType.custom,
        allowMultiple: true,
        allowedExtensions: const ['pdf'],
      );
      if (files == null) return;
      if (_isLarge(files)) throw Exception('A PDF is larger than 250 MB');
      final valid = files
          .where((file) => file.path.toLowerCase().endsWith('.pdf'))
          .map((file) => file.path)
          .toList();
      if (valid.isEmpty) {
        throw const FormatException('No valid PDF files selected');
      }
      setState(
        () => _pdfPaths
          ..clear()
          ..addAll(valid),
      );
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(widget.bengali, 'Error: $error', 'ত্রুটি: $error')),
      ),
    );
  }

  Future<PdfDocument?> _openPdf(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      if (bytes.length > 250 * 1024 * 1024) {
        throw Exception('PDF exceeds 250 MB');
      }
      return PdfDocument(inputBytes: bytes);
    } catch (error) {
      _showError(error);
      return null;
    }
  }

  Future<String> _savePdf(List<int> bytes, String name) async {
    final output = await _outputDirectory();
    final file = File('${output.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> _imageToPdf() async {
    if (_imagePaths.isEmpty) {
      await _pickImages();
      if (_imagePaths.isEmpty) return;
    }
    setState(() => _working = true);
    try {
      final document = pw.Document();
      for (final path in _imagePaths) {
        final bytes = await File(path).readAsBytes();
        final decoded = img.decodeImage(bytes);
        if (decoded == null) {
          throw FormatException('Invalid image: ${path.split('/').last}');
        }
        final jpg = img.encodeJpg(decoded, quality: 92);
        document.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(18),
            build: (context) => pw.Center(
              child: pw.Image(
                pw.MemoryImage(Uint8List.fromList(jpg)),
                fit: pw.BoxFit.contain,
              ),
            ),
          ),
        );
      }
      final path = await _savePdf(
        await document.save(),
        'doinondin_images_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      setState(() => _previewPath = path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr(widget.bengali, 'PDF saved', 'PDF সংরক্ষিত')),
          ),
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _mergePdfs() async {
    if (_pdfPaths.length < 2) {
      await _pickPdfs();
      if (_pdfPaths.length < 2) return;
    }
    setState(() => _working = true);
    final output = PdfDocument();
    try {
      for (final path in _pdfPaths) {
        final source = await _openPdf(path);
        if (source == null) return;
        for (var i = 0; i < source.pages.count; i++) {
          _copyPage(output, source.pages[i]);
        }
        source.dispose();
      }
      final bytes = await output.save();
      final path = await _savePdf(
        bytes,
        'doinondin_merged_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      setState(() => _previewPath = path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(widget.bengali, 'Merged PDF saved', 'PDF একত্রিত করা হয়েছে'),
            ),
          ),
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      output.dispose();
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _splitOrDelete({required bool delete}) async {
    if (_pdfPaths.isEmpty) {
      await _pickPdfs();
      if (_pdfPaths.isEmpty) return;
    }
    final source = await _openPdf(_pdfPaths.first);
    if (source == null) return;
    late final Set<int> selected;
    try {
      selected = parsePdfPageSelection(_pageSelection, source.pages.count);
    } on FormatException catch (error) {
      source.dispose();
      _showError(error);
      return;
    }
    if (selected.isEmpty) {
      source.dispose();
      _showError(
        tr(
          widget.bengali,
          'Enter page numbers, for example 1,3-5',
          'পৃষ্ঠা নম্বর লিখুন, যেমন 1,3-5',
        ),
      );
      return;
    }
    if (delete && selected.length == source.pages.count) {
      source.dispose();
      _showError(
        tr(
          widget.bengali,
          'At least one page must remain in the PDF',
          'PDF-এ অন্তত একটি পৃষ্ঠা রাখতে হবে',
        ),
      );
      return;
    }
    setState(() => _working = true);
    final output = PdfDocument();
    try {
      for (var i = 0; i < source.pages.count; i++) {
        if (delete ? !selected.contains(i) : selected.contains(i)) {
          _copyPage(output, source.pages[i]);
        }
      }
      final bytes = await output.save();
      final path = await _savePdf(
        bytes,
        'doinondin_${delete ? 'deleted' : 'split'}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      setState(() => _previewPath = path);
    } catch (error) {
      _showError(error);
    } finally {
      source.dispose();
      output.dispose();
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _rotatePages() async {
    if (_pdfPaths.isEmpty) {
      await _pickPdfs();
      if (_pdfPaths.isEmpty) return;
    }
    setState(() => _working = true);
    final source = await _openPdf(_pdfPaths.first);
    if (source == null) {
      if (mounted) setState(() => _working = false);
      return;
    }
    try {
      final selected = parsePdfPageSelection(
        _pageSelection,
        source.pages.count,
      );
      if (selected.isEmpty) {
        for (var i = 0; i < source.pages.count; i++) {
          selected.add(i);
        }
      }
      for (final index in selected) {
        source.pages[index].rotation = PdfPageRotateAngle.rotateAngle90;
      }
      final bytes = await source.save();
      final path = await _savePdf(
        bytes,
        'doinondin_rotated_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      setState(() => _previewPath = path);
    } catch (error) {
      _showError(error);
    } finally {
      source.dispose();
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _compressPdf() async {
    if (_pdfPaths.isEmpty) {
      await _pickPdfs();
      if (_pdfPaths.isEmpty) return;
    }
    setState(() => _working = true);
    final source = await _openPdf(_pdfPaths.first);
    if (source == null) {
      if (mounted) setState(() => _working = false);
      return;
    }
    final output = PdfDocument();
    try {
      final originalPath = _pdfPaths.first;
      final originalSize = await File(originalPath).length();
      for (var i = 0; i < source.pages.count; i++) {
        _copyPage(output, source.pages[i]);
      }
      final bytes = await output.save();
      final compressedSize = bytes.length;
      if (compressedSize < originalSize) {
        final path = await _savePdf(
          bytes,
          'doinondin_compressed_${DateTime.now().millisecondsSinceEpoch}.pdf',
        );
        setState(() => _previewPath = path);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${tr(widget.bengali, 'Compressed', 'সংকুচিত')}: ${_formatSize(originalSize)} → ${_formatSize(compressedSize)}',
              ),
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${tr(widget.bengali, 'No smaller output produced', 'ছোট আউটপুট তৈরি হয়নি')}. ${tr(widget.bengali, 'Original', 'আসল')}: ${_formatSize(originalSize)}',
            ),
          ),
        );
      }
    } catch (error) {
      _showError(error);
    } finally {
      output.dispose();
      source.dispose();
      if (mounted) setState(() => _working = false);
    }
  }

  void _copyPage(PdfDocument destination, PdfPage source) {
    final size = source.size;
    final template = source.createTemplate();
    destination.pageSettings = PdfPageSettings(size);
    final page = destination.pages.add()..rotation = source.rotation;
    page.graphics.drawPdfTemplate(template, Offset.zero, size);
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  Future<void> _sharePreview() async {
    if (_previewPath == null) return;
    await SharePlus.instance.share(
      ShareParams(
        text: 'Doinondin PDF',
        files: [XFile(_previewPath!, mimeType: 'application/pdf')],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(tr(widget.bengali, 'Pick images', 'ছবি বাছাই')),
            ),
            OutlinedButton.icon(
              onPressed: _pickPdfs,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(tr(widget.bengali, 'Pick PDFs', 'PDF বাছাই')),
            ),
          ],
        ),
        if (_imagePaths.isNotEmpty)
          Text(
            '${tr(widget.bengali, 'Images', 'ছবি')}: ${_imagePaths.length}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (_imagePaths.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _imagePaths.length,
            onReorderItem: (oldIndex, newIndex) {
              setState(() {
                final path = _imagePaths.removeAt(oldIndex);
                _imagePaths.insert(newIndex, path);
              });
            },
            itemBuilder: (context, index) => Card(
              key: ValueKey(_imagePaths[index]),
              child: ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(_imagePaths[index].split('/').last),
                trailing: const Icon(Icons.drag_handle),
              ),
            ),
          ),
        if (_pdfPaths.isNotEmpty)
          Text(
            '${tr(widget.bengali, 'PDFs', 'PDF')}: ${_pdfPaths.length}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (_pdfPaths.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _pdfPaths.length,
            onReorderItem: (oldIndex, newIndex) {
              setState(() {
                final path = _pdfPaths.removeAt(oldIndex);
                _pdfPaths.insert(newIndex, path);
              });
            },
            itemBuilder: (context, index) => Card(
              key: ValueKey(_pdfPaths[index]),
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: Text(_pdfPaths[index].split('/').last),
                trailing: const Icon(Icons.drag_handle),
              ),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(
            labelText: tr(
              widget.bengali,
              'Pages (for split/delete/rotate)',
              'পৃষ্ঠা (split/delete/rotate)',
            ),
            hintText: '1,3-5',
          ),
          onChanged: (value) => _pageSelection = value,
        ),
        const SizedBox(height: 12),
        if (_working) const LinearProgressIndicator(),
        _PdfAction(
          icon: Icons.collections_outlined,
          label: tr(widget.bengali, 'Image to PDF', 'ছবি থেকে PDF'),
          onTap: _working ? null : _imageToPdf,
        ),
        _PdfAction(
          icon: Icons.merge_outlined,
          label: tr(widget.bengali, 'Merge PDFs', 'PDF একত্রিত'),
          onTap: _working ? null : _mergePdfs,
        ),
        _PdfAction(
          icon: Icons.call_split_outlined,
          label: tr(
            widget.bengali,
            'Extract selected pages',
            'নির্বাচিত পৃষ্ঠা বের করুন',
          ),
          onTap: _working ? null : () => _splitOrDelete(delete: false),
        ),
        _PdfAction(
          icon: Icons.compress_outlined,
          label: tr(widget.bengali, 'Compress PDF', 'PDF সংকুচিত'),
          onTap: _working ? null : _compressPdf,
        ),
        _PdfAction(
          icon: Icons.rotate_right_rounded,
          label: tr(widget.bengali, 'Rotate PDF pages', 'PDF পৃষ্ঠা ঘোরান'),
          onTap: _working ? null : _rotatePages,
        ),
        _PdfAction(
          icon: Icons.delete_sweep_outlined,
          label: tr(widget.bengali, 'Delete PDF pages', 'PDF পৃষ্ঠা মুছুন'),
          onTap: _working ? null : () => _splitOrDelete(delete: true),
        ),
        if (_previewPath != null) ...[
          const SizedBox(height: 16),
          Text(
            tr(widget.bengali, 'PDF Preview', 'PDF প্রিভিউ'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SizedBox(
            height: 420,
            child: PdfPreview(
              build: (_) async => File(_previewPath!).readAsBytes(),
              canChangePageFormat: false,
              canChangeOrientation: false,
              allowPrinting: true,
              allowSharing: false,
            ),
          ),
          FilledButton.icon(
            onPressed: _sharePreview,
            icon: const Icon(Icons.share_outlined),
            label: Text(tr(widget.bengali, 'Share PDF', 'PDF শেয়ার')),
          ),
        ],
      ],
    );
  }
}

class _PdfAction extends StatelessWidget {
  const _PdfAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class PassportPhotoScreen extends StatefulWidget {
  const PassportPhotoScreen({required this.bengali, super.key});

  final bool bengali;

  @override
  State<PassportPhotoScreen> createState() => _PassportPhotoScreenState();
}

class _PassportPhotoScreenState extends State<PassportPhotoScreen> {
  final ImagePicker _picker = ImagePicker();
  img.Image? _source;
  img.Image? _preview;
  String _preset = '35 × 45 mm';
  double _customWidth = 35;
  double _customHeight = 45;
  double _brightness = 1;
  double _contrast = 1;
  String _background = 'White';
  int _sheetCopies = 6;
  bool _processing = false;
  List<int>? _lastSheetBytes;

  Future<void> _pick({required bool camera}) async {
    try {
      final picked = camera
          ? await _picker.pickImage(
              source: ImageSource.camera,
              imageQuality: 100,
              maxWidth: 3000,
              maxHeight: 3000,
            )
          : await _picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 100,
              maxWidth: 3000,
              maxHeight: 3000,
            );
      if (picked == null) return;
      setState(() => _processing = true);
      final decoded = img.decodeImage(await picked.readAsBytes());
      if (decoded == null) throw const FormatException('Invalid image file');
      setState(() {
        _source = decoded;
        _processing = false;
        _updatePreview();
      });
    } catch (error) {
      if (mounted) setState(() => _processing = false);
      _showError(error);
    }
  }

  (int, int) _dimensions() {
    switch (_preset) {
      case '2 × 2 inches':
        return (600, 600);
      case 'Custom':
        final w = (_customWidth * 300 / 25.4).round();
        final h = (_customHeight * 300 / 25.4).round();
        return (math.max(1, w), math.max(1, h));
      case '35 × 45 mm':
      default:
        return (414, 531);
    }
  }

  (double, double) _photoDimensionsMm() {
    switch (_preset) {
      case '2 × 2 inches':
        return (50.8, 50.8);
      case 'Custom':
        return (_customWidth, _customHeight);
      case '35 × 45 mm':
      default:
        return (35, 45);
    }
  }

  void _updatePreview() {
    if (_source == null) return;
    var result = img.Image.from(_source!);
    final dimensions = _dimensions();
    final targetRatio = dimensions.$1 / dimensions.$2;
    final sourceRatio = result.width / result.height;
    if ((sourceRatio - targetRatio).abs() > 0.01) {
      if (sourceRatio > targetRatio) {
        final cropWidth = (result.height * targetRatio).round();
        final x = (result.width - cropWidth) ~/ 2;
        result = img.copyCrop(
          result,
          x: x,
          y: 0,
          width: cropWidth,
          height: result.height,
        );
      } else {
        final cropHeight = (result.width / targetRatio).round();
        final y = (result.height - cropHeight) ~/ 2;
        result = img.copyCrop(
          result,
          x: 0,
          y: y,
          width: result.width,
          height: cropHeight,
        );
      }
    }
    result = img.copyResize(
      result,
      width: dimensions.$1,
      height: dimensions.$2,
    );
    img.adjustColor(
      result,
      brightness: _brightness,
      contrast: _contrast,
      saturation: 1.02,
    );
    if (_background != 'Original') {
      _replaceBorderBackground(result);
    }
    _preview = result;
  }

  void _replaceBorderBackground(img.Image image) {
    final target = switch (_background) {
      'Blue' => (r: 90, g: 155, b: 220),
      'Gray' => (r: 220, g: 220, b: 220),
      'Black' => (r: 20, g: 20, b: 20),
      _ => (r: 255, g: 255, b: 255),
    };
    final borderPixels = <(int, int)>[];
    for (var x = 0; x < image.width; x++) {
      borderPixels.add((x, 0));
      borderPixels.add((x, image.height - 1));
    }
    for (var y = 0; y < image.height; y++) {
      borderPixels.add((0, y));
      borderPixels.add((image.width - 1, y));
    }
    final base = image.getPixel(borderPixels.first.$1, borderPixels.first.$2);
    final visited = Uint8List(image.width * image.height);
    final queue = <(int, int)>[borderPixels.first];
    while (queue.isNotEmpty) {
      final (x, y) = queue.removeLast();
      if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
      final index = y * image.width + x;
      if (visited[index] == 1) continue;
      visited[index] = 1;
      final pixel = image.getPixel(x, y);
      final difference =
          (pixel.r - base.r).abs() +
          (pixel.g - base.g).abs() +
          (pixel.b - base.b).abs();
      if (difference > 90) continue;
      pixel.r = target.r;
      pixel.g = target.g;
      pixel.b = target.b;
      queue.add((x + 1, y));
      queue.add((x - 1, y));
      queue.add((x, y + 1));
      queue.add((x, y - 1));
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(widget.bengali, 'Error: $error', 'ত্রুটি: $error')),
      ),
    );
  }

  Future<void> _exportJpg() async {
    if (_preview == null) return;
    final bytes = img.encodeJpg(_preview!, quality: 100);
    await _saveBytes(
      context,
      bytes,
      'doinondin_passport_${DateTime.now().millisecondsSinceEpoch}.jpg',
      tr(widget.bengali, 'Passport photo saved', 'পাসপোর্ট ফটো সংরক্ষিত'),
    );
  }

  Future<void> _shareJpg() async {
    if (_preview == null) return;
    await _shareGeneratedBytes(
      img.encodeJpg(_preview!, quality: 100),
      'doinondin_passport_${DateTime.now().millisecondsSinceEpoch}.jpg',
      'image/jpeg',
    );
  }

  Future<void> _shareSheet() async {
    if (_lastSheetBytes == null) return;
    await _shareGeneratedBytes(
      _lastSheetBytes!,
      'doinondin_passport_sheet_${DateTime.now().millisecondsSinceEpoch}.pdf',
      'application/pdf',
    );
  }

  Future<void> _exportSheet() async {
    if (_preview == null) return;
    setState(() => _processing = true);
    try {
      final photoJpg = img.encodeJpg(_preview!, quality: 100);
      final photo = pw.MemoryImage(Uint8List.fromList(photoJpg));
      final document = pw.Document();
      final photoSize = _photoDimensionsMm();
      final photoWmm = photoSize.$1;
      final photoHmm = photoSize.$2;
      final cols = (210 / (photoWmm + 5)).floor();
      final rows = (297 / (photoHmm + 5)).floor();
      final total = math.max(1, math.min(_sheetCopies, cols * rows));
      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
          build: (context) {
            return pw.Wrap(
              spacing: 5 * PdfPageFormat.mm,
              runSpacing: 5 * PdfPageFormat.mm,
              children: List.generate(
                total,
                (copy) => pw.Container(
                  width: photoWmm * PdfPageFormat.mm,
                  height: photoHmm * PdfPageFormat.mm,
                  child: pw.Image(photo, fit: pw.BoxFit.cover),
                ),
              ),
            );
          },
        ),
      );
      final pdfBytes = await document.save();
      _lastSheetBytes = pdfBytes;
      if (!mounted) return;
      await _saveBytes(
        context,
        pdfBytes,
        'doinondin_passport_sheet_${DateTime.now().millisecondsSinceEpoch}.pdf',
        tr(
          widget.bengali,
          'Printable sheet PDF saved',
          'প্রিন্টযোগ্য শিট PDF সংরক্ষিত',
        ),
      );
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _updatePreview();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: _processing ? null : () => _pick(camera: true),
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(tr(widget.bengali, 'Camera', 'ক্যামেরা')),
            ),
            OutlinedButton.icon(
              onPressed: _processing ? null : () => _pick(camera: false),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(tr(widget.bengali, 'Gallery', 'গ্যালারি')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _preset,
          decoration: InputDecoration(
            labelText: tr(widget.bengali, 'Photo size', 'ফটোর আকার'),
          ),
          items: const ['35 × 45 mm', '2 × 2 inches', 'Custom']
              .map(
                (value) => DropdownMenuItem(value: value, child: Text(value)),
              )
              .toList(),
          onChanged: (value) => setState(() {
            _preset = value ?? '35 × 45 mm';
            _updatePreview();
          }),
        ),
        if (_preset == 'Custom') ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: _customWidth.toStringAsFixed(0),
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: tr(widget.bengali, 'Width (mm)', 'প্রস্থ (mm)'),
                  ),
                  onChanged: (value) => setState(() {
                    _customWidth = double.tryParse(value) ?? 35;
                    _updatePreview();
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: _customHeight.toStringAsFixed(0),
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: tr(widget.bengali, 'Height (mm)', 'উচ্চতা (mm)'),
                  ),
                  onChanged: (value) => setState(() {
                    _customHeight = double.tryParse(value) ?? 45;
                    _updatePreview();
                  }),
                ),
              ),
            ],
          ),
        ],
        DropdownButtonFormField<String>(
          initialValue: _background,
          decoration: InputDecoration(
            labelText: tr(widget.bengali, 'Background', 'পটভূমি'),
          ),
          items: const ['Original', 'White', 'Blue', 'Gray', 'Black']
              .map(
                (value) => DropdownMenuItem(value: value, child: Text(value)),
              )
              .toList(),
          onChanged: (value) => setState(() {
            _background = value ?? 'White';
            _updatePreview();
          }),
        ),
        const SizedBox(height: 10),
        Text(tr(widget.bengali, 'Brightness', 'উজ্জ্বলতা')),
        Slider(
          value: _brightness,
          min: 0.7,
          max: 1.3,
          onChanged: (value) => setState(() {
            _brightness = value;
            _updatePreview();
          }),
        ),
        Text(tr(widget.bengali, 'Contrast', 'কনট্রাস্ট')),
        Slider(
          value: _contrast,
          min: 0.7,
          max: 1.5,
          onChanged: (value) => setState(() {
            _contrast = value;
            _updatePreview();
          }),
        ),
        if (_preview != null) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: _preview!.width / _preview!.height,
              child: Image.memory(
                Uint8List.fromList(img.encodeJpg(_preview!, quality: 92)),
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _sheetCopies,
                  decoration: InputDecoration(
                    labelText: tr(widget.bengali, 'Sheet copies', 'শিট কপি'),
                  ),
                  items: const [1, 2, 4, 6, 8, 12, 16]
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text('$value'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _sheetCopies = value ?? 6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _exportJpg,
                icon: const Icon(Icons.image_outlined),
                label: Text(tr(widget.bengali, 'Export JPG', 'JPG রপ্তানি')),
              ),
              OutlinedButton.icon(
                onPressed: _shareJpg,
                icon: const Icon(Icons.share_outlined),
                label: Text(tr(widget.bengali, 'Share photo', 'ফটো শেয়ার')),
              ),
              OutlinedButton.icon(
                onPressed: _exportSheet,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(tr(widget.bengali, 'Print sheet PDF', 'শিট PDF')),
              ),
              if (_lastSheetBytes != null)
                OutlinedButton.icon(
                  onPressed: _shareSheet,
                  icon: const Icon(Icons.share_outlined),
                  label: Text(tr(widget.bengali, 'Share sheet', 'শিট শেয়ার')),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(
          tr(
            widget.bengali,
            'Official passport photo requirements vary by country and application type. Check the issuing authority before printing.',
            'দেশ ও আবেদনের ধরনভেদে অফিসিয়াল পাসপোর্ট ফটোর নিয়ম পরিবর্তিত হতে পারে। প্রিন্ট করার আগে কর্তৃপক্ষের নিয়ম পরীক্ষা করুন।',
          ),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
