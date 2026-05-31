import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:image/image.dart' as img_pkg;
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Student Card Maker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
      routes: {
        SavedCardsScreen.routeName: (_) => const SavedCardsScreen(),
      },
    );
  }
}

enum CardOrientation { portrait, landscape }

const double _cardLandscapeWidthInch = 3.375;
const double _cardLandscapeHeightInch = 2.125;
const double _landscapeCardAspect = _cardLandscapeWidthInch / _cardLandscapeHeightInch;
const double _portraitCardAspect = _cardLandscapeHeightInch / _cardLandscapeWidthInch;

class HomeScreen extends StatelessWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.indigo.shade900,
        centerTitle: true,
        title: const Text('Create Student Card'),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Saved cards',
            onPressed: () => Navigator.pushNamed(context, SavedCardsScreen.routeName),
          )
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.indigo.shade50, Colors.teal.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: CreateCardForm(),
        ),
      ),
    );
  }
}

class CreateCardForm extends StatefulWidget {
  const CreateCardForm({Key? key}) : super(key: key);

  @override
  State<CreateCardForm> createState() => _CreateCardFormState();
}

class _CreateCardFormState extends State<CreateCardForm> {
  File? _frontImage;
  File? _backImage;
  bool _saving = false;
  CardOrientation _frontOrientation = CardOrientation.landscape;
  CardOrientation _backOrientation = CardOrientation.landscape;
  int _frontRotation = 0;
  int _backRotation = 0;

  final ImagePicker _picker = ImagePicker();

