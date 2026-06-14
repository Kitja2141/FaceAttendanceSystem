import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:linked_scroll_controller/linked_scroll_controller.dart';

enum StudentSortType { name, studentId }

class StudentListPage extends StatefulWidget {
  final Map<String, dynamic> subject;

  const StudentListPage({Key? key, required this.subject}) : super(key: key);

  @override
  State<StudentListPage> createState() => _StudentListPageState();
}

class _StudentListPageState extends State<StudentListPage> {
  late DatabaseReference _studentRef, _studentDetail;

  final ScrollController _horizontalController = ScrollController();

  late LinkedScrollControllerGroup _linkedGroup;
  late ScrollController _leftVerticalController;
  late ScrollController _rightVerticalController;
  late DatabaseReference _attendanceHistoryRef;

  StudentSortType _sortType = StudentSortType.name;

  static const double leftWidth = 220;
  static const double colWidth = 80;
  static const int attendanceCount = 10;
  static const double colIndexWidth = 50;

  static const double colStudentIdWidth = 90;
  static const double colNameWidth = 160;
  static const double colAttendanceWidth = 80;

  @override
  void initState() {
    super.initState();
    final subjectId = widget.subject['subjectId'];
    final year = widget.subject['year'];
    final semester = widget.subject['semester'];
    final sec = widget.subject['secId'];
    _studentRef = FirebaseDatabase.instance
        .ref('subject/$year/$semester/$subjectId/$sec/students');
    _attendanceHistoryRef = FirebaseDatabase.instance
        .ref('subject/$year/$semester/$subjectId/$sec/attendanceHistory');

    _linkedGroup = LinkedScrollControllerGroup();
    _leftVerticalController = _linkedGroup.addAndGet();
    _rightVerticalController = _linkedGroup.addAndGet();
  }

  @override
  void dispose() {
    _horizontalController.dispose();
    _leftVerticalController.dispose();
    _rightVerticalController.dispose();
    super.dispose();
  }

  List<Map<String, String>> _sortStudents(List<Map<String, String>> students) {
    final list = [...students];

    if (_sortType == StudentSortType.name) {
      list.sort((a, b) => ('${a['firstName']} ${a['lastName']}')
          .compareTo('${b['firstName']} ${b['lastName']}'));
    } else {
      list.sort(
          (a, b) => (a['studentId'] ?? '').compareTo(b['studentId'] ?? ''));
    }
    return list;
  }

