import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'admin_home.dart';
import '../Setting.dart';
import 'Notification_Admin.dart';
import 'Add_User.dart';

class RequestingPage extends StatefulWidget {
  final Map userData;

  const RequestingPage({super.key, required this.userData});

  @override
  State<RequestingPage> createState() => _RequestingPageState();
}

class _RequestingPageState extends State<RequestingPage> {
  static const Color bgColor = Color(0xFFF6FBFA); //3
  static const Color primaryColor = Color(0xFF037266); //2
  static const Color secondaryColor = Color(0xFF40978E); //4
  static const Color accentColor = Color(0xFF85BCB6); //5
  static const Color cardColor = Colors.white; //1

  late DatabaseReference db;
  late DatabaseReference _teachersRef;
  late DatabaseReference _requestsRef;
  @override
  void initState() {
    super.initState();
    db = FirebaseDatabase.instance.ref();
    _teachersRef = db.child('teacher');
    _requestsRef = db.child('Requests');
  }

  Future<void> approveRequest(String key, Map value) async {
    final teacherId = "${value["teacherId"]}";
    final subjectId = "${value["subjectId"]}";
    final subjectName = "${value["subjectName"]}";
    final String? semester = value["semester"];
   final bool hasSect = value["hasSect"] == true;
    int sec = 1;
    if (hasSect && value["sect"] != null) {
      sec = int.tryParse(value["sect"].toString()) ?? 1;
    }
    final String secKey = "sec$sec";

    final int year = DateTime.now().year + 543;
    final now = DateTime.now();

    final timestamp = now.millisecondsSinceEpoch;
    final timeStr = "${now.day}/${now.month}/${now.year + 543} "
        "${now.hour}:${now.minute.toString().padLeft(2, '0')} น.";

final Map<String, dynamic> subjectData = {
      "subjectId": subjectId,
      "subjectName": subjectName,
      "teacherId": teacherId,
      "sect": sec, 
      "registrationOpen": true,
      "semester": semester,
      "year": year,
      "approvedAt": timestamp,
      "approvedAtText": timeStr,
      "startTime": value["startTime"],
      "endTime": value["endTime"],
      "subjectStatus": "On-going", 
    };
    await db.child("subject/$year/$semester/$subjectId/$secKey").set(subjectData);  
    await db.child("subjectList/$year/$semester/$subjectId/$secKey").set(subjectData); 
    await db.child("teacher/$teacherId/mySubjects/$year/$semester/$subjectId/$secKey").set(subjectData);

    await db.child("notifications/teachers/$teacherId/approved").push().set({
      "teacherId": teacherId,
      "subjectId": subjectId,
      "subjectName": subjectName,
      "message":
          'คำขอเปิดรายวิชา "$subjectId - $subjectName"\nได้รับการอนุมัติแล้ว\n$timeStr',
      "status": "approved",
      "timestamp": timestamp,
    });

    await db.child("Requests/$key").remove();
  }

  Future<void> rejectRequest(String key, Map value) async {
    print("========== REJECT START ==========");

    final teacherId = "${value["teacherId"]}";
    final subjectId = "${value["subjectId"]}";
    final subjectName = "${value["subjectName"]}";

    if (teacherId.isEmpty || subjectId.isEmpty || subjectName.isEmpty) {
      print("ERROR: Missing data in reject request!");
      return;
    }

    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch;
    final timeStr =
        "${now.day}/${now.month}/${now.year + 543} ${now.hour}:${now.minute.toString().padLeft(2, '0')} น.";

    final notificationMessage =
        'คำขอเปิดรายวิชา "$subjectId - $subjectName" ของคุณ\nถูกปฏิเสธ\nเวลาที่คำขอได้รับการจัดการ: $timeStr';

    await db.child("notifications/teachers/$teacherId/rejected").push().set({
      "teacherId": teacherId,
      "subjectId": subjectId,
      "subjectName": subjectName,
      "message": notificationMessage,
      "status": "rejected",
      "timestamp": timestamp,
    });

    await db.child("Requests/$key").remove();

    print("========== REJECT END ==========\n");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: secondaryColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Requests",
          style: TextStyle(color: cardColor, fontSize: 20),
        ),
      ),
      body: StreamBuilder(
        stream: db.child("Requests").onValue,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
            return const Center(
              child: Text("No requests found", style: TextStyle(fontSize: 18)),
            );
          }

          final dynamic data = snapshot.data!.snapshot.value;

          Map<dynamic, dynamic> raw = {};
          try {
            raw = Map<dynamic, dynamic>.from(data);
          } catch (e) {
            return const Center(child: Text("Error reading data"));
          }

          final items = raw.entries.toList();

          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final key = items[index].key;
              final value = Map<String, dynamic>.from(items[index].value);

              final subjectId = value["subjectId"] ?? "";
              final subjectName = value["subjectName"] ?? "";
              final teacherId = value["teacherId"] ?? "";
              final userName = value["userName"] ?? "Unknown User";
              final email = value["userEmail"] ?? "Unknown Email";
              final bool hasSect = value["hasSect"] ?? false;
              final String? sect = value["sect"];
              final Map<String, dynamic>? startTime = value["startTime"] != null
                  ? Map<String, dynamic>.from(value["startTime"])
                  : null;

              final Map<String, dynamic>? endTime = value["endTime"] != null
                  ? Map<String, dynamic>.from(value["endTime"])
                  : null;
              final int? startHour = startTime?["hour"];
              final int? startMinute = startTime?["minute"];
              final int? endHour = endTime?["hour"];
              final int? endMinute = endTime?["minute"];
              final String? semester = value["semester"];

              return Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              "$subjectId - $subjectName",
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (semester != null)
                            Chip(
                              label: Text(
                                semester == "1"
                                    ? "เทอม 1"
                                    : semester == "2"
                                        ? "เทอม 2"
                                        : "ภาคฤดูร้อน",
                              ),
                              backgroundColor: secondaryColor.withOpacity(0.2),
                            ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      Text("ผู้ขอ: $userName"),
                      Text("$email"),
                      Text("$teacherId"),

                      if (hasSect && sect != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text("Sect: $sect"),
                        ),

                      if (startHour != null && endHour != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            "เวลาเรียน: "
                            "${startHour.toString().padLeft(2, '0')}:${startMinute.toString().padLeft(2, '0')} "
                            "- "
                            "${endHour.toString().padLeft(2, '0')}:${endMinute.toString().padLeft(2, '0')}",
                            style: const TextStyle(
                              fontSize: 13,
                              color: primaryColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                      const SizedBox(height: 12),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text("อนุมัติ"),
                            onPressed: () => approveRequest(key, value),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text("ปฏิเสธ"),
                            onPressed: () => rejectRequest(key, value),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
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
