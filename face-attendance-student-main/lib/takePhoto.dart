import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_core/firebase_core.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:http_parser/http_parser.dart';
import 'package:student/main.dart';

class TakePhotoPage extends StatefulWidget {
  final Map<String, dynamic> studentData;
  const TakePhotoPage({required this.studentData, Key? Key});

  @override
  State<TakePhotoPage> createState() => _TakePhotoPageState();
}

class _TakePhotoPageState extends State<TakePhotoPage> {
  int _captureStep = 0;
  int pose_step = 0;
  final List<File> _capturedImages = [];
  bool _isLoading = false;
  bool _eyeClosedOnce = false;
  double? _lockedFaceWidth;
  XFile? _recordedVideo;
  bool _isRecording = false;
  bool _shouldCancelAndPop = false;
  bool _isUploading = false;
  double? _previousBrightness;
  bool success = false;
  bool dup = false;
  String? dubId = '';

  final GlobalKey _cameraKey = GlobalKey();

  final _dbRef = FirebaseDatabase.instance.ref('students');
  //final _sRef = FirebaseDatabase.instance.ref('subject/517100/students'); // ฉุกเฉินให้นักศึกษาสมัครแล้วไม่่ต้องไปลง course 517100 เอง

  CameraController? _cameraController;
  bool isDetecting = false;
  File? capturedImage;
  late FaceDetector faceDetector;
  DateTime? _stableStartTime;
  bool _isCapturing = false;

  bool _faceIsInPosition = false;
  String _feedbackMessage = "กรุณาจัดใบหน้าให้อยู่ในกรอบ";

  //final String serverUrl = 'http://172.20.10.7';
  final String serverUrl = 'http://172.20.10.7'; // macos
  //final String serverUrl = 'http://172.20.10.2; //เน็ตนิววววว
  //final String serverUrl = 'http://10.224.149.137;//เน็ตบักจา
  //final String serverUrl = 'http://172.20.10.2; //คอมปั๊บ
  //final String serverUrl = 'http://172.20.10.12; //คอมปั๊บเน็ตไม่เชื่อมสาย

  @override
  void initState() {
    super.initState();
    _setMaxBrightness();
    faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
    initCamera();
  }

  Rect _scaleRect({
    required Rect rect,
    required Size imageSize,
    required Size widgetSize,
  }) {
    final scaleX = widgetSize.width / imageSize.width;
    final scaleY = widgetSize.height / imageSize.height;

    return Rect.fromLTRB(
      rect.left * scaleX,
      rect.top * scaleY,
      rect.right * scaleX,
      rect.bottom * scaleY,
    );
  }

  Future<void> _setMaxBrightness() async {
    try {
      _previousBrightness = await ScreenBrightness().current;
      await ScreenBrightness().setScreenBrightness(1.0);
    } catch (e) {
      debugPrint("setMaxBrightness error: $e");
    }
  }

  Future<void> _restoreBrightness() async {
    try {
      if (_previousBrightness != null) {
        await ScreenBrightness().setScreenBrightness(_previousBrightness!);
      }
    } catch (e) {
      debugPrint("restoreBrightness error: $e");
    }
  }

