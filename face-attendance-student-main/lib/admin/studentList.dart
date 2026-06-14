import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

import 'Notification_Admin.dart';
import 'Requesting.dart';
import 'Add_User.dart';
import '/setting.dart';

class studentListPage extends StatefulWidget {
  final String subjectId;
  final String subjectName;
  final Map userData;
  const studentListPage({
    super.key,
    required this.subjectId,
    required this.subjectName,
    required this.userData,
  });

  @override
  State<studentListPage> createState() => _studentListPageState();
}

class _studentListPageState extends State<studentListPage> {
  String sortType = "name";

  @override
  Widget build(BuildContext context) {
    final ref =
        FirebaseDatabase.instance.ref('subject/${widget.subjectId}/students');

    return Scaffold(
      appBar: AppBar(
        title: Text("รายชื่อนักศึกษา"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.subjectName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.filter_list),
                  onSelected: (value) {
                    setState(() {
                      sortType = value;
                    });
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: "name",
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("เรียงตามตัวอักษร"),
                          if (sortType == "name")
                            Icon(Icons.check, color: Colors.green),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: "id",
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("เรียงตามรหัสนักศึกษา"),
                          if (sortType == "id")
                            Icon(Icons.check, color: Colors.green),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: StreamBuilder<DatabaseEvent>(
                stream: ref.onValue,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (!snapshot.hasData ||
                      snapshot.data!.snapshot.value == null) {
                    return Center(child: Text("ยังไม่มีนักศึกษาในรายวิชานี้"));
                  }

                  final raw =
                      snapshot.data!.snapshot.value as Map<dynamic, dynamic>;

                  List<Map<String, dynamic>> students = [];

                  raw.forEach((studentId, data) {
                    final map = Map<String, dynamic>.from(data);
                    students.add({
                      "studentId": studentId,
                      "firstName": map["firstName"] ?? "",
                      "lastName": map["lastName"] ?? "",
                    });
                  });

                  if (sortType == "name") {
                    students.sort((a, b) {
                      final nameA =
                          "${a['firstName']} ${a['lastName']}".toLowerCase();
                      final nameB =
                          "${b['firstName']} ${b['lastName']}".toLowerCase();
                      return nameA.compareTo(nameB);
                    });
                  } else {
                    students.sort((a, b) => a["studentId"].toString().compareTo(
                          b["studentId"].toString(),
                        ));
                  }

                  return SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: DataTable(
                      columnSpacing: 20,
                      columns: const [
                        DataColumn(
                          label: Center(
                            child: Text(
                              "ลำดับ",
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Center(
                            child: Text(
                              "ชื่อ-นามสกุล",
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Center(
                            child: Text(
                              "รหัสนักศึกษา",
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                      rows: List.generate(
                        students.length,
                        (index) {
                          final student = students[index];
                          return DataRow(
                            cells: [
                              DataCell(Text("${index + 1}")),
                              DataCell(Text(
                                  "${student['firstName']} ${student['lastName']}")),
                              DataCell(Text(student["studentId"])),
                            ],
                          );
                        },
                      ),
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
