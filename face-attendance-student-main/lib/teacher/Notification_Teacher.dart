import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import '/Setting.dart';

class NotificationTeacher extends StatefulWidget {
  final Map userData;

  const NotificationTeacher({super.key, required this.userData});

  @override
  State<NotificationTeacher> createState() => _NotificationTeacherState();
}

class _NotificationTeacherState extends State<NotificationTeacher> {
  static const Color bgColor = Color(0xFFF6FBFA);
  static const Color primaryColor = Color(0xFF037266);
  static const Color secondaryColor = Color(0xFF40978E);
  static const Color accentColor = Color(0xFF85BCB6);
  static const Color cardColor = Colors.white;
  late DatabaseReference _notifyRef;
  List<_NotifItem> notifications = [];
  late String teacherId;

  @override
  void initState() {
    super.initState();

    teacherId = widget.userData["teacherId"] ?? "";

    _notifyRef =
        FirebaseDatabase.instance.ref("notifications/teachers/$teacherId");

    _notifyRef.onValue.listen((event) {
      final raw = event.snapshot.value;
      List<_NotifItem> items = [];

      if (raw is Map) {
        raw.forEach((key, value) {
          if (value is Map && value.containsKey("message")) {
            items.add(
              _NotifItem(
                title: value["title"] ?? "",
                message: value["message"] ?? "",
                timestamp: value["timestamp"],
              ),
            );
          } else if (value is Map) {
            value.forEach((k, v) {
              if (v is Map && v.containsKey("message")) {
                items.add(
                  _NotifItem(
                    title: v["title"] ?? "",
                    message: v["message"] ?? "",
                    timestamp: v["timestamp"],
                  ),
                );
              }
            });
          }
        });
      }

      items.sort((a, b) => (b.timestamp ?? 0).compareTo(a.timestamp ?? 0));

      setState(() => notifications = items);
    });
  }

  String formatTime(int? ts) {
    if (ts == null) return "";

    final d = DateTime.fromMillisecondsSinceEpoch(
      ts,
      isUtc: true,
    ).add(const Duration(hours: 7));

    return "${d.day}/${d.month}/${d.year + 543} "
        "${d.hour.toString().padLeft(2, '0')}:"
        "${d.minute.toString().padLeft(2, '0')} น.";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: secondaryColor,
        iconTheme: const IconThemeData(color: cardColor),
        title: const Text(
          "การแจ้งเตือน",
          style: TextStyle(color: cardColor, fontSize: 20),
        ),
        
      ),
      body: Center(
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          height: MediaQuery.of(context).size.height * 0.75,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: notifications.isEmpty
              ? const Center(
                  child: Text(
                    "ไม่มีการแจ้งเตือน",
                    style: TextStyle(color: primaryColor),
                  ),
                )
              : ListView.builder(
                  itemCount: notifications.length,
                  itemBuilder: (_, i) {
                    final n = notifications[i];

                    Color borderColor = primaryColor;
                    Color statusColor = primaryColor;

                    if (n.message.contains("ได้รับการอนุมัติแล้ว")) {
                      borderColor = Colors.green;
                      statusColor = Colors.green;
                    } else if (n.message.contains("ถูกปฏิเสธ")) {
                      borderColor = Colors.red;
                      statusColor = Colors.red;
                    }

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        border: Border.all(color: borderColor),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            n.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            n.message,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatTime(n.timestamp),
                            style: const TextStyle(
                              fontSize: 11,
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
        ),
      ),
    );
  }
}

class _NotifItem {
  final String title;
  final String message;
  final int? timestamp;

  _NotifItem({
    required this.title,
    required this.message,
    required this.timestamp,
  });
}