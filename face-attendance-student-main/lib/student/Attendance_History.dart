import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

class AttendanceHistoryPage extends StatelessWidget {
  final String subjectId;
  final String secId; 
  final String subjectName;
  final String studentId;
  final String studentName;
  final int subjectYear;
  final int subjectSemester;

  const AttendanceHistoryPage({
    super.key,
    required this.subjectId,
    required this.secId, 
    required this.subjectName,
    required this.studentId,
    required this.studentName,
    required this.subjectYear,
    required this.subjectSemester,
  });

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref(
        'students/$studentId/subjects/$subjectYear/$subjectSemester/$subjectId/$secId/attendanceHistory');
        
    return Scaffold(
      appBar: AppBar(
        title: const Text('ประวัติการเช็คชื่อ'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Column(
                children: [
                  Text(
                    '$subjectId ($secId)', 
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subjectName,
                    style: const TextStyle(fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: StreamBuilder<DatabaseEvent>(
                stream: ref.onValue,
                builder: (context, snapshot) {
                  if (!snapshot.hasData ||
                      snapshot.data!.snapshot.value == null) {
                    return const Center(
                        child: Text('ยังไม่มีข้อมูลการเช็คชื่อ'));
                  }

                  final rawData = snapshot.data!.snapshot.value;
                  Map<dynamic, dynamic> raw = {};

                  if (rawData is Map) {
                    raw = Map<dynamic, dynamic>.from(rawData);
                  } else if (rawData is List) {
                    for (int i = 0; i < rawData.length; i++) {
                      if (rawData[i] != null) {
                        raw[i.toString()] = rawData[i];
                      }
                    }
                  } else {
                    return const Center(child: Text('รูปแบบข้อมูลไม่ถูกต้อง'));
                  }

                  final int totalDays = raw.length;
                  final List<Map<String, dynamic>> records = [];

                  raw.forEach((date, value) {
                    if (value is Map) {
                      records.add({
                        'date': date.toString(),
                        'status': value['status'],
                        'time': value['in'],
                      });
                    } else {
                      records.add({
                        'date': date.toString(),
                        'status': 'absent',
                        'time': null,
                      });
                    }
                  });

                  if (records.isEmpty) {
                    return const Center(
                        child: Text('ยังไม่มีข้อมูลการเช็คชื่อ'));
                  }

                  records.sort((a, b) => a['date'].compareTo(b['date']));

                  double score = 0;

                  for (var r in records) {
                    if (r['status'] == 'present') {
                      score += 1;
                    } else if (r['status'] == 'late') {
                      score += 0.5;
                    }
                  }

                  final int absentDays =
                      records.where((e) => e['status'] == 'absent').length;
                  final int lateDays =
                      records.where((e) => e['status'] == 'late').length;
                  final double percent =
                      totalDays == 0 ? 0 : (score / totalDays) * 100;
                  final bool canTakeExam = percent >= 80;

                  final String examText =
                      canTakeExam ? 'มีสิทธิ์สอบ' : 'ไม่มีสิทธิ์สอบ';

                  final Color examColor =
                      canTakeExam ? Colors.green : Colors.red;
                  final Color progressColor =
                      percent >= 80 ? Colors.green : Colors.red;

                  return SingleChildScrollView(
                    child: Column(
                      children: [
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('วันที่')),
                                  DataColumn(label: Text('สถานะ')),
                                  DataColumn(label: Text('เวลา')),
                                ],
                                rows: records.map((e) {
                                  DateTime? dt;
                                  if (e['time'] != null) {
                                    dt = DateTime.tryParse(e['time'].toString());
                                  }
                                  return DataRow(cells: [
                                    DataCell(
                                      Builder(
                                        builder: (_) {
                                          try {
                                            final parsedDate = DateTime.parse(e['date']);
                                            return Text(
                                              '${parsedDate.day.toString().padLeft(2, '0')}-'
                                              '${parsedDate.month.toString().padLeft(2, '0')}-'
                                              '${parsedDate.year}',
                                            );
                                          } catch (err) {
                                            return Text(e['date']);
                                          }
                                        },
                                      ),
                                    ),
                                    DataCell(Text(
                                      e['status'] == 'present'
                                          ? 'เข้าเรียน'
                                          : e['status'] == 'late'
                                              ? 'มาสาย'
                                              : 'ขาดเรียน',
                                      style: TextStyle(
                                        color: e['status'] == 'present'
                                            ? Colors.green
                                            : e['status'] == 'late'
                                                ? Colors.orange
                                                : Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    )),
                                    DataCell(
                                      dt != null
                                          ? Text(
                                              '${dt.hour.toString().padLeft(2, '0')}:'
                                              '${dt.minute.toString().padLeft(2, '0')} น.',
                                            )
                                          : const Text('-'),
                                    ),
                                  ]);
                                }).toList(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'สถิติการเข้าเรียน',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${score.toStringAsFixed(1)} / $totalDays',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'ขาดเรียน $absentDays ครั้ง / เข้าสาย $lateDays ครั้ง / เข้าเรียนคิดเป็น ${percent.toInt()}%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.red.shade700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: percent / 100),
                                  duration: const Duration(milliseconds: 800),
                                  builder: (context, value, _) {
                                    return LinearProgressIndicator(
                                      value: value,
                                      minHeight: 8,
                                      backgroundColor: Colors.grey.shade300,
                                      color: progressColor,
                                      borderRadius: BorderRadius.circular(8),
                                    );
                                  },
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      canTakeExam
                                          ? Icons.check_circle
                                          : Icons.cancel,
                                      color: examColor,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      examText,
                                      style: TextStyle(
                                        color: examColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}