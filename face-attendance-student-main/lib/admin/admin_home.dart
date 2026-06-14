import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import 'Notification_Admin.dart';
import '/Setting.dart';
import 'Requesting.dart';
import 'Add_User.dart';
import 'studentList.dart';

class AdminHome extends StatefulWidget {
  final Map userData;

  const AdminHome({super.key, required this.userData});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  static const Color bgColor = Color(0xFFF6FBFA);
  static const Color primaryColor = Color(0xFF037266);
  static const Color secondaryColor = Color(0xFF40978E);
  static const Color accentColor = Color(0xFF85BCB6);
  static const Color cardColor = Colors.white;

  final TextEditingController _searchController = TextEditingController();

  late DatabaseReference _subjectRef;
  late DatabaseReference _teachersRef;
  String _searchText = '';

  List<int> availableYears = [];
  int? selectedYear;
  int selectedSemester = 1;
  Map<String, bool> expandedSubjects = {};
  late Future<DataSnapshot> _subjectFuture;

  @override
  void initState() {
    super.initState();
    final db = FirebaseDatabase.instance;
    _subjectRef = db.ref('subjectList');
    _teachersRef = db.ref('teacher');
    _subjectFuture = _subjectRef.get();
    _loadAvailableYears();
  }

  Future<void> _loadAvailableYears() async {
    final snapshot = await _subjectRef.get();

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
      _subjectFuture = _subjectRef.get();
    });
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchText = query.trim().toLowerCase();
    });
  }

  Widget _buildSubjectCard(Map<String, dynamic> secData) {
    String subjectName = secData["subjectName"] ?? "ไม่ระบุชื่อวิชา";
    String secId = secData["secId_key"] ?? "";
    String subjectId = secData["subjectId_key"] ?? "";
    String status = secData["subjectStatus"] ?? "ไม่ระบุ";

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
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
                    subjectName,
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
                  Text(
                    "สถานะ: $status",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: status == "On-going"
                          ? Colors.blue
                          : status == "Completed" || status == "Complete"
                              ? Colors.green
                              : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.people, size: 18),
                  label: const Text('ข้อมูล', style: TextStyle(fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: secondaryColor,
                    side: const BorderSide(color: secondaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => studentListPage(
                          subjectId: subjectId,
                          subjectName: subjectName,
                          userData: widget.userData,
                        ),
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

  @override
  Widget build(BuildContext context) {
    String fullName =
        "${widget.userData['firstName']} ${widget.userData['lastName']}";

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: secondaryColor,
        foregroundColor: Colors.white,
        title: Text(fullName),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          FocusScope.of(context).unfocus();
        },
        child: Column(
          children: [
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  labelText: "ค้นหารายวิชา หรือ Section",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _searchText = '';
                            });
                          },
                        )
                      : null,
                ),
              ),
            ),
            _buildYearSemesterSelector(),
            const SizedBox(height: 8),
            Expanded(
              child: _buildSubjectList(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        color: secondaryColor,
        height: 80,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: <Widget>[
            buildNavAction(
              icon: Icons.person_add,
              text: 'เพิ่มผู้ใช้',
              onPressed: () {
                AddUserDialog.show(context: context, teachersRef: _teachersRef);
              },
            ),
            buildNavAction(
              icon: Icons.task_alt,
              text: 'คำขอเปิดวิชา',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RequestingPage(userData: widget.userData),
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
                    builder: (_) => NotificationAdmin(
                      userData: widget.userData,
                      adminData: widget.userData,
                    ),
                  ),
                );
              },
            ),
            buildNavAction(
              icon: Icons.settings,
              text: 'การตั้งค่า',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SettingPage(userData: widget.userData),
                  ),
                );
              },
            )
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
                      _subjectFuture = _subjectRef.get();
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
                          _subjectFuture = _subjectRef.get();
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
          return const Center(child: Text("ยังไม่มีรายวิชาในระบบ"));
        }

        final data = snapshot.data!.value;
        if (data is! Map) {
          return const Center(child: Text("รูปแบบข้อมูลไม่ถูกต้อง"));
        }

        List<Map<String, dynamic>> allSections = [];

        data.forEach((yearKey, yearData) {
          int year = int.tryParse(yearKey.toString()) ?? 0;

          if (selectedYear != null && year != selectedYear) return;

          Map<dynamic, dynamic> semestersMap = {};
          if (yearData is List) {
            for (int i = 0; i < yearData.length; i++) {
              if (yearData[i] != null) semestersMap[i.toString()] = yearData[i];
            }
          } else if (yearData is Map) {
            semestersMap = yearData;
          }

          semestersMap.forEach((semKey, subjects) {
            if (semKey.toString() != selectedSemester.toString()) return;

            if (subjects is Map) {
              subjects.forEach((subjIdKey, secDataRaw) {
                Map<dynamic, dynamic> sectionsMap = {};
                if (secDataRaw is List) {
                  for (int i = 0; i < secDataRaw.length; i++) {
                    if (secDataRaw[i] != null) {
                      sectionsMap[i.toString()] = secDataRaw[i];
                    }
                  }
                } else if (secDataRaw is Map) {
                  sectionsMap = secDataRaw;
                }

                sectionsMap.forEach((secIdKey, secDetails) {
                  if (secDetails is Map) {
                    Map<String, dynamic> secMap =
                        Map<String, dynamic>.from(secDetails);

                    secMap['year_key'] = yearKey.toString();
                    secMap['semester_key'] = semKey.toString();
                    secMap['subjectId_key'] = subjIdKey.toString();
                    secMap['secId_key'] = secIdKey.toString();

                    allSections.add(secMap);
                  }
                });
              });
            }
          });
        });

        if (_searchText.isNotEmpty) {
          allSections = allSections.where((sec) {
            final subjectName =
                (sec['subjectName'] ?? '').toString().toLowerCase();
            final subjectId = sec['subjectId_key'].toString().toLowerCase();
            final secId = sec['secId_key'].toString().toLowerCase();

            return subjectName.contains(_searchText) ||
                subjectId.contains(_searchText) ||
                secId.contains(_searchText);
          }).toList();
        }

        if (allSections.isEmpty) {
          return const Center(
            child: Text(
              "ไม่พบรายวิชา",
              style: TextStyle(color: primaryColor, fontSize: 16),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _refreshSubjects,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: allSections.length,
            itemBuilder: (context, index) {
              return _buildSubjectCard(allSections[index]);
            },
          ),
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
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 12.0),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: bgColor, size: 26.0),
              const SizedBox(height: 2),
              Text(
                text,
                style: const TextStyle(color: bgColor, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