  Widget _buildSubjectHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.subject['subjectName'] ?? '',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'รหัสวิชา: ${widget.subject['subjectId']}',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftHeader() {
    return Container(
      height: 40,
      color: Colors.grey.shade200,
      child: Row(
        children: [
          /* Container(
            width: colIndexWidth,
            alignment: Alignment.center,
            child: const Text(
              'ลำดับ',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ), */
          Container(
            width: colStudentIdWidth,
            alignment: Alignment.center,
            child: const Text(
              'รหัส',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Container(
            width: colNameWidth,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: const Text(
              'ชื่อ - สกุล',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftRow(int index, Map<String, String> s) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          /* Container(
            width: colIndexWidth,
            alignment: Alignment.center,
            child: Text(
              '${index + 1}',
              style: const TextStyle(fontSize: 13),
            ),
          ), */
          Container(
            width: colStudentIdWidth,
            alignment: Alignment.center,
            child: Text(
              s['studentId'] ?? '',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Container(
            width: colNameWidth,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '${s['firstName']} ${s['lastName']}',
              style: const TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightHeader(List<String> dates) {
    if (dates.isEmpty) {
      return Container(
        height: 40,
        color: Colors.grey.shade200,
        alignment: Alignment.center,
        child: const Text(
          'ยังไม่มีวันที่เช็คชื่อ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }

    return Container(
      height: 40,
      color: Colors.grey.shade200,
      child: Row(
        children: dates.map((dateKey) {
          return Container(
            width: colAttendanceWidth,
            alignment: Alignment.center,
            child: Text(
              dateKey,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRightRow(
    List<String> dates,
    Map<dynamic, dynamic> attendanceHistory,
    String studentId,
  ) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300, width: 0.5),
        ),
      ),
      child: Row(
        children: dates.map((dateKey) {
          final dayNode = attendanceHistory[dateKey] as Map<dynamic, dynamic>?;

          final studentNode = dayNode != null
              ? dayNode[studentId] as Map<dynamic, dynamic>?
              : null;

          if (studentNode == null) {
            return _emptyCell();
          }

          final status = studentNode['status']?.toString();

          switch (status) {
            case 'present':
              return _iconCell(Icons.check_circle, Colors.green);

            case 'late':
              return _iconCell(Icons.check_circle, Colors.orange);

            default:
              return _emptyCell();
          }
        }).toList(),
      ),
    );
  }

  Widget _emptyCell() {
    return Container(
      width: colAttendanceWidth,
      alignment: Alignment.center,
    );
  }

  Widget _iconCell(IconData icon, Color color) {
    return Container(
      width: colAttendanceWidth,
      alignment: Alignment.center,
      child: Icon(icon, size: 16, color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('รายชื่อนักศึกษา'),
        actions: [
          PopupMenuButton<StudentSortType>(
            icon: const Icon(Icons.filter_list),
            onSelected: (v) => setState(() => _sortType = v),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: StudentSortType.name,
                checked: _sortType == StudentSortType.name,
                child: const Text('เรียงตามชื่อ'),
              ),
              CheckedPopupMenuItem(
                value: StudentSortType.studentId,
                checked: _sortType == StudentSortType.studentId,
                child: const Text('เรียงตามรหัสนักศึกษา'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSubjectHeader(),
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: _attendanceHistoryRef.onValue,
              builder: (context, historySnap) {
                if (historySnap.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final Map<dynamic, dynamic> historyMap = historySnap
                        .data?.snapshot.value as Map<dynamic, dynamic>? ??
                    {};

                final List<String> dates =
                    historyMap.keys.map((e) => e.toString()).toList()..sort();

                return StreamBuilder<DatabaseEvent>(
                  stream: _studentRef.onValue,
                  builder: (_, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (!snapshot.hasData ||
                        snapshot.data!.snapshot.value == null) {
                      return const Center(child: Text('ยังไม่มีนักศึกษา'));
                    }

                    final studentsRaw =
                        snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

                    final studentsRawList =
                        studentsRaw.values.map<Map<String, String>>((v) {
                      final m = v as Map<dynamic, dynamic>;
                      return {
                        'studentId': m['studentId']?.toString() ?? '',
                        'firstName': m['firstName']?.toString() ?? '',
                        'lastName': m['lastName']?.toString() ?? '',
                      };
                    }).toList();

                    final students = _sortStudents(studentsRawList);

                    return Row(
                      children: [
                        SizedBox(
                          width:
                              colIndexWidth + colStudentIdWidth + colNameWidth,
                          child: Column(
                            children: [
                              _buildLeftHeader(),
                              Expanded(
                                child: ListView.builder(
                                  controller: _leftVerticalController,
                                  itemCount: students.length,
                                  itemBuilder: (_, i) => _buildLeftRow(
                                    i,
                                    students[i].map(
                                      (k, v) => MapEntry(k, v.toString()),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        /// RIGHT
                        Expanded(
                          child: SingleChildScrollView(
                            controller: _horizontalController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: (dates.isEmpty ? 1 : dates.length) *
                                  colAttendanceWidth,
                              child: Column(
                                children: [
                                  _buildRightHeader(dates),
                                  Expanded(
                                    child: ListView.builder(
                                      controller: _rightVerticalController,
                                      itemCount: students.length,
                                      itemBuilder: (_, i) {
                                        final studentId =
                                            students[i]['studentId'].toString();

                                        return _buildRightRow(
                                          dates,
                                          historyMap,
                                          studentId,
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class NoGlowScrollBehavior extends ScrollBehavior {
  @override
  Widget buildViewportChrome(
      BuildContext context, Widget child, AxisDirection axisDirection) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}