  Future<void> initCamera() async {
    try {
      final cameras = await availableCameras();
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );

      _cameraController = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await _cameraController!.initialize();
      if (!mounted) return;

      setState(() {});

      _cameraController!.startImageStream((cameraImage) async {
        if (!isDetecting && capturedImage == null) {
          isDetecting = true;
          await detectFace(
            cameraImage,
            _cameraController!.description.sensorOrientation,
          );
          isDetecting = false;
        }
      });
    } catch (e) {
      debugPrint('initCamera error: $e');
    }
  }

  bool _isFaceFullyInsideCircle({
    required Rect faceRect,
    required Size screenSize,
  }) {
    final Offset circleCenter = Offset(screenSize.width / 2, screenSize.height / 2);
    final double radius = screenSize.width * 0.4;
    final double allowed = radius - (faceRect.width * 0.25);
    final double distance = (faceRect.center - circleCenter).distance;
    
    return distance <= allowed;
  }

  bool _isFaceLargeEnough({
    required Rect faceRect,
    required Size screenSize,
  }) {
    final double minFaceWidth = screenSize.width * 0.58;
    return faceRect.width >= minFaceWidth;
  }

  bool _isFaceTooLarge({
    required Rect faceRect,
    required Size screenSize,
  }) {
    final double maxFaceWidth = screenSize.width * 0.8;
    return faceRect.width > maxFaceWidth;
  }

  InputImage getInputImageFromCameraImage(CameraImage image, int rotation) {
    final bytes = image.planes.fold<List<int>>(
      <int>[],
      (previousValue, plane) => previousValue..addAll(plane.bytes),
    );

    return InputImage.fromBytes(
      bytes: Uint8List.fromList(bytes),
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: InputImageRotationValue.fromRawValue(rotation) ??
            InputImageRotation.rotation0deg,
        format: InputImageFormatValue.fromRawValue(image.format.raw) ??
            InputImageFormat.nv21,
        bytesPerRow: image.planes[0].bytesPerRow,
      ),
    );
  }

  Future<void> detectFace(CameraImage cameraImage, int rotation) async {
    if (_isCapturing) return;
    try {
      final inputImage = getInputImageFromCameraImage(cameraImage, rotation);
      final faces = await faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        if (_isRecording) {
          _shouldCancelAndPop = true;
          await _stopVideoRecording(success: false);
          return;
        }

        if (_stableStartTime != null || _faceIsInPosition) {
          setState(() {
            _stableStartTime = null;
            _faceIsInPosition = false;
            _feedbackMessage = "ใบหน้าให้อยู่ในกรอบ";
            pose_step = 0;
            _eyeClosedOnce = false;
          });
        }
        return;
      }

      final face = faces.first;
      final yaw = face.headEulerAngleY ?? 0;

      final imageSize = Size(
        cameraImage.width.toDouble(),
        cameraImage.height.toDouble(),
      );

      if (!mounted || _cameraKey.currentContext == null) return;
      final RenderBox box =
          _cameraKey.currentContext!.findRenderObject() as RenderBox;
      final Size previewSize = box.size;

      final Rect faceRect = _scaleRect(
        rect: face.boundingBox,
        imageSize: imageSize,
        widgetSize: previewSize,
      );

      final bool faceInsideCircle = _isFaceFullyInsideCircle(
        faceRect: faceRect,
        screenSize: previewSize,
      );
      final bool faceIsLargeEnough = _isFaceLargeEnough(
        faceRect: faceRect,
        screenSize: previewSize,
      );
      final bool faceIsTooLarge = _isFaceTooLarge(
        faceRect: faceRect,
        screenSize: previewSize,
      );

      final leftEye = face.leftEyeOpenProbability ?? 1.0;
      final rightEye = face.rightEyeOpenProbability ?? 1.0;

      bool eyesClosed = leftEye < 0.3 && rightEye < 0.3;
      bool poseOk = yaw.abs() < 8;
      if (pose_step == 0) {
        String newFeedback = _feedbackMessage;

        if (!faceInsideCircle) {
          newFeedback = "จัดใบหน้าให้อยู่ในกรอบ";
          _eyeClosedOnce = false;
        } else if (!faceIsLargeEnough || faceIsTooLarge) {
          newFeedback = "ขยับระยะให้ใบหน้าพอดีกรอบ";
          _eyeClosedOnce = false;
        }else if (!poseOk) {  
          newFeedback = "มองตรงหน่อย";
          _eyeClosedOnce = false;
        } else {
          if (eyesClosed) {
            _eyeClosedOnce = true;
            newFeedback = "ลืมตา";
          } else if (_eyeClosedOnce) {
            pose_step = 1;
            _stableStartTime = null;
            newFeedback = "มองตรงและนิ่ง";
            await _startVideoRecording();
          } else {
            newFeedback = "กรุณากระพริบตา";
          }
        }

        if (newFeedback != _feedbackMessage) {
          setState(() {
            _feedbackMessage = newFeedback;
          });
        }

        return;
      }

      if (_isRecording) {
        if (!faceInsideCircle ||
            !faceIsLargeEnough ||
            faceIsTooLarge ||
            !poseOk) {
          _shouldCancelAndPop = true;
          await _stopVideoRecording(success: false);
          return;
        }

        setState(() {
          _faceIsInPosition = true;
          _feedbackMessage = "อย่าขยับหน้า";
        });
        return;
      }

      if (!_isRecording) {
        pose_step = 0;
        _eyeClosedOnce = false;
        _stableStartTime = null;
        _lockedFaceWidth = null;
        setState(() {
          _faceIsInPosition = false;
          _feedbackMessage = "กรุณากระพริบตา";
        });
      }
    } catch (e) {
      debugPrint('detectFace error: $e');
      setState(() {
        _stableStartTime = null;
        _faceIsInPosition = false;
      });
    }
  }

  Future<void> _startVideoRecording() async {
    if (_cameraController == null || _isRecording) return;

    try {
      _shouldCancelAndPop = false;

      if (_cameraController!.value.isStreamingImages == false) {
        _cameraController!.startImageStream((cameraImage) async {
          if (!isDetecting && capturedImage == null) {
            isDetecting = true;
            await detectFace(
              cameraImage,
              _cameraController!.description.sensorOrientation,
            );
            isDetecting = false;
          }
        });
      }

      await _cameraController!.startVideoRecording();
      _isRecording = true;

      Future.delayed(const Duration(milliseconds: 2250), () async {
        if (mounted && _isRecording && !_shouldCancelAndPop) {
          await _stopVideoRecording(success: true);
        }
      });
    } catch (e) {
      debugPrint('_startVideoRecording error: $e');
    }
  }

  Future<void> _stopVideoRecording({required bool success}) async {
    if (_cameraController == null || !_isRecording) return;

    try {
      final XFile videoFile = await _cameraController!.stopVideoRecording();
      _isRecording = false;

      if (!mounted) return;

      if (!success) {
        try {
          final file = File(videoFile.path);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
        Navigator.pop(context);
        return;
      }

      _recordedVideo = videoFile;
      setState(() {
        _feedbackMessage = "กำลังประมวลผลใบหน้า...";
        _isUploading = true;
      });

      await _embeddingFromVideo(File(videoFile.path));
    } catch (e) {
      debugPrint('_stopVideoRecording error: $e');
      _isRecording = false;
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  Future<void> _embeddingFromVideo(File videoFile) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse("$serverUrl:5001/embedding_video"),);

      request.files.add(
        await http.MultipartFile.fromPath(
          'video',
          videoFile.path,
          contentType: MediaType('video', 'mp4'),
        ),
      );
      final response = await http.Response.fromStream(await request.send());

      if (!mounted) return;
      int code = response.statusCode;

      if (code != 200) {
        if (code == 422) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("ไม่พบใบหน้าในวิดีโอ กรุณาถ่ายใหม่"),
            ),
          );
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Server error ($code)")),
        );
        print("Server error ($code)");
        Navigator.pop(context);
        return;
      }

      final data = jsonDecode(response.body);

      if (data['duplicate'] == true) {
        final studentId = data['studentId'] as String?;
        setState(() {
          dup = true;
          dubId = studentId;
        });
        return;
      }

      if (data["duplicate"] == false &&
          data["mean_embedding"] != null &&
          data["embeddings"] != null) {
        final meanEmbedding = (data["mean_embedding"] as List)
            .map((e) => (e as num).toDouble())
            .toList();

        final embeddings = (data["embeddings"] as List)
            .map<List<double>>(
              (layer) =>
                  (layer as List).map((e) => (e as num).toDouble()).toList(),
            )
            .toList();

        final registerResponse = await http.post(
          Uri.parse("$serverUrl:5222/register"),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            ...widget.studentData,
            "embedding": embeddings,
            "mean_embedding": meanEmbedding,
          }),
        );
        
        if (registerResponse.statusCode != 200) {
          final err = jsonDecode(registerResponse.body);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err["status"] ?? "Register failed")),
          );

          Navigator.pop(context);
          return;
        }
        /* await _dbRef.child(widget.studentData['studentId']).set({
          ...widget.studentData,
          "embedding": embeddings,
          "mean_embedding": meanEmbedding,
        }); */


        /* await _sRef.child(widget.studentData['studentId']).set({
        ...widget.studentData,
        "embedding": embeddings,
        "mean_embedding": meanEmbedding,
      });   */

        /*Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => StudentApp()),
        (route) => false,
      );*/
        setState(() {
          success = true;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data["error"] ?? "ผิดพลาด")),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint("embeddingFromVideo error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("ผิดพลาดระหว่างประมวลผล")),
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    try {
      if (_cameraController?.value.isStreamingImages == true) {
        _cameraController?.stopImageStream();
      }
    } catch (_) {}
    faceDetector.close();
  _cameraController?.dispose();
  _restoreBrightness();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isUploading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                "กำลังตรวจสอบและบันทึกข้อมูล...",
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }
    if (success || dup) {
      final Widget icon = success
          ? const Icon(Icons.check_circle, color: Colors.green, size: 80)
          : const Icon(Icons.error, color: Colors.red, size: 80);

      final Widget text = success
          ? const Text(
              "ลงทะเบียนเสร็จสิ้น",
              style: TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            )
          : Text(
              "ลงทะเบียนไม่สำเร็จ\nใบหน้าถูกลงทะเบียนแล้วโดย $dubId",
              style: const TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            );

      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(height: 16),
              text,
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const AuthGate()),
                    (_) => false,
                  );
                },
                child: const Text("กลับไปหน้าหลัก"),
              ),
            ],
          ),
        ),
      );
    }

    if (_cameraController == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_cameraController!.value.isInitialized ||
        _cameraController!.value.hasError) {
      return Scaffold(
        body: Center(
          child: Text(
            'กล้องมีปัญหา: ${_cameraController!.value.errorDescription ?? ''}',
          ),
        ),
      );
    }

    Widget _buildCameraPreview() {
      final controller = _cameraController!;
      final previewSize = controller.value.previewSize!;
      final previewAspectRatio = previewSize.height / previewSize.width;

      return Center(
        child: AspectRatio(
          aspectRatio: previewAspectRatio,
          child: CameraPreview(controller),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("ถ่ายวิดีโอใบหน้า")),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            key: _cameraKey,
            child: _buildCameraPreview(),
          ),
          CustomPaint(
            painter: FaceOverlayPainter(isFaceInPosition: _faceIsInPosition),
          ),
          Positioned(
            top: 80,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    _feedbackMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FaceOverlayPainter extends CustomPainter {
  final bool isFaceInPosition;

  FaceOverlayPainter({required this.isFaceInPosition});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width * 0.37;

    final fullScreenPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final circlePath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));

    final pathWithHole = Path.combine(
      PathOperation.difference,
      fullScreenPath,
      circlePath,
    );

    canvas.drawPath(
      pathWithHole,
      Paint()..color = Colors.white,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = isFaceInPosition ? Colors.green : Colors.red
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
  }

  @override
  bool shouldRepaint(covariant FaceOverlayPainter oldDelegate) {
    return oldDelegate.isFaceInPosition != isFaceInPosition;
  }
}

class EmbeddingResult {
  final List<List<double>>? embeddings;
  final List<double>? meanEmbedding;
  final bool isDuplicate;
  final String? duplicateStudentId;
  final String? errorMessage;

  EmbeddingResult({
    this.embeddings,
    this.meanEmbedding,
    this.isDuplicate = false,
    this.duplicateStudentId,
    this.errorMessage,
  });
}
