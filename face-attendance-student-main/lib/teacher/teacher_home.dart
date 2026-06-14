import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '/setting.dart';
import 'package:firebase_database/firebase_database.dart';
import 'takeAttendancePage.dart';
import 'notification_teacher.dart';
import 'student_list.dart';

class TeacherHome extends StatefulWidget {
  final Map userData;
  const TeacherHome({super.key, required this.userData});

  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  static const Color bgColor = Color(0xFFF6FBFA);
  static const Color primaryColor = Color(0xFF037266);
  static const Color secondaryColor = Color(0xFF40978E);
  static const Color accentColor = Color(0xFF85BCB6);
  static const Color cardColor = Colors.white;

  final DatabaseReference _requestRef =
      FirebaseDatabase.instance.ref('Requests');
  late final DatabaseReference _mySubjectRef;

  List<int> availableYears = [];
  bool hasSect = false;
  final TextEditingController sectController = TextEditingController();

  int? selectedYear;
  int selectedSemester = 1;

  late Future<DataSnapshot> _subjectFuture;

  @override
  void initState() {
    super.initState();
    final teacherId = widget.userData['teacherId'];
    _mySubjectRef =
        FirebaseDatabase.instance.ref('teacher/$teacherId/mySubjects');
    _subjectFuture = _mySubjectRef.get();
    _loadAvailableYears();
  }

  Future<void> _loadAvailableYears() async {
    final snapshot = await _mySubjectRef.get();
    if (!snapshot.exists) return;

    final data = snapshot.value as Map;
    final years = data.keys
        .map((e) => int.tryParse(e.toString()))
        .whereType<int>()
        .toList();
    years.sort((a, b) => b.compareTo(a));

    setState(() {
      availableYears = years;
      if (availableYears.isNotEmpty) {
        selectedYear = availableYears.first;
      }
    });
  }