  Future<void> _pickFront() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    setState(() => _frontImage = File(picked.path));
  }

  Future<void> _pickBack() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    setState(() => _backImage = File(picked.path));
  }

  Future<void> _generateAndSavePdf() async {
    if (_frontImage == null || _backImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please pick both front and back images.')));
      return;
    }

    setState(() => _saving = true);
    try {
      final pdf = pw.Document();
      var frontBytes = await _frontImage!.readAsBytes();
      var backBytes = await _backImage!.readAsBytes();

      if (_frontRotation % 360 != 0) {
        frontBytes = _rotateImageBytes(frontBytes, _frontRotation);
      }
      if (_backRotation % 360 != 0) {
        backBytes = _rotateImageBytes(backBytes, _backRotation);
      }

      final frontImage = pw.MemoryImage(frontBytes);
      final backImage = pw.MemoryImage(backBytes);
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) {
            final frontIsLandscape = _frontOrientation == CardOrientation.landscape;
            final backIsLandscape = _backOrientation == CardOrientation.landscape;
            final containerWidth = PdfPageFormat.a4.width * 0.9;

            const double portraitAspect = _portraitCardAspect;
            const double landscapeAspect = _landscapeCardAspect;

            final double maxAvailableHeight = PdfPageFormat.a4.height - 80;

            pw.Widget cardBox(pw.MemoryImage image, double w, double h) {
              return pw.Container(
                width: w,
                height: h,
                decoration: pw.BoxDecoration(border: pw.Border.all(width: 1, color: PdfColors.grey300)),
                child: pw.FittedBox(fit: pw.BoxFit.contain, child: pw.Image(image)),
              );
            }

            if (frontIsLandscape && backIsLandscape) {
              final double wPer = containerWidth / 2 - 10;
              double hPer = wPer / landscapeAspect;
              if (hPer > maxAvailableHeight) {
                final double scale = maxAvailableHeight / hPer;
                hPer *= scale;
              }
              return pw.Center(
                child: pw.Container(
                  width: containerWidth,
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      cardBox(frontImage, wPer, hPer),
                      pw.SizedBox(width: 20),
                      cardBox(backImage, wPer, hPer),
                    ],
                  ),
                ),
              );
            }

            if (!frontIsLandscape && !backIsLandscape) {
              final double wFull = containerWidth;
              double hSingle = wFull / portraitAspect;
              double totalH = hSingle * 2 + 20;
              double scale = 1.0;
              if (totalH > maxAvailableHeight) {
                scale = maxAvailableHeight / totalH;
              }
              return pw.Center(
                child: pw.Container(
                  width: containerWidth,
                  child: pw.Column(
                    children: [
                      cardBox(frontImage, wFull * scale, hSingle * scale),
                      pw.SizedBox(height: 20 * scale),
                      cardBox(backImage, wFull * scale, hSingle * scale),
                    ],
                  ),
                ),
              );
            }
            final double wPer = containerWidth / 2 - 10;
            double hFront = wPer / (frontIsLandscape ? landscapeAspect : portraitAspect);
            double hBack = wPer / (backIsLandscape ? landscapeAspect : portraitAspect);
            double maxH = math.max(hFront, hBack);
            double scale = 1.0;
            if (maxH > maxAvailableHeight) {
              scale = maxAvailableHeight / maxH;
            }
            return pw.Center(
              child: pw.Container(
                width: containerWidth,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    cardBox(frontImage, wPer * scale, hFront * scale),
                    pw.SizedBox(width: 20),
                    cardBox(backImage, wPer * scale, hBack * scale),
                  ],
                ),
              ),
            );
          },
        ),
      );

      final bytes = await pdf.save();
      final dir = await _resolveSaveDirectory();
      final file = File('${dir.path}/student_card_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(bytes);
      final prefs = await SharedPreferences.getInstance();
      final List<String> list = prefs.getStringList('saved_cards') ?? <String>[];
      final meta = jsonEncode({
        'path': file.path,
        'created': DateTime.now().toIso8601String(),
        'frontOrientation': _frontOrientation.name,
        'backOrientation': _backOrientation.name,
        'frontRotation': _frontRotation,
        'backRotation': _backRotation,
      });
      list.add(meta);
      await prefs.setStringList('saved_cards', list);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Student card PDF saved.')));
        setState(() {
          _frontImage = null;
          _backImage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error creating PDF: $e')));
      }
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<Directory> _resolveSaveDirectory() async {
    if (Platform.isAndroid) {
      final external = await getExternalStorageDirectory();
      if (external != null) {
        return external;
      }
    }
    return getApplicationDocumentsDirectory();
  }

  Uint8List _rotateImageBytes(Uint8List bytes, int degrees) {
    try {
      final img = img_pkg.decodeImage(bytes);
      if (img == null) return bytes;
      img_pkg.Image rotated;
      final normalized = degrees % 360;
      if (normalized == 90) {
        rotated = img_pkg.copyRotate(img, angle: 90);
      } else if (normalized == 180) {
        rotated = img_pkg.copyRotate(img, angle: 180);
      } else if (normalized == 270) {
        rotated = img_pkg.copyRotate(img, angle: 270);
      } else {
        rotated = img;
      }
      return Uint8List.fromList(img_pkg.encodeJpg(rotated, quality: 90));
    } catch (_) {
      return bytes;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final isNarrow = constraints.maxWidth < 500;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Step 1 — Pick front side',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickFront,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _imagePreview(
                    _frontImage,
                    'Tap to pick front image (default: Wide ${_cardLandscapeWidthInch.toStringAsFixed(3)}" x ${_cardLandscapeHeightInch.toStringAsFixed(3)}")',
                    isNarrow,
                    _frontOrientation,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('Tall (portrait)'),
                        selected: _frontOrientation == CardOrientation.portrait,
                        onSelected: (v) => setState(() => _frontOrientation = CardOrientation.portrait),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Wide (landscape)'),
                        selected: _frontOrientation == CardOrientation.landscape,
                        onSelected: (v) => setState(() => _frontOrientation = CardOrientation.landscape),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Step 2 — Pick back side',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickBack,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _imagePreview(
                    _backImage,
                    'Tap to pick back image (default: Wide ${_cardLandscapeWidthInch.toStringAsFixed(3)}" x ${_cardLandscapeHeightInch.toStringAsFixed(3)}")',
                    isNarrow,
                    _backOrientation,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('Tall (portrait)'),
                        selected: _backOrientation == CardOrientation.portrait,
                        onSelected: (v) => setState(() => _backOrientation = CardOrientation.portrait),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Wide (landscape)'),
                        selected: _backOrientation == CardOrientation.landscape,
                        onSelected: (v) => setState(() => _backOrientation = CardOrientation.landscape),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 30.0,),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.save),
                    label: const Text('Generate & Save PDF'),
                    onPressed: (_frontImage != null && _backImage != null && !_saving) ? _generateAndSavePdf : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _imagePreview(File? file, String placeholder, bool isNarrow, CardOrientation orientation) {
    final bool isPortrait = orientation == CardOrientation.portrait;
    final double aspectRatio = isPortrait ? _portraitCardAspect : _landscapeCardAspect;
    final Color accent = isPortrait ? Colors.teal.shade100 : Colors.orange.shade100;
    final Color border = isPortrait ? Colors.teal.shade300 : Colors.orange.shade300;
    final String sizeLabel = isPortrait
        ? '${_cardLandscapeHeightInch.toStringAsFixed(3)}" x ${_cardLandscapeWidthInch.toStringAsFixed(3)}" (Tall)'
        : '${_cardLandscapeWidthInch.toStringAsFixed(3)}" x ${_cardLandscapeHeightInch.toStringAsFixed(3)}" (Wide)';

    Widget previewBody = AspectRatio(
      aspectRatio: aspectRatio,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [accent.withOpacity(0.6), Colors.white], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border, width: 1.2),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (file == null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          placeholder,
                          style: const TextStyle(color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Standard size: $sizeLabel',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Transform.rotate(
                  angle: (file == _frontImage ? _frontRotation : _backRotation) * math.pi / 180,
                  child: Image.file(file, fit: BoxFit.cover, width: double.infinity),
                ),
              Positioned(
                right: 2,
                top: 2,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (file != null)
                      IconButton(
                        icon: const Icon(Icons.highlight_remove, size: 24, color: Colors.redAccent),
                        tooltip: 'Remove selected image',
                        onPressed: () {
                          setState(() {
                            if (file == _frontImage) {
                              _frontImage = null;
                              _frontRotation = 0;
                            } else {
                              _backImage = null;
                              _backRotation = 0;
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isPortrait ? Colors.teal.shade700.withOpacity(0.9) : Colors.orange.shade700.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(isPortrait ? Icons.stacked_bar_chart : Icons.view_week, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Text(isPortrait ? 'TALL' : 'WIDE', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (isNarrow) {
      return previewBody;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: previewBody,
      ),
    );
  }
}

class SavedCardsScreen extends StatefulWidget {
  static const routeName = '/saved-cards';
  const SavedCardsScreen({Key? key}) : super(key: key);

  @override
  State<SavedCardsScreen> createState() => _SavedCardsScreenState();
}

class _SavedCardsScreenState extends State<SavedCardsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_cards') ?? <String>[];
    _items = list.map((e) {
      try {
        return Map<String, dynamic>.from(jsonDecode(e) as Map);
      } catch (_) {
        return {'path': e, 'created': DateTime.now().toIso8601String()};
      }
    }).toList();
    setState(() => _loading = false);
  }

  Future<void> _open(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File not found on device.')));
      }
      return;
    }
    final bytes = await file.readAsBytes();
    await Printing.sharePdf(bytes: bytes, filename: file.uri.pathSegments.last);
  }

  Future<void> _delete(int index) async {
    final meta = _items[index];
    final path = meta['path'] as String;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    _items.removeAt(index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('saved_cards', _items.map((e) => jsonEncode(e)).toList());
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.indigo.shade900,
          centerTitle: true,
          title: const Text('Saved Student Cards')
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.indigo.shade50, Colors.teal.shade50],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? const Center(child: Text('No saved cards yet.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _items.length,
                    itemBuilder: (context, i) {
                      final item = _items[i];
                      final path = item['path'] as String;
                      return Card(
                        color: Colors.white.withValues(alpha: 0.8),
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        child: ListTile(
                          title: Text(Uri.file(path).pathSegments.isNotEmpty ? Uri.file(path).pathSegments.last : path),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              icon: const Icon(Icons.open_in_new),
                              tooltip: 'Open / Share',
                              onPressed: () => _open(path),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.redAccent),
                              tooltip: 'Delete',
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('Delete'),
                                    content: const Text('Delete this saved card? This cannot be undone.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await _delete(i);
                                }
                              },
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
