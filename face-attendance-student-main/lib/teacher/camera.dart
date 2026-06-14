import 'dart:developer';

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;

import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CheckState {
  idle,
  detecting,
  processing,
  confirm,
  liveness,
  success,
  cooldown,
  manual
}

enum LivenessAction {
  blink,     
  nod,       
  smile,     
  turnLeft,  
  turnRight,
}

extension LivenessLabel on LivenessAction {
  String get label {
    switch (this) {
      case LivenessAction.blink:     return "กระพริบตา";
      case LivenessAction.nod:       return "พยักหน้า";
      case LivenessAction.smile:     return "ยิ้ม";
      case LivenessAction.turnLeft:  return "หันหน้าไปทางซ้าย";
      case LivenessAction.turnRight: return "หันหน้าไปทางขวา";
    }
  }
}

class CameraAttendancePage extends StatefulWidget {
  final String subjectId;
  final String secId; 
  final int subjectYear;
  final int subjectSemester;
  final TimeOfDay? late;

  const CameraAttendancePage({
    super.key,
    required this.subjectId,
    required this.secId, 
    required this.subjectYear,
    required this.subjectSemester,
    required this.late,
  });

  @override
  State<CameraAttendancePage> createState() => _CameraAttendancePageState();
}

class _CameraAttendancePageState extends State<CameraAttendancePage> {
  CameraController? _controller;
  bool _cameraDisposed = false;
  bool _cameraReady = false;

  late FaceDetector _faceDetector;
  late InputImageRotation _rotation;
  double? _previousBrightness;

  CheckState _state = CheckState.idle;
  String _status = "กำลังเปิดกล้อง...";

  bool _busy = false;
  bool _waitingServer = false;

  final List<Uint8List> _faceBatch = [];
  final int batchOfFace = 5;
  bool _sessionLocked = false;
  bool _decisionDone = false;
  bool _initialized = false;

  String? deviceId;
  String? _candidateId;
  double? _candidateSim;
  String? _candidateName;

  bool _manualMode = false;

  http.Client? _client;
  bool _streamStopping = false;

  List<Face> _faces = [];

  List<LivenessAction> _livenessQueue = [];
  int  _livenessIndex      = 0;
  bool _livenessStepLocked = false; // กันการ trigger ซ้ำในท่าเดียว

  bool   _blinkWasOpen = false;
  double _nodBaseY     = 0;
  bool   _nodBaseSet   = false;

  String _currentStudentStatus = '';
  
  //final String serverUrl = 'http://172.20.10.2:5111'; //คอมปั๊บเน็ตเชื่อมสาย
  //final String serverUrl = 'http://172.20.10.12:5111'; //คอมปั๊บเน็ตไม่เชื่อมสาย
  final String serverUrl = "http://172.20.10.7:5111"; // เน็ตปั๊บ macos
  //final String serverUrl = "http://10.224.149.137:5111"; // เน็ตบักจา
  //final String serverUrl = "http://10.224.149.5:5112";