  Future<void> _refreshSubjects() async {
    setState(() {
      _subjectFuture = _mySubjectRef.get();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: secondaryColor,
        foregroundColor: Colors.white,
        title: Text(
          '${widget.userData['firstName']} ${widget.userData['lastName']}',
        ),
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
        color: secondaryColor,
        height: 80,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: <Widget>[
            buildNavAction(
              icon: Icons.queue,
              text: 'ขอเพิ่มรายวิชา',
              onPressed: () => _showAddSubjectDialog(),
            ),
            buildNavAction(
              icon: Icons.notifications_rounded,
              text: 'แจ้งเตือน',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        NotificationTeacher(userData: widget.userData),
                  ),
                );
              },
            ),
            buildNavAction(
              icon: Icons.settings,
              text: 'ตั้งค่า',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SettingPage(userData: widget.userData),
                  ),
                );
              },
            ),
          ],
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
                      _subjectFuture = _mySubjectRef.get();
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
                            color: isSelected ? secondaryColor : Colors.black87,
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
                  border: Border.all(color: primaryColor),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [1, 2, 3].map((term) {
                    bool selected = selectedSemester == term;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedSemester = term;
                          _subjectFuture = _mySubjectRef.get();
                        });
                      },
                      child: Container(
                        height: 45,
                        width: 50,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? primaryColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            "$term",
                            style: TextStyle(
                              color: selected ? Colors.white : primaryColor,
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

  Widget _buildSubjectList() {
    return FutureBuilder<DataSnapshot>(
      future: _subjectFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.value == null) {
          return const Center(child: Text("ยังไม่มีรายวิชา"));
        }

        final raw = snapshot.data!.value;
        if (raw is! Map) {
          return const Center(child: Text("รูปแบบข้อมูลไม่ถูกต้อง"));
        }

        List<Map<String, dynamic>> sections = [];

        (raw).forEach((yearKey, yearData) {
          final yearInt = int.tryParse(yearKey.toString()) ?? 0;

          if (selectedYear != null && yearInt != selectedYear) return;

          List<dynamic> semesterList = [];

          if (yearData is List) {
            semesterList = yearData;
          } else if (yearData is Map) {
            int maxIndex = 0;
            (yearData).keys.forEach((k) {
              final idx = int.tryParse(k.toString()) ?? 0;
              if (idx > maxIndex) maxIndex = idx;
            });
            semesterList = List.filled(maxIndex + 1, null);
            (yearData).forEach((k, v) {
              final idx = int.tryParse(k.toString()) ?? 0;
              semesterList[idx] = v;
            });
          }

          for (int i = 0; i < semesterList.length; i++) {
            if (i != selectedSemester) continue;

            final semesterData = semesterList[i];
            if (semesterData == null) continue;
            if (semesterData is! Map) continue;

            (semesterData).forEach((subjectId, subjectData) {
              if (subjectData is! Map) return;

              (subjectData).forEach((secId, secData) {
                if (secData is! Map) return;

                final sec = <String, dynamic>{};
                (secData).forEach((k, v) {
                  sec[k.toString()] = v;
                });

                sec['year'] = yearInt;
                sec['semester'] = i;
                sec['subjectId'] = subjectId.toString();
                sec['secId'] = secId.toString();

                sections.add(sec);
              });
            });
          }
        });

        if (sections.isEmpty) {
          return const Center(child: Text('ไม่มีรายวิชาในเทอมนี้'));
        }

        return RefreshIndicator(
          onRefresh: _refreshSubjects,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: sections.length,
            itemBuilder: (context, index) {
              return _buildSubjectCard(sections[index]);
            },
          ),
        );
      },
    );
  }

  Widget _buildSubjectCard(Map<String, dynamic> subject) {
    final String subjectStatus = subject['subjectStatus'] ?? 'On-going';
    final teacherId = widget.userData['teacherId'];

    final year = subject['year'];
    final semester = subject['semester'];
    final subjectId = subject['subjectId'];
    final secId = subject['secId'];

    final bool isComplete = subjectStatus == 'Complete';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject['subjectName'] ?? 'ไม่ระบุชื่อวิชา',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'รหัสวิชา: $subjectId  ($secId)',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        subjectStatus == "On-going"
                            ? "กำลังเปิดสอน"
                            : "รายวิชาสิ้นสุดแล้ว",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: subjectStatus == "On-going"
                              ? secondaryColor
                              : Colors.grey,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: subjectStatus == "On-going",
                        activeThumbColor: primaryColor,
                        activeTrackColor: secondaryColor,
                        inactiveThumbColor: Colors.red,
                        inactiveTrackColor: Colors.red.shade200,
                        onChanged: (value) async {
                          String textTitle = subjectStatus == "On-going"
                            ? "คุณต้องปิดคอร์สการเรียนใช่หรือไม่?"
                            : "คุณต้องเปิดคอร์สการเรียนอีกครั้งใช่หรือไม่?";
                           
                          showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                    title: Text(
                                      textTitle,
                                      style: TextStyle(fontSize: 16),
                                    ),
                                    actions: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          OutlinedButton(
                                            onPressed: () {
                                              Navigator.pop(context);
                                            },
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 28,
                                                      vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(30),
                                              ),
                                              side: const BorderSide(
                                                  color: Colors.grey),
                                            ),
                                            child: const Text(
                                              "ยกเลิก",
                                              style: TextStyle(
                                                  color: primaryColor),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          ElevatedButton(
                                            onPressed: () async {
                                              final newStatus = value
                                                  ? "On-going"
                                                  : "Complete";

                                              await Future.wait([
                                                FirebaseDatabase.instance
                                                    .ref(
                                                        'subjectList/$year/$semester/$subjectId/$secId')
                                                    .update({
                                                  'subjectStatus': newStatus
                                                }),
                                                FirebaseDatabase.instance
                                                    .ref(
                                                        'subject/$year/$semester/$subjectId/$secId')
                                                    .update({
                                                  'subjectStatus': newStatus
                                                }),
                                                FirebaseDatabase.instance
                                                    .ref(
                                                        'teacher/$teacherId/mySubjects/$year/$semester/$subjectId/$secId')
                                                    .update({
                                                  'subjectStatus': newStatus
                                                }),
                                              ]);
                                              Navigator.pop(context);
                                              _refreshSubjects();
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: primaryColor,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 28,
                                                      vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(30),
                                              ),
                                            ),
                                            child: const Text(
                                              "ยืนยัน",
                                              style: TextStyle(
                                                  color: Colors.white),
                                            ),
                                          ),
                                        ],
                                      )
                                    ],
                                  ));
                        },
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Text(
                        subject['registrationOpen'] == true
                            ? "ลงทะเบียนได้"
                            : "ปิดการลงทะเบียน",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: subject['registrationOpen'] == true
                              ? secondaryColor
                              : Colors.red,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Transform.scale(
                        scale: 0.85,
                        child: Switch(
                          value: subject['registrationOpen'] == true,
                          activeThumbColor: primaryColor,
                          activeTrackColor: secondaryColor,
                          inactiveThumbColor: Colors.red,
                          inactiveTrackColor: Colors.red.shade200,
                          onChanged: isComplete
                              ? null
                              : (value) async {
                                  String textTitle = value == false
                            ? "คุณต้องปิดการลงทะเบียนเรียนใช่หรือไม่?"
                            : "คุณต้องเปิดการลงทะเบียนเรียนใช่หรือไม่?";
                           
                          showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                    title: Text(
                                      textTitle,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                    actions: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          OutlinedButton(
                                            onPressed: () {
                                              Navigator.pop(context);
                                            },
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 28,
                                                      vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(30),
                                              ),
                                              side: const BorderSide(
                                                  color: Colors.grey),
                                            ),
                                            child: const Text(
                                              "ยกเลิก",
                                              style: TextStyle(
                                                  color: primaryColor),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          ElevatedButton(
                                            onPressed: () async {
                                              await Future.wait([
                                    FirebaseDatabase.instance
                                        .ref(
                                            'subjectList/$year/$semester/$subjectId/$secId')
                                        .update({'registrationOpen': value}),
                                    FirebaseDatabase.instance
                                        .ref(
                                            'subject/$year/$semester/$subjectId/$secId')
                                        .update({'registrationOpen': value}),
                                    FirebaseDatabase.instance
                                        .ref(
                                            'teacher/$teacherId/mySubjects/$year/$semester/$subjectId/$secId')
                                        .update({'registrationOpen': value}),
                                  ]);
                                  Navigator.pop(context);
                                  _refreshSubjects();
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: primaryColor,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 28,
                                                      vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(30),
                                              ),
                                            ),
                                            child: const Text(
                                              "ยืนยัน",
                                              style: TextStyle(
                                                  color: Colors.white),
                                            ),
                                          ),
                                        ],
                                      )
                                    ],
                                  ));
                                  
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.people, size: 18),
                  label: const Text('รายชื่อ', style: TextStyle(fontSize: 13)),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StudentListPage(subject: subject),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.access_time, size: 18),
                  label: const Text('เช็คชื่อ', style: TextStyle(fontSize: 13)),
                  onPressed: isComplete
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  TakeAttendancePage(subject: subject),
                            ),
                          );
                        },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddSubjectDialog() {
    showDialog(
      context: context,
      builder: (context) {
        final TextEditingController subjectIdController =
            TextEditingController();
        final TextEditingController subjectNameController =
            TextEditingController();
        final TextEditingController localSectController =
            TextEditingController();

        int startHour = 8, startMinute = 0;
        int endHour = 9, endMinute = 0;
        String semester = "1";
        bool localHasSect = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> showScrollTimePicker({
              required int initHour,
              required int initMinute,
              required Function(int h, int m) onConfirm,
            }) async {
              int tempHour = initHour;
              int tempMinute = initMinute;
              await showModalBottomSheet(
                context: context,
                builder: (_) => SizedBox(
                  height: 280,
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: CupertinoPicker(
                                scrollController: FixedExtentScrollController(
                                    initialItem: initHour),
                                itemExtent: 40,
                                onSelectedItemChanged: (v) => tempHour = v,
                                children: List.generate(
                                  24,
                                  (i) => Center(
                                    child: Text(i.toString().padLeft(2, '0')),
                                  ),
                                ),
                              ),
                            ),
                            const Text(":", style: TextStyle(fontSize: 24)),
                            Expanded(
                              child: CupertinoPicker(
                                scrollController: FixedExtentScrollController(
                                    initialItem: initMinute),
                                itemExtent: 40,
                                onSelectedItemChanged: (v) => tempMinute = v,
                                children: List.generate(
                                  60,
                                  (i) => Center(
                                    child: Text(i.toString().padLeft(2, '0')),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          onConfirm(tempHour, tempMinute);
                          Navigator.pop(context);
                        },
                        child: const Text("ตกลง"),
                      ),
                    ],
                  ),
                ),
              );
            }

            return AlertDialog(
              title: const Text("ขอเพิ่มรายวิชา"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: subjectIdController,
                      decoration: const InputDecoration(
                          labelText: "รหัสวิชา (subjectId)"),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subjectNameController,
                      decoration: const InputDecoration(
                          labelText: "ชื่อวิชา (subjectName)"),
                    ),
                    const SizedBox(height: 16),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text("เลือกเทอม",
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    Row(
                      children: [
                        Expanded(
                            child: RadioGroup<String>(
                          groupValue: semester,
                          onChanged: (v) {
                            setDialogState(() => semester = v!);
                          },
                          child: const Row(
                            children: [
                              Expanded(
                                child: RadioListTile<String>(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text("1"),
                                  value: "1",
                                ),
                              ),
                              Expanded(
                                child: RadioListTile<String>(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text("2"),
                                  value: "2",
                                ),
                              ),
                              Expanded(
                                child: RadioListTile<String>(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text("3"),
                                  value: "3",
                                ),
                              ),
                            ],
                          ),
                        )),
                      ],
                    ),
                    Row(
                      children: [
                        Checkbox(
                          value: localHasSect,
                          onChanged: (value) => setDialogState(
                              () => localHasSect = value ?? false),
                        ),
                        const Text("มี Sect"),
                      ],
                    ),
                    if (localHasSect)
                      TextField(
                        controller: localSectController,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: "เลข Sect"),
                      ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("เวลาเริ่ม",
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: () => showScrollTimePicker(
                                  initHour: startHour,
                                  initMinute: startMinute,
                                  onConfirm: (h, m) => setDialogState(() {
                                    startHour = h;
                                    startMinute = m;
                                  }),
                                ),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    "${startHour.toString().padLeft(2, '0')}:${startMinute.toString().padLeft(2, '0')}",
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("เวลาสิ้นสุด",
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: () => showScrollTimePicker(
                                  initHour: endHour,
                                  initMinute: endMinute,
                                  onConfirm: (h, m) => setDialogState(() {
                                    endHour = h;
                                    endMinute = m;
                                  }),
                                ),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    "${endHour.toString().padLeft(2, '0')}:${endMinute.toString().padLeft(2, '0')}",
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  child: const Text("ยกเลิก"),
                  onPressed: () => Navigator.pop(context),
                ),
                TextButton(
                  child: const Text("ส่งคำขอ"),
                  onPressed: () {
                    final id = subjectIdController.text.trim();
                    final name = subjectNameController.text.trim();
                    final sect = localSectController.text.trim();

                    if (id.isEmpty || name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("กรอกข้อมูลให้ครบ")),
                      );
                      return;
                    }
                    if (localHasSect && sect.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("กรุณากรอกเลข Sect")),
                      );
                      return;
                    }
                    if ((endHour * 60 + endMinute) <=
                        (startHour * 60 + startMinute)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text("เวลาสิ้นสุดต้องมากกว่าเวลาเริ่ม")),
                      );
                      return;
                    }

                    _requestRef.push().set({
                      "teacherId": widget.userData["teacherId"],
                      "subjectId": id,
                      "subjectName": name,
                      "hasSect": localHasSect,
                      "sect": localHasSect ? sect : '1',
                      "userName":
                          "${widget.userData['firstName']} ${widget.userData['lastName']}",
                      "userEmail": widget.userData["email"],
                      "timestamp": DateTime.now().millisecondsSinceEpoch,
                      "startTime": {
                        "hour": startHour,
                        "minute": startMinute,
                      },
                      "endTime": {
                        "hour": endHour,
                        "minute": endMinute,
                      },
                      "semester": semester,
                    });
                    Navigator.pop(context);
                  },
                ),
              ],
            );
          },
        );
      },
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
              Icon(icon, color: bgColor, size: 24.0),
              const SizedBox(height: 1),
              Text(text, style: const TextStyle(color: bgColor, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
