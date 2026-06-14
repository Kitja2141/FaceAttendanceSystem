import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

class RegisterCourse extends StatefulWidget {
  final Map studentData;

  const RegisterCourse({
    super.key,
    required this.studentData,
  });

  @override
  State<RegisterCourse> createState() => _RegisterCourseStudentPageState();
}

class _RegisterCourseStudentPageState extends State<RegisterCourse> {
  late DatabaseReference _subjectRef;
  DatabaseReference? _studentSubjectsRef;
  late String studentUid;
  String _searchText = '';
  static const Color color1 = Color(0xFFfefefe);
  static const Color color2 = Color(0xFF037266);
  static const Color color3 = Color(0xFFc6e0dd);
  static const Color color4 = Color(0xFF40978e);
  static const Color color5 = Color(0xFF85bcb6);

  @override
  void initState() {
    super.initState();
    _subjectRef = FirebaseDatabase.instance.ref('subjectList');

    studentUid = (widget.studentData['studentId'] ??
            widget.studentData['StudentId'] ??
            '')
        .toString();

    if (studentUid.isNotEmpty) {
      _studentSubjectsRef =
          FirebaseDatabase.instance.ref('students/$studentUid/subjects');
    }
  }

  Future<void> _handleRegistrationAction({
    required Map<String, dynamic> subjectInfo,
  }) async {
    final studentProfile = widget.studentData;
    final subject_year = subjectInfo['year'];
    final subject_semester = subjectInfo['semester'];
    final subjectId = subjectInfo['subjectId'];
    final secId = subjectInfo['secId'];
    final subjectStatus = subjectInfo['subjectStatus'];

    final DatabaseReference subjectStudentIdentifyRef =
        FirebaseDatabase.instance.ref(
            'subject/$subject_year/$subject_semester/$subjectId/$secId/students/$studentUid');

    final DatabaseReference studentCourseRef = FirebaseDatabase.instance.ref(
        'students/$studentUid/subjects/$subject_year/$subject_semester/$subjectId/$secId');

    String message = '';

    final DatabaseEvent studentInCouses =
        await subjectStudentIdentifyRef.once();
    final subjectStudentsMap = studentInCouses.snapshot;

    if (subjectStudentsMap.exists) {
      final existingData =
          Map<String, dynamic>.from(subjectStudentsMap.value as Map);
      final currentStatus = existingData['status'];
      print(currentStatus);
      if (currentStatus == 'normal') {
        print('Scenario 2: Withdrawing.');
        final dataToUpdate = {
          'status': 'W',
          'withdrawAt': ServerValue.timestamp,
        };
        await subjectStudentIdentifyRef.update(dataToUpdate);
        await studentCourseRef.update(dataToUpdate);
        message = 'ถอนรายวิชา "${subjectInfo['subjectName']}" เรียบร้อย';
      } else if (currentStatus == 'W') {
        print('Scenario 3: Re-registering.');
        final dataToUpdate = {
          'status': 'normal',
          'reRegisteredAt': ServerValue.timestamp,
        };
        await subjectStudentIdentifyRef.update(dataToUpdate);
        await studentCourseRef.update(dataToUpdate);
        message = 'ลงทะเบียนซ้ำวิชา "${subjectInfo['subjectName']}" สำเร็จ';
      }
    } else {
      print('Scenario 1: New registration.');
      final attendanceHistoryRef = FirebaseDatabase.instance.ref(
          'subject/$subject_year/$subject_semester/$subjectId/$secId/attendanceHistory');

      final historySnapshot = await attendanceHistoryRef.once();

      Map<String, dynamic> initialAttendance = {};

      if (historySnapshot.snapshot.exists) {
        final historyData =
            Map<dynamic, dynamic>.from(historySnapshot.snapshot.value as Map);

        historyData.forEach((date, value) {
          initialAttendance[date.toString()] = {'status': 'absent'};
        });
      }
      final dataToSaveInSubject = {
        'firstName': studentProfile['firstName'],
        'lastName': studentProfile['lastName'],
        'studentId': studentProfile['studentId'],
        'embedding': studentProfile['embedding'],
        'mean_embedding': studentProfile['mean_embedding'],
        'status': 'normal',
        'registeredAt': ServerValue.timestamp,
      };

      await subjectStudentIdentifyRef.set(dataToSaveInSubject);
      await studentCourseRef.set({
        'status': 'normal',
        'subjectName': subjectInfo['subjectName'],
        'subjectId': subjectInfo['subjectId'],
        'year': subject_year,
        'semester': subject_semester,
        'sect': subjectInfo['sect'] ?? secId,
        'registeredAt': ServerValue.timestamp,
        'attendanceHistory': initialAttendance,
      });
      message = 'ลงทะเบียนวิชา "${subjectInfo['subjectName']}" สำเร็จ';
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.studentData;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        title: Text(
          'ลงทะเบียนเรียน - ${student['firstName']} ${student['lastName']}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'ค้นหารายวิชา',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                setState(() {
                  _searchText = value.trim().toLowerCase();
                });
              },
            ),
          ),
          Expanded(
            child: _buildSubjectList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectList() {
    return StreamBuilder<DatabaseEvent>(
      stream: _subjectRef.onValue,
      builder: (context, allSubjectsSnapshot) {
        if (allSubjectsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (allSubjectsSnapshot.hasError) {
          return Center(
              child: Text('เกิดข้อผิดพลาด: ${allSubjectsSnapshot.error}'));
        }
        if (!allSubjectsSnapshot.hasData ||
            allSubjectsSnapshot.data!.snapshot.value == null) {
          return const Center(child: Text('ยังไม่มีรายวิชาในระบบ'));
        }

        final raw = allSubjectsSnapshot.data!.snapshot.value;
        if (raw is! Map) {
          return const Center(child: Text('ยังไม่มีรายวิชาในระบบ'));
        }

        final List<Map<String, dynamic>> subjectsList = [];

        void extractSubjects(int yearInt, int semInt, Map semData) {
          semData.forEach((subjectId, secNodes) {
            if (secNodes is! Map) return;
            secNodes.forEach((secId, secData) {
              if (secData is! Map) return;

              final subj = <String, dynamic>{};
              secData.forEach((k, v) {
                subj[k.toString()] = v;
              });

              subj['subjectId'] = subjectId.toString();
              subj['secId'] = secId.toString();
              subj['year'] = yearInt;
              subj['semester'] = semInt;
              subj['uniqueKey'] = "${subjectId.toString()}_${secId.toString()}";

              subjectsList.add(subj);
            });
          });
        }

        (raw as Map).forEach((yearKey, yearData) {
          final yearInt = int.tryParse(yearKey.toString()) ?? 0;

          if (yearData is List) {
            for (int semIndex = 0; semIndex < yearData.length; semIndex++) {
              final semData = yearData[semIndex];
              if (semData == null || semData is! Map) continue;
              extractSubjects(yearInt, semIndex, semData);
            }
          } else if (yearData is Map) {
            yearData.forEach((semKey, semData) {
              if (semData is! Map) return;
              final semInt = int.tryParse(semKey.toString()) ?? 0;
              extractSubjects(yearInt, semInt, semData);
            });
          }
        });

        final List<Map<String, dynamic>> filteredSubjects =
            subjectsList.where((subj) {
          final subjectStatus =
              (subj['subjectStatus'] ?? '').toString().toLowerCase();
          if (subjectStatus == 'complete') return false;

          if (_searchText.isEmpty) return true;
          final name = (subj['subjectName'] ?? '').toString().toLowerCase();
          final code = (subj['subjectId'] ?? '').toString().toLowerCase();
          final sec = (subj['secId'] ?? '').toString().toLowerCase();
          return name.contains(_searchText) ||
              code.contains(_searchText) ||
              sec.contains(_searchText);
        }).toList();

        if (subjectsList.isEmpty) {
          return const Center(child: Text('ยังไม่มีรายวิชาในระบบ'));
        }

        if (filteredSubjects.isEmpty) {
          return const Center(child: Text('ไม่พบรายวิชาที่ตรงกับคำค้นหา'));
        }

        if (studentUid.isEmpty) {
          return const Center(child: Text('ไม่พบข้อมูลนักเรียน'));
        }

        return StreamBuilder<DatabaseEvent>(
          stream: _studentSubjectsRef?.onValue,
          builder: (context, studentSubjectsSnapshot) {
            Map<String, dynamic> enrolledSubjects = {};

            if (studentSubjectsSnapshot.hasData &&
                studentSubjectsSnapshot.data!.snapshot.exists) {
              final studentRaw = studentSubjectsSnapshot.data!.snapshot.value;

              void extractEnrolledSubjects(Map semData) {
                semData.forEach((subjectId, secNodes) {
                  if (secNodes is! Map) return;
                  secNodes.forEach((secId, secData) {
                    if (secData is! Map) return;
                    String uniqueKey =
                        "${subjectId.toString()}_${secId.toString()}";
                    enrolledSubjects[uniqueKey] =
                        Map<String, dynamic>.from(secData);
                  });
                });
              }

              if (studentRaw is Map) {
                studentRaw.forEach((yearKey, yearData) {
                  if (yearData is List) {
                    for (int semIndex = 0;
                        semIndex < yearData.length;
                        semIndex++) {
                      final semData = yearData[semIndex];
                      if (semData == null || semData is! Map) continue;
                      extractEnrolledSubjects(semData);
                    }
                  } else if (yearData is Map) {
                    yearData.forEach((semKey, semData) {
                      if (semData is! Map) return;
                      extractEnrolledSubjects(semData);
                    });
                  }
                });
              }
            }

            return ListView.separated(
              itemCount: filteredSubjects.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final subject = filteredSubjects[index];
                final uniqueKey = subject['uniqueKey'] as String;

                String registrationStatus = 'not_registered';
                bool isRegistrationOpen = subject['registrationOpen'] == true;

                if (enrolledSubjects.containsKey(uniqueKey)) {
                  final subjectData = enrolledSubjects[uniqueKey];
                  if (subjectData is Map && subjectData.containsKey('status')) {
                    registrationStatus = subjectData['status'];
                  }
                }

                String buttonText;
                String textConfirm;
                Color buttonColor;
                String topicText;

                switch (registrationStatus) {
                  case 'normal':
                    buttonText = 'ถอนรายวิชา';
                    buttonColor = Colors.red;
                    topicText = 'ยืนยันการถอนรายวิชา';
                    textConfirm = 'คุณต้องการยืนยันการถอนรายวิชาใช่ไหม?';
                    break;
                  case 'W':
                    buttonText = 'ลงทะเบียนอีกครั้ง';
                    buttonColor = color2;
                    topicText = 'ยืนยันการลงทะเบียน';
                    textConfirm = 'คุณต้องการยืนยันการลงทะเบียนใช่ไหม?';
                    break;
                  default:
                    buttonText = 'ลงทะเบียน';
                    buttonColor = color2;
                    topicText = 'ยืนยันการลงทะเบียน';
                    textConfirm = 'คุณต้องการยืนยันการลงทะเบียนใช่ไหม?';
                }

                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: color2, width: 1),
                  ),
                  elevation: 2,
                  child: ListTile(
                    title: Text(
                      subject['subjectName']?.toString() ?? 'N/A',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('รหัสวิชา: ${subject['subjectId'] ?? 'N/A'}'),
                        Text(
                            'กลุ่มเรียน (Sec): ${subject['sect'] ?? subject['secId']}'),
                        Text(
                            'ปี ${subject['year']} เทอม ${subject['semester']}'),
                      ],
                    ),
                    trailing: SizedBox(
                      width: 150,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: buttonColor,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: isRegistrationOpen
                            ? () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text(topicText),
                                    content: Text(textConfirm),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text("ยกเลิก"),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          _handleRegistrationAction(
                                            subjectInfo: subject,
                                          );
                                          Navigator.pop(context);
                                        },
                                        child: const Text("ตกลง"),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            : null,
                        child: Text(buttonText),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
