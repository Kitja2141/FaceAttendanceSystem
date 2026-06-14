import 'package:flutter/material.dart';
import '/setting.dart';
import 'register_course.dart';
import 'Notification_student.dart';
import 'package:firebase_database/firebase_database.dart';
import 'Attendance_History.dart';

class StudentHome extends StatefulWidget {
  final Map userData;
  const StudentHome({
    super.key,
    required this.userData,
  });

  @override
  State<StudentHome> createState() => _Home();
}

class _Home extends State<StudentHome> {
  static const Color color1 = Color(0xFFfefefe);
  static const Color color2 = Color(0xFF037266);
  static const Color color3 = Color(0xFFc6e0dd);
  static const Color color4 = Color(0xFF40978e);
  static const Color color5 = Color(0xFF85bcb6);

  late DatabaseReference _subjectInStudentRef;

  //Map<int, bool> expandedYears = {};
  //Map<String, bool> expandedSemesters = {};
  //bool hasSearched = false;
  List<int> availableYears = [];

  int? selectedYear;
  int selectedSemester = 1;

  //final List<String> termList = ['1', '2', '3'];
  //List<Map<String, dynamic>> searchResults = [];
  //bool showSearchPanel = false;
  //final _subjectIdController = TextEditingController();
  late Future<DataSnapshot> _subjectFuture;

  @override
  void initState() {
    super.initState();
    final studentId = widget.userData['studentId'];
    _subjectInStudentRef =
        FirebaseDatabase.instance.ref('students/$studentId/subjects');
    _subjectFuture = _subjectInStudentRef.get();
    _loadAvailableYears();
  }

  Future<void> _loadAvailableYears() async {
    final studentId = widget.userData['studentId'];

    final ref = FirebaseDatabase.instance.ref('students/$studentId/subjects');
    final snapshot = await ref.get();

    if (!snapshot.exists) return;

    final data = Map<dynamic, dynamic>.from(snapshot.value as Map);

    final years = <int>{};

    data.forEach((yearKey, yearValue) {
      final yearInt = int.tryParse(yearKey.toString());
      if (yearInt != null) {
        years.add(yearInt);
      }
    });

    setState(() {
      availableYears = years.toList()..sort((a, b) => b.compareTo(a));
      if (availableYears.isNotEmpty) {
        selectedYear = availableYears.first;
      }
    });
  } 

