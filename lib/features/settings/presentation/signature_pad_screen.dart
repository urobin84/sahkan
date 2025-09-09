import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

class SignaturePadScreen extends StatefulWidget {
  const SignaturePadScreen({super.key});

  @override
  _SignaturePadScreenState createState() => _SignaturePadScreenState();
}

class _SignaturePadScreenState extends State<SignaturePadScreen> {
  List<Offset?> _points = <Offset?>[];
  final _signatureKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gambar Tanda Tangan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset',
            onPressed: () {
              setState(() {
                _points = [];
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: () async {
              // Prevent saving an empty signature.
              if (_points.where((p) => p != null).isEmpty) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tanda tangan tidak boleh kosong.'),
                    ),
                  );
                }
                return;
              }
              // Simpan tanda tangan dan kembalikan ke halaman sebelumnya
              final signedImage = await _saveSignature();
              if (mounted) {
                Navigator.pop(context, signedImage);
              }
            },
          ),
        ],
      ),
      body: GestureDetector(
        key: _signatureKey,
        onPanUpdate: (DragUpdateDetails details) {
          setState(() {
            final RenderBox renderBox =
                _signatureKey.currentContext!.findRenderObject() as RenderBox;
            _points = List.from(_points)
              ..add(renderBox.globalToLocal(details.globalPosition));
          });
        },
        onPanEnd:
            (DragEndDetails details) =>
                setState(() => _points = List.from(_points)..add(null)),
        child: CustomPaint(
          painter: SignaturePainter(points: _points),
          size: Size.infinite,
          child:
              _points.where((p) => p != null).isEmpty
                  ? Center(
                    child: Text(
                      'Silakan gambar tanda tangan Anda di sini.',
                      style: TextStyle(color: Colors.grey.withOpacity(0.5)),
                    ),
                  )
                  : null,
        ),
      ),
    );
  }

  Future<String?> _saveSignature() async {
    final RenderBox? renderBox =
        _signatureKey.currentContext?.findRenderObject() as RenderBox?;

    if (renderBox == null || !renderBox.hasSize || renderBox.size.isEmpty) {
      return null;
    }
    final size = renderBox.size;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, size.width, size.height),
    );
    final painter = SignaturePainter(points: _points);

    painter.paint(canvas, size);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.round(),
      size.height.round(),
    );
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );

    if (byteData == null) {
      return null;
    }

    final Uint8List pngBytes = byteData.buffer.asUint8List();
    final directory = await getApplicationDocumentsDirectory();
    final filePath =
        '${directory.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png';
    final file = File(filePath);
    await file.writeAsBytes(pngBytes);
    return filePath;
  }
}

class SignaturePainter extends CustomPainter {
  final List<Offset?> points;

  SignaturePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint =
        Paint()
          ..color = Colors.black
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(SignaturePainter oldDelegate) =>
      oldDelegate.points != points;
}
