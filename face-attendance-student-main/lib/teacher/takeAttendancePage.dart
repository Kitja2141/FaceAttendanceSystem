import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'camera.dart';
import 'package:firebase_database/firebase_database.dart';

class TakeAttendancePage extends StatefulWidget {
  final Map<String, dynamic> subject;

  const TakeAttendancePage({Key? key, required this.subject}) : super(key: key);

  @override
  State<TakeAttendancePage> createState() => _TakeAttendancePageState();
}

class _TakeAttendancePageState extends State<TakeAttendancePage> {
  TimeOfDay? late;

  String _statusMessage = 'พร้อมเริ่มการเช็คชื่อ';
  bool _canStart = false;
  bool _canEnd = false;
  bool _isLoading = true;
  String _status = "none";
  String? today;
  late final DatabaseReference _subjectRef;

  //final String serverUrl = 'http://172.20.10.2:5111'; //คอมปั๊บเน็ตเชื่อมสาย
  //final String serverUrl = 'http://172.20.10.12:5111'; //คอมปั๊บเน็ตไม่เชื่อมสาย
  final String serverUrl = "http://172.20.10.7:5111"; // เน็ตปั๊บ macos
  //final String serverUrl = "http://10.224.149.137:5111"; // เน็ตบักจา
  //final String serverUrl = "http://10.224.149.5:5111";

  @override
  void initState() {
    super.initState();
    final subjectId = widget.subject['subjectId'];
    final secId = widget.subject['secId']; 
    final year = widget.subject['year'];
    final semester = widget.subject['semester'];
    final now = DateTime.now();
    today =  "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    
    _subjectRef = FirebaseDatabase.instance
        .ref('subject/$year/$semester/$subjectId/$secId/attendanceHistory/$today');

    _subjectRef.child("status").onValue.listen((event) {
      String status = event.snapshot.value?.toString() ?? "none";

      if (mounted) {
        setState(() {
          if (status == "none") {
            _canStart = true;
            _canEnd = false;
          } else if (status == "on-going") {
            _canStart = true;
            _canEnd = true;
          } else if (status == "close") {
            _canStart = false;
            _canEnd = false;
          }
          _isLoading = false;
        });
      }
    });
  }

  void _showSnackBar(String message, Color backgroundColor) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
      ),
    );
  }

  Future<void> _endClass() async {
    final subjectId = widget.subject['subjectId'];
    final secId = widget.subject['secId']; 
    final year = widget.subject['year'];
    final semester = widget.subject['semester'];

    try {
      final response = await http.post(
        Uri.parse("$serverUrl/end_class"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "subject_id": subjectId,
          "sec_id": secId, 
          "year": year,
          "semester": semester
        }),
      );

      if (response.statusCode == 200) {
        _showSnackBar("จบคาบเรียบร้อย", Colors.green);
        setState(() {
          _statusMessage = "จบคาบแล้ว";
        });
      } else {
        _showSnackBar("เกิดข้อผิดพลาด", Colors.red);
      }
    } catch (e) {
      _showSnackBar("เชื่อมต่อ server ไม่ได้", Colors.red);
    }
  }

  void _showCupertinoTimePicker() {
  DateTime? tempPickedTime;
  final DateTime now = DateTime.now();
  final DateTime initialDateTime = DateTime(
    now.year,
    now.month,
    now.day,
    late?.hour ?? now.hour,
    late?.minute ?? now.minute,
  );
  final DateTime validInitialDateTime = initialDateTime.isBefore(now)
      ? DateTime(now.year, now.month, now.day, now.hour, now.minute)
      : initialDateTime;

  showModalBottomSheet(
    context: context,
    builder: (BuildContext builder) {
      return Container(
        height: 250,
        color: Colors.white,
        child: Column(
          children: [
            CupertinoButton(
              child: const Text('ยืนยัน'),
              onPressed: () {
                Navigator.pop(context);
                if (tempPickedTime != null) {
                  setState(() {
                    late = TimeOfDay.fromDateTime(tempPickedTime!);
                  });
                }
              },
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: true,
                initialDateTime: validInitialDateTime,
                minimumDate: DateTime(
                  now.year,
                  now.month,
                  now.day,
                  now.hour,
                  now.minute,
                ),
                maximumDate: DateTime(
                  now.year,
                  now.month,
                  now.day,
                  23,
                  59,
                ),
                onDateTimeChanged: (DateTime newDateTime) {
                  tempPickedTime = newDateTime;
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

  Widget _buildTimePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'กำหนดเวลาเช็คชื่อถึง',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _showCupertinoTimePicker,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SafeArea(
              top: true,
              bottom: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    late == null
                        ? 'เลือกเวลา'
                        : '${late!.hour.toString().padLeft(2, '0')}:${late!.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const Icon(Icons.access_time, color: Colors.grey),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final String subjectName = widget.subject['subjectName'] ?? 'N/A';
    final String subjectId = widget.subject['subjectId'] ?? 'N/A';
    final String secId = widget.subject['secId'] ?? 'N/A'; 
    final int subjectYear = widget.subject['year'] ?? 0;
    final int subjectSemester = widget.subject['semester'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('เช็คชื่อวิชา: $subjectName'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'รหัสวิชา: $subjectId  (กลุ่มเรียน: $secId)', 
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const SizedBox(height: 20),
              Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 40),
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTimePicker(),
                    const SizedBox(height: 30),
                    ElevatedButton(
                      onPressed: _canStart
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CameraAttendancePage(
                                    subjectId: subjectId,
                                    secId: secId, 
                                    subjectYear: subjectYear,
                                    subjectSemester: subjectSemester,
                                    late: late,
                                  ),
                                ),
                              );
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _canStart ? Colors.green : Colors.grey,
                      ),
                      child: const Text("เริ่มเช็คชื่อ"),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _canEnd ? _confirmEndClass : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _canEnd ? Colors.red : Colors.grey,
                      ),
                      child: const Text("จบคาบ"),
                    )
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmEndClass() async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("ยืนยันการจบคาบ"),
          content: const Text("คุณต้องการจบคาบเรียนใช่หรือไม่?"),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("ยกเลิก"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _endClass();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text("ยืนยัน"),
            ),
          ],
        );
      },
    );
  }
}