  Future<void> _refreshSubjects() async {
    setState(() {
      _subjectFuture = _subjectInStudentRef.get();
      _loadAvailableYears();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
            "${widget.userData['firstName']} ${widget.userData['lastName']}"),
      ),
      body: Column(
        children: [
          const SizedBox(height: 16),
          _buildYearSemesterSelector(),
          Expanded(
            child: _buildSubjectList(),
          ),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        height: 80,
        color: color4,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: <Widget>[
            buildNavAction(
              icon: Icons.search,
              text: 'ลงทะเบียน ถอน',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        RegisterCourse(studentData: widget.userData),
                  ),
                );
              },
            ),
            buildNavAction(
              icon: Icons.notifications_rounded,
              text: 'แจ้งเตือน',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        NotificationStudent(userData: widget.userData),
                  ),
                );
              },
            ),
            buildNavAction(
              text: 'ตั้งค่า',
              icon: Icons.settings,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => SettingPage(userData: widget.userData)),
                );
              },
            )
          ],
        ),
      ),
    );
  }

  Widget buildNavAction({
    required IconData icon,
    required String text,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.0, horizontal: 12.0),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: color1,
                size: 24.0,
              ),
              const SizedBox(height: 1),
              Text(
                text,
                style: const TextStyle(
                  color: color1,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildYearSemesterSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "ปีการศึกษา",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Container(
                height: 45,
                width: 130,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: PopupMenuButton<int>(
                  initialValue: selectedYear,
                  position: PopupMenuPosition.under,
                  padding: EdgeInsets.zero,
                  offset: const Offset(-12, 0),
                  constraints: const BoxConstraints(
                    minWidth: 130,
                    maxWidth: 130,
                  ),
                  onSelected: (value) {
                    setState(() {
                      selectedYear = value;
                      _subjectFuture = _subjectInStudentRef.get();
                    });
                  },
                  itemBuilder: (context) {
                    return availableYears.map((year) {
                      final isSelected = year == selectedYear;
                      return PopupMenuItem<int>(
                        value: year,
                        height: 40,
                        child: Text(
                          year.toString(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? color4 : Colors.black87,
                          ),
                        ),
                      );
                    }).toList();
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        selectedYear?.toString() ?? '-',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.black,
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.black54,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 30),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "ภาคที่",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: color2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [1, 2, 3].map((term) {
                    bool selected = selectedSemester == term;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedSemester = term;
                          _subjectFuture = _subjectInStudentRef.get();
                        });
                      },
                      child: Container(
                        height: 45,
                        width: 50,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? color2 : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            "$term",
                            style: TextStyle(
                              color: selected ? Colors.white : color2,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectCard(Map<String, dynamic> subject) {
    return Card(
      child: ListTile(
        title: Text(subject['subjectName'] ?? 'ไม่ระบุชื่อวิชา'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('รหัสวิชา : ${subject['subjectId'] ?? 'N/A'}'),
            Text('Sec : ${subject['sect'] ?? 'N/A'}'),
          ],
        ),
        isThreeLine: true,
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: color4,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            textStyle: const TextStyle(fontSize: 12),
          ),
          child: const Text('ประวัติการเช็คชื่อ'),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AttendanceHistoryPage(
                  subjectId: subject['subjectId'],
                  secId: subject['secId'],
                  subjectName: subject['subjectName'] ?? '',
                  studentId: widget.userData['studentId'],
                  studentName:
                      '${widget.userData['firstName']} ${widget.userData['lastName']}',
                  subjectYear: subject['year'],
                  subjectSemester: subject['semester'],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSubjectList() {

    return FutureBuilder<DataSnapshot>(
      future: _subjectFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.value == null) {
          return const Center(child: Text('ยังไม่มีรายวิชา'));
        }

        final raw = snapshot.data!.value;
        if (raw is! Map) return const Center(child: Text('ยังไม่มีรายวิชา'));

        List<Map<String, dynamic>> subjects = [];

        (raw).forEach((yearKey, yearData) {
          final yearInt = int.tryParse(yearKey.toString()) ?? 0;

          if (selectedYear != null && yearInt != selectedYear) return;

          List<dynamic> semesterList = [];

          if (yearData is List) {
            semesterList = yearData;
          } else if (yearData is Map) {
            int maxIndex = 0;
            yearData.keys.forEach((k) {
              final idx = int.tryParse(k.toString()) ?? 0;
              if (idx > maxIndex) maxIndex = idx;
            });

            semesterList = List.filled(maxIndex + 1, null);

            yearData.forEach((k, v) {
              final idx = int.tryParse(k.toString()) ?? 0;
              semesterList[idx] = v;
            });
          }

          for (int i = 0; i < semesterList.length; i++) {
            final semesterData = semesterList[i];

            if (i != selectedSemester) continue;
            if (semesterData == null) continue;
            if (semesterData is! Map) continue;

            semesterData.forEach((subjectId, secNodes) {
              if (secNodes is! Map) return;

              secNodes.forEach((secIdKey, subjectData) {
                if (subjectData is! Map) return;

                final subj = <String, dynamic>{};
                subjectData.forEach((k, v) {
                  subj[k.toString()] = v;
                });

                final status = subj['status']?.toString() ?? '';
                if (status == 'W') return;

                subj['year'] = yearInt;
                subj['semester'] = i;
                subj['subjectId'] = subjectId.toString();

                subj['secId'] = secIdKey.toString();

                subj['sect'] = subj['sect'] ?? secIdKey.toString();

                subjects.add(subj);
              });
            });
          }
        });

        if (subjects.isEmpty) {
          return const Center(child: Text('ไม่มีรายวิชาในเทอมนี้'));
        }

        return RefreshIndicator(
          onRefresh: _refreshSubjects,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              return _buildSubjectCard(subjects[index]);
            },
          ),
        );
      },
    );
  }
}
