import 'dart:io';
import 'dart:typed_data';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Data class for passing frame data to the isolate for analysis.
class _FrameAnalysisData {
  final Uint8List yPlaneBytes;

  _FrameAnalysisData({required this.yPlaneBytes});
}

/// Data class for passing frame data to the isolate for preview generation.
class _PreviewFrameData {
  final List<Uint8List> planesBytes;
  final List<int> strides;
  final int width;
  final int height;
  final int sensorOrientation;

  _PreviewFrameData({
    required this.planesBytes,
    required this.strides,
    required this.width,
    required this.height,
    required this.sensorOrientation,
  });

  factory _PreviewFrameData.fromCameraImage(
    CameraImage image,
    int sensorOrientation,
  ) {
    return _PreviewFrameData(
      planesBytes: image.planes.map((p) => p.bytes).toList(),
      strides: image.planes.map((p) => p.bytesPerRow).toList(),
      width: image.width,
      height: image.height,
      sensorOrientation: sensorOrientation,
    );
  }
}

/// Isolate function to convert a YUV camera frame to a processed PNG preview.
Uint8List? _createPreviewFromFrame(_PreviewFrameData data) {
  // This function now only converts YUV to an img.Image.
  // The heavy processing is done by the SegmentationService.
  final int width = data.width;
  final int height = data.height;
  final yPlane = data.planesBytes[0];
  final uPlane = data.planesBytes[1];
  final vPlane = data.planesBytes[2];
  final yStride = data.strides[0];
  final uStride = data.strides[1];
  final vStride = data.strides[2];

  var image = img.Image(width: width, height: height);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final yIndex = y * yStride + x;
      final uIndex = (y ~/ 2) * uStride + (x ~/ 2);
      final vIndex = (y ~/ 2) * vStride + (x ~/ 2);

      final yValue = yPlane[yIndex];
      final uValue = uPlane[uIndex];
      final vValue = vPlane[vIndex];

      final r = (yValue + 1.402 * (vValue - 128)).round().clamp(0, 255);
      final g = (yValue - 0.344136 * (uValue - 128) - 0.714136 * (vValue - 128)).round().clamp(0, 255);
      final b = (yValue + 1.772 * (uValue - 128)).round().clamp(0, 255);

      image.setPixelRgb(x, y, r, g, b);
    }
  }

  // The image from the stream is not oriented correctly, so we rotate it.
  if (data.sensorOrientation != 0) {
    image = img.copyRotate(image, angle: data.sensorOrientation);
  }

  // To make the process robust against varying lighting conditions, we first
  // normalize the image. This stretches the contrast so the darkest pixel becomes
  // black and the brightest becomes white.
  image = img.grayscale(image);
  image = img.normalize(image, min: 0, max: 255);

  // Binarize the image based on a threshold. After normalization, the background
  // should be close to 255 and the signature ink should be close to 0.
  // A midpoint threshold works well.
  for (final pixel in image) {
    // If pixel is white (background), make it transparent.
    if (pixel.r > 128) {
      pixel.a = 0;
    } else {
      // If pixel is black (foreground), make it solid black.
      pixel..r = 0..g = 0..b = 0..a = 255;
    }
  }
  return img.encodePng(image);
}

/// Top-level function to be run in an isolate for analyzing a camera frame.
///
/// It checks for a good contrast by calculating the standard deviation of luminance.
bool _analyzeFrame(_FrameAnalysisData data) {
  final yPlane = data.yPlaneBytes;
  if (yPlane.isEmpty) {
    return false;
  }

  double sum = 0;
  for (final y in yPlane) {
    sum += y;
  }
  final double mean = sum / yPlane.length;

  double sumOfSquares = 0;
  for (final y in yPlane) {
    sumOfSquares += (y - mean) * (y - mean);
  }
  final double variance = sumOfSquares / yPlane.length;
  final double stdDev = sqrt(variance);

  const double contrastThreshold = 35.0;

  return stdDev > contrastThreshold;
}

class CameraScannerScreen extends StatefulWidget {
  const CameraScannerScreen({super.key});

  @override
  State<CameraScannerScreen> createState() => _CameraScannerScreenState();
}