  @override
  void initState() {
    super.initState();
    _setMaxBrightness();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        minFaceSize: 0.3,
        enableClassification: true,
      ),
    );
    _initialize();
  }

  Future<void> _initialize() async {
    final device = await _getDeviceId();
    if (!mounted) return;
    setState(() {
      deviceId = device;
    });

    await _initCamera();
    await _startCheck();

    if (!mounted) return;
    setState(() {
      _cameraReady = true;
    });
  }

  @override
  void dispose() {
    _streamStopping = true;
    _cameraDisposed = true;
    _restoreBrightness();
    _controller?.dispose();
    _controller = null;
    _faceDetector.close();
    super.dispose();
  }

  Future<String> _getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    String? deviceId = prefs.getString('device_id');

    if (deviceId == null) {
      deviceId = const Uuid().v4();
      await prefs.setString('device_id', deviceId);
    }
    return deviceId;
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    final front = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
    );

    _rotation = InputImageRotationValue.fromRawValue(
          front.sensorOrientation,
        ) ??
        InputImageRotation.rotation0deg;

    _controller = CameraController(
      front,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    await _controller!.initialize();

    _state = CheckState.detecting;

    await _controller!.startImageStream(_onFrame);
    setState(() {});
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

  Future<void> _startCheck() async {
    try {
      String? lateTime;
      await http.post(
        Uri.parse("$serverUrl/stop_check"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "device_id": deviceId,
          "year": widget.subjectYear,
          "semester": widget.subjectSemester,
          "sec_id": widget.secId 
        }),
      );

      if (widget.late != null) {
        lateTime = "${widget.late!.hour.toString().padLeft(2, '0')}:${widget.late!.minute.toString().padLeft(2, '0')}";
      }
      
      final res = await http.post(
        Uri.parse("$serverUrl/start_check"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "subject_id": widget.subjectId,
          "sec_id": widget.secId, 
          "late": widget.late?.format(context),
          "device_id": deviceId,
          "year": widget.subjectYear,
          "semester": widget.subjectSemester
        }),
      );
      print("START_CHECK response: ${res.body}");
    } catch (e) {
      print("START_CHECK error: $e");
    }
  }

  double blurScore(img.Image image) {
    final gray = img.grayscale(image);
    double sum = 0, sumSq = 0;
    int count = 0;

    for (int y = 1; y < gray.height - 1; y++) {
      for (int x = 1; x < gray.width - 1; x++) {
        double c = img.getLuminance(gray.getPixel(x, y)).toDouble();
        double l = img.getLuminance(gray.getPixel(x - 1, y)).toDouble();
        double r = img.getLuminance(gray.getPixel(x + 1, y)).toDouble();
        double u = img.getLuminance(gray.getPixel(x, y - 1)).toDouble();
        double d = img.getLuminance(gray.getPixel(x, y + 1)).toDouble();

        final double lap = (l + r + u + d - 4 * c).abs();

        sum += lap;
        sumSq += lap * lap;
        count++;
      }
    }

    final mean = sum / count;
    return (sumSq / count) - mean * mean;
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_streamStopping) return;
    if (_manualMode) return;
    if (_sessionLocked) return;
    if (_busy || _waitingServer) return;
    if (_state != CheckState.detecting) return;
    _busy = true;
    try {
      final inputImage = _toInputImage(image);
      final faces = await _faceDetector.processImage(inputImage);

      if (!mounted) return;
      if (faces.isEmpty) {
        _update("เชิญคนต่อไป");
        return;
      }

      final face = faces.first;
      final bbox = face.boundingBox;
      if (bbox.left <= 10 ||
          bbox.top <= 10 ||
          bbox.right >= image.width - 10 ||
          bbox.bottom >= image.height - 10) {
        return _update("");
      }

      final yaw = face.headEulerAngleY ?? 0;
      if (yaw.abs() > 8) return _update("");

      final plane = image.planes.first;

      final img.Image full = img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: plane.bytes.buffer,
        order: img.ChannelOrder.bgra,
      );

      final faceRegion = img.copyCrop(
        full,
        x: bbox.left.toInt(),
        y: bbox.top.toInt(),
        width: bbox.width.toInt(),
        height: bbox.height.toInt(),
      );
      final thumbnail = img.copyResize(faceRegion,
          width: 100, interpolation: img.Interpolation.linear);

      final blur = blurScore(thumbnail);
      if (blur < 100) return _update("");

      final jpeg = await convertFrameToJpg(image);
      _faceBatch.add(jpeg);
      if (_faceBatch.length < 5) {/////////////////////////////
        return;
      }

      _waitingServer = true;
      _sessionLocked = true;
      _state = CheckState.processing;
      _update("กรุณารอสักครู่");
      await _sendBatchToServer(_faceBatch);
    } catch (e) {
      debugPrint(e.toString());
      _reset();
    } finally {
      _busy = false;
    }
  }

  Future<void> _sendBatchToServer(List<Uint8List> images) async {
    if (_manualMode) return;
    try {
      _client = http.Client();

      final req = http.MultipartRequest(
        "POST",
        Uri.parse("$serverUrl/frame"),
      );
      req.fields['device_id'] = deviceId!;
      for (int i = 0; i < images.length; i++) {
        req.files.add(
          http.MultipartFile.fromBytes(
            "images",
            images[i],
            filename: "face_$i.jpg",
          ),
        );
      }
      
      final res = await _client!.send(req);
      
      final body = await res.stream.bytesToString();
      if (_manualMode) return;
      final json = jsonDecode(body);

      if (!mounted) return;
      _handleServerResponse(json);
    } catch (e) {
      _update("เชื่อมต่อ server ไม่ได้");
      _reset();
    }
  }

  void _handleServerResponse(Map<String, dynamic> json) {
    if (_manualMode) return;
    switch (json["status"]) {
      case "unknown":
        _sessionLocked = true;
        _decisionDone = true;
        _update("");
        Future.delayed(const Duration(seconds: 2), _reset);
        break;

      case "cooldown":
        _sessionLocked = true;
        _state = CheckState.cooldown;
        _update("กรุณารอสักครู่");
        Future.delayed(const Duration(seconds: 1), _reset);
        break;

      case "present":
        _candidateId = json["student_id"];
        _candidateName = json["name"];
        _sessionLocked = true;
        _state = CheckState.success;
        _update("รหัส $_candidateId \n$_candidateName \nเช็คชื่อสำเร็จ");
        Future.delayed(const Duration(seconds: 2), _reset);
        break;

      case "late":
        _candidateId = json["student_id"];
        _candidateName = json["name"];
        _sessionLocked = true;
        _state = CheckState.success;
        _update("รหัส $_candidateId \n$_candidateName \nเข้าสาย");
        Future.delayed(const Duration(seconds: 2), _reset);
        break;

      case "checkOut":
        _sessionLocked = true;
        _state = CheckState.success;
        _candidateId = json["student_id"];
        _candidateName = json["name"];
        _update("รหัส $_candidateId \n$_candidateName \nเช็คชื่อออกห้องเรียนเรียบร้อย");
        Future.delayed(const Duration(seconds: 2), _reset);
        break;
    
      case "withDraw":
        _sessionLocked = true;
        _state = CheckState.success;
        _candidateId = json["student_id"];
        _candidateName = json["name"];
        _update("รหัส $_candidateId \n$_candidateName ถอนรายวิชานี้ไปแล้ว");
        Future.delayed(const Duration(seconds: 2), _reset);
        break;

      case "candidate":
        _sessionLocked = true;
        _candidateId   = json["student_id"];
        _candidateSim  = (json["similarity"] as num).toDouble();
        _candidateName = json["name"];
        _startLiveness(json["status"]); 
        break;

      case "candidate_has_check":
        _sessionLocked = true;
        _candidateId   = json["student_id"];
        _candidateSim  = (json["similarity"] as num).toDouble();
        _candidateName = json["name"];
        _startLiveness(json["status"]); 
        break;

      case "who":
        _sessionLocked = true;
        _state = CheckState.success;
        _candidateId = json["student_id"];
        _candidateName = json["name"];
        _update("รหัส $_candidateId \n$_candidateName ไม่ได้ลงทะเบียนในวิชานี้");
        Future.delayed(const Duration(seconds: 2), _reset);
        break;

      default:
        _update("");
        _reset();
    }
  }

  void _startLiveness(String studentStatus) {
    final all = List<LivenessAction>.from(LivenessAction.values)..shuffle();
    _livenessQueue      = all.take(2).toList();
    _livenessIndex      = 0;
    _livenessStepLocked = false;
    _resetActionState();

    _currentStudentStatus = studentStatus;

    setState(() {
      _state = CheckState.liveness;
      _status = _livenessQueue[0].label;
    });

    
    _stopStream().then((_) {
      _resumeStream((image) => _onLivenessFrame(image, studentStatus));
    });
  }
  Future<void> _onLivenessFrame(CameraImage image,String studentStatus) async {
    if (_streamStopping) return;
    if (_state != CheckState.liveness) return;
    if (_busy || _livenessStepLocked) return;

    _busy = true;
    try {
      final faces = await _faceDetector.processImage(_toInputImage(image));
      if (faces.isEmpty) { _busy = false; return; }

      final face   = faces.first;
      final action = _livenessQueue[_livenessIndex];
      final done   = _checkAction(face, action);

      if (done) {
        _livenessStepLocked = true; 
        await _stopStream();
        await _nextLivenessStep(studentStatus);
      }
    } catch (e) {
      debugPrint("liveness error: $e");
    } finally {
      _busy = false;
    }
  }

  bool _checkAction(Face face, LivenessAction action) {
    switch (action) {
      case LivenessAction.blink:
        final l = face.leftEyeOpenProbability  ?? 1.0;
        final r = face.rightEyeOpenProbability ?? 1.0;
        if (l > 0.7 && r > 0.7) _blinkWasOpen = true;
        if (_blinkWasOpen && l < 0.3 && r < 0.3) return true;
        return false;

      case LivenessAction.nod:
        final pitch = face.headEulerAngleX ?? 0;
        if (!_nodBaseSet && pitch.abs() < 5) {
          _nodBaseY  = pitch;
          _nodBaseSet = true;
        }
        return _nodBaseSet && (pitch - _nodBaseY) < -15;

      case LivenessAction.smile:
        return (face.smilingProbability ?? 0) > 0.75;

      case LivenessAction.turnLeft:
        return (face.headEulerAngleY ?? 0) < -20;

      case LivenessAction.turnRight:
        return (face.headEulerAngleY ?? 0) > 20;
    }
  }

  Future<void> _nextLivenessStep(String studentStatus) async {
    _livenessIndex++;

    if (_livenessIndex >= _livenessQueue.length) {
      if (!mounted) return;
      if (studentStatus == 'candidate'){
        setState(() {
        _state  = CheckState.confirm;
        _status = "คุณคือ $_candidateName\nรหัส $_candidateId ใช่หรือไม่";
      });
      }else if (studentStatus == 'candidate_has_check'){
        setState(() {
        _state  = CheckState.confirm;
        _status = "คุณคือ $_candidateName\nรหัส $_candidateId ใช่หรือไม่\nคุณต้องการเช็คชื่อออกจากห้องเรียนใช่ไหม";
      });
      }
      
    } else {
      _resetActionState();
      _livenessStepLocked = false;

      if (!mounted) return;
      setState(() => _status = _livenessQueue[_livenessIndex].label);

      await _resumeStream((image) => _onLivenessFrame(image, studentStatus));
    }
  }

  Future<void> _resumeStream(Future<void> Function(CameraImage) handler) async {
    _streamStopping = false;
    _busy           = false;
    try {
      if (_controller != null && !_controller!.value.isStreamingImages) {
        await _controller!.startImageStream(handler);
      }
    } catch (e) {
      debugPrint("resumeStream error: $e");
    }
  }
  Future<void> _stopStream() async {
    _streamStopping = true;
    await Future.delayed(const Duration(milliseconds: 120));
    try {
      if (_controller != null && _controller!.value.isStreamingImages) {
        await _controller!.stopImageStream();
      }
    } catch (_) {}
  }

  void _resetActionState() {
    _blinkWasOpen = false;
    _nodBaseY     = 0;
    _nodBaseSet   = false;
  }

  Future<void> _stopStreamIfRunning() async {
    try {
      _streamStopping = true;
      await Future.delayed(const Duration(milliseconds: 100));
      if (_controller != null &&
          _controller!.value.isStreamingImages) {
        await _controller!.stopImageStream();
      }
    } catch (_) {}
  }

  Future<void> _confirm() async {
    try {
      final res = await http.post(
        Uri.parse("$serverUrl/confirm"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "student_id": _candidateId,
          "similarity": _candidateSim,
          "device_id": deviceId,
          "sec_id": widget.secId 
        }),
      );

      if (!mounted) return;

      final json = jsonDecode(res.body);
      _handleServerResponse(json);
    } catch (e) {
      debugPrint("confirmAttendance error: $e");
      if (mounted) _reset();
    }
  }

  Future<void> _manualCheckAttendance(id) async {
    _waitingServer = true;
    _sessionLocked = true;
    _state = CheckState.processing;
    _update("กรุณารอสักครู่");

    try {
      final req = await http.post(
        Uri.parse("$serverUrl/manualCheck"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "student_id": id, 
          "device_id": deviceId,
          "subject_id": widget.subjectId, 
          "sec_id": widget.secId,         
          "year": widget.subjectYear,
          "semester": widget.subjectSemester
        }),
      );
      final json = jsonDecode(req.body);
      if (!mounted) return;
      _handleServerResponse(json);
    } catch(e) {
      debugPrint("manualCheckAttendance error: $e");
      if (mounted) _reset();
    }
  }

  void _reset() async {
    if (!mounted) return;
    setState(() {
      _streamStopping = false;
      _faceBatch.clear();
      _waitingServer = false;
      _sessionLocked = false;
      _busy = false;
      _state = CheckState.detecting;
      _status = "";
    });
    try {
      if (_controller != null && !_controller!.value.isStreamingImages) {
        await _controller!.startImageStream(_onFrame);
      } 
    } catch (e) {
      debugPrint("Reset camera stream error: $e");
    }
  }

  InputImage _toInputImage(CameraImage image) {
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(
          image.width.toDouble(),
          image.height.toDouble(),
        ),
        rotation: _rotation,
        format: InputImageFormat.bgra8888,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  void _update(String text) {
    if (!mounted) return;
    setState(() => _status = text);
  }

  Future<Uint8List> convertFrameToJpg(CameraImage image) async {
    final plane = image.planes.first;

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      plane.bytes,
      image.width,
      image.height,
      ui.PixelFormat.bgra8888,
      (ui.Image img) => completer.complete(img),
      rowBytes: plane.bytesPerRow,
    );

    final ui.Image uiImage = await completer.future;

    final byteData =
        await uiImage.toByteData(format: ui.ImageByteFormat.rawRgba);

    final img.Image converted = img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: byteData!.buffer,
      order: img.ChannelOrder.rgba,
    );

    return Uint8List.fromList(
      img.encodeJpg(converted, quality: 95),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_cameraReady) {
      return const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          _buildCamera(),
          Positioned(
            top: 40,
            left: 16,
            child: IconButton(
                  icon: const Icon(Icons.close, color: ui.Color.fromARGB(255, 67, 67, 67), size: 32),
                  onPressed: () async {
                    try {
                      await _stopStreamIfRunning();
                    } catch (_) {}
                    try {
                      await http.post(
                        Uri.parse("$serverUrl/stop_check"),
                        headers: {"Content-Type": "application/json"},
                        body: jsonEncode({
                          "device_id": deviceId,
                          "year": widget.subjectYear,
                          "semester": widget.subjectSemester,
                          "sec_id": widget.secId 
                        }),
                      );
                    } catch (e) {
                      debugPrint("stop_check error: $e");
                    }
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  }),
          ),
          _buildManualCheckButton(),
          _buildStatus(),
          _buildConfirmButtons()
        ],
      ),
    );
  }

  Widget _buildCamera() {
    if (_state == CheckState.confirm || _state == CheckState.manual){
      return Container(
        color: Colors.black,
      );
    }

    if (_cameraDisposed ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final previewSize = _controller!.value.previewSize!;
    final previewAspectRatio = previewSize.height / previewSize.width;

    return Center(
      child: AspectRatio(
        aspectRatio: previewAspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(_controller!),
            Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white,
                  width: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualCheckButton() {
    if (_state == CheckState.confirm) {
      return const SizedBox.shrink();
    }
    return Positioned(
      top: 40,
      right: 16,
      child: ElevatedButton.icon(
        icon: const Icon(Icons.check),
        label: const Text('Manual'),
        onPressed: () async {
          if (_manualMode) return;
          _client?.close();
          _client = null;

          _manualMode = true;
          _waitingServer = false;
          _sessionLocked = false;
          _busy = false;
          _faceBatch.clear();

          try {
            await _stopStreamIfRunning();
            if (mounted) {
              setState(() {
                _state = CheckState.manual;
              });
            }

            final studentId = await _buildManualCheck();

            _manualMode = false;

            if (studentId != null && studentId.isNotEmpty) {
              await _manualCheckAttendance(studentId);
            } else {
              _reset();
            }
          } catch (e) {
            _manualMode = false;
            _reset();
          }
        },
      ),
    );
  }

  Widget _buildStatus() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: 200,
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Colors.white,
        ),
        child: Text(
          _status,
          textAlign: TextAlign.start,
          style: const TextStyle(
            color: Colors.black,
            fontSize: 22,
            fontWeight: FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmButtons() {
    if (_state != CheckState.confirm) return const SizedBox.shrink();

    return Positioned(
        bottom: 20,
        left: 20,
        right: 20,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.check, color: Colors.green, size: 28),
              label: const Text('ใช่'),
              onPressed: _confirm,
            ),
            ElevatedButton.icon(
                icon: const Icon(Icons.close, color: Colors.red,size: 28),
                label: const Text('ไม่'),
                onPressed: () {
                  _buildManualCheck();
                }
            ),
            ElevatedButton(
              child: const Text("ยกเลิก"),
              onPressed: () {
                _reset();
              },
            ),
          ],
        ));
  }

   Future<String?> _buildManualCheck() async {
    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        final TextEditingController _studentIdController =
            TextEditingController();

        return AlertDialog(
          title: const Text("กรอกรหัสนักศึกษาเพื่อเช็คชื่อ"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _studentIdController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "รหัสนักศึกษา",
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              child: const Text("ยกเลิก", style: TextStyle(color: Colors.red)),
              onPressed: () {
                Navigator.pop(context, null); 
              },
            ),
            TextButton(
              child: const Text("เช็คชื่อ"),
              onPressed: () {
                String id = _studentIdController.text.trim();

                if (id.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("กรุณากรอกรหัสนักศึกษา")),
                  );
                  return;
                }
                
                Navigator.pop(context, id); 
              },
            ),
          ],
        );
      },
    );
  }
}