class _CameraScannerScreenState extends State<CameraScannerScreen> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isInitializing = true;
  bool _isProcessingFrame = false;
  bool _isSignatureDetected = false;
  Uint8List? _previewBytes;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    _cameras = await availableCameras();
    if (_cameras != null && _cameras!.isNotEmpty) {
      // Select the back camera
      final backCamera = _cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await _controller!.initialize();
      // Start the image stream for real-time analysis
      await _controller!.startImageStream(_processCameraImage);

      setState(() {
        _isInitializing = false;
      });
    } else {
      // Handle case where no cameras are available
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada kamera yang tersedia.')),
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    // It's important to stop the stream before disposing the controller.
    _controller?.stopImageStream().catchError(
      (e) => debugPrint('Error stopping camera stream: $e'),
    );
    _controller?.dispose();
    super.dispose();
  }

  /// Processes each frame from the camera stream to detect a signature.
  void _processCameraImage(CameraImage image) async {
    if (_isProcessingFrame) {
      return;
    }
    _isProcessingFrame = true;

    try {
      // This is a quick check on the Y-plane (grayscale)
      final bool detected = await compute(
        _analyzeFrame,
        _FrameAnalysisData(yPlaneBytes: image.planes[0].bytes),
      );

      if (mounted) {
        // If the state is already what we want, do nothing.
        if (detected == _isSignatureDetected) return;

        if (detected) {
          // New detection, generate preview. This is a more expensive operation.
          final previewData = await compute(
            _createPreviewFromFrame,
            _PreviewFrameData.fromCameraImage(
              image,
              _controller!.description.sensorOrientation,
            ),
          );

          if (mounted)
            setState(() {
              _isSignatureDetected = true;
              _previewBytes = previewData;
            });
        } else {
          // Signature lost, clear the preview.
          setState(() {
            _isSignatureDetected = false;
            _previewBytes = null;
          });
        }
      }
    } finally {
      // Add a small delay to throttle processing
      await Future.delayed(const Duration(milliseconds: 250));
      _isProcessingFrame = false;
    }
  }

  Future<void> _captureAndProcessImage() async {
    if (_controller == null || !_controller!.value.isInitialized) {
      return;
    }
    try {
      final XFile imageFile = await _controller!.takePicture();
      final String? processedPath = await _processScannedSignature(imageFile);
      if (mounted && processedPath != null) {
        Navigator.pop(context, processedPath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal mengambil gambar: $e')));
      }
    }
  }

  Future<String?> _processScannedSignature(XFile pickedFile) async {
    final imageBytes = await pickedFile.readAsBytes();
    var image = img.decodeImage(imageBytes);

    if (image == null) return null;

    // Convert to grayscale and use adaptive thresholding for better results
    // in varied lighting conditions.
    image = img.grayscale(image);
    image = img.normalize(image, min: 0, max: 255);

    for (final pixel in image) {
      // If pixel is white (background), make it transparent.
      if (pixel.r > 128) {
        pixel.a = 0;
      } else {
        // If pixel is black (foreground), make it solid black.
        pixel..r = 0..g = 0..b = 0..a = 255;
      }
    }

    final processedImageBytes = img.encodePng(image);
    if (processedImageBytes == null) return null;

    final directory = await getApplicationDocumentsDirectory();
    final filePath =
        '${directory.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png';
    final file = File(filePath);
    await file.writeAsBytes(processedImageBytes);
    return filePath;
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing || _controller == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pindai Tanda Tangan')),
      body: Stack(
        children: [
          // Camera preview takes up the main space
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(
                  color:
                      _isSignatureDetected
                          ? Colors.green.shade400
                          : Colors.transparent,
                  width: 5,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow:
                    _isSignatureDetected
                        ? [
                          BoxShadow(
                            color: Colors.green.withOpacity(0.5),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ]
                        : [],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio,
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      0.2126, 0.7152, 0.0722, 0, 0, // Grayscale
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0, 0, 0, 1, 0,
                    ]),
                    child: CameraPreview(_controller!),
                  ),
                ),
              ),
            ),
          ),
          // Preview overlay at the top
          Align(
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.5),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child:
                  _previewBytes == null
                      ? const SizedBox.shrink(key: ValueKey('empty'))
                      : Container(
                        key: const ValueKey('preview'),
                        padding: const EdgeInsets.all(16.0),
                        color: Theme.of(
                          context,
                        ).scaffoldBackgroundColor.withOpacity(0.85),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Pratinjau Hasil Konversi',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Container(
                                clipBehavior: Clip.antiAlias,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: InteractiveViewer(
                                  minScale: 1.0,
                                  maxScale: 4.0,
                                  child: Image.memory(
                                    _previewBytes!,
                                    fit: BoxFit.contain,
                                    gaplessPlayback: true,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.large(
        onPressed: _captureAndProcessImage,
        backgroundColor:
            _isSignatureDetected
                ? Colors.green
                : Theme.of(context).colorScheme.secondary,
        child: Icon(_isSignatureDetected ? Icons.check : Icons.camera),
      ),
    );
  }
}
