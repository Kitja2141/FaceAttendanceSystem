import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

import 'student_home.dart';
import '/setting.dart';

class NotificationStudent extends StatefulWidget {
  final Map userData;

  const NotificationStudent({super.key, required this.userData});

  @override
  State<NotificationStudent> createState() => _NotificationStudentState();
}

class _NotificationStudentState extends State<NotificationStudent> {
  static const Color bgColor = Color(0xFFF6FBFA);
  static const Color primaryColor = Color(0xFF037266);
  static const Color secondaryColor = Color(0xFF40978E);
  static const Color accentColor = Color(0xFF85BCB6);
  static const Color cardColor = Colors.white;
  late DatabaseReference _notifyRef;
  List<_NotifItem> notifications = [];
  late String studentId;

  @override
  void initState() {
    super.initState();

    studentId = widget.userData["studentId"] ?? "";

    _notifyRef =
        FirebaseDatabase.instance.ref("notifications/students/$studentId");

    _notifyRef.onValue.listen((event) {
      final raw = event.snapshot.value;
      List<_NotifItem> items = [];

      if (raw is Map) {
        raw.forEach((key, value) {
          if (value is Map) {
            items.add(
              _NotifItem(
                title: value["title"] ?? "",
                message: value["message"] ?? "",
                timestamp: value["timestamp"],
              ),
            );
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

  List<_NotifItem> _parseNotifications(dynamic data) {
    List<_NotifItem> result = [];

    if (data == null) return [];

    if (data is Map) {
      data.forEach((k, v) {
        final item = _parseNotifItem(v);
        if (item != null) result.add(item);
      });
    } else if (data is List) {
      for (var v in data) {
        final item = _parseNotifItem(v);
        if (item != null) result.add(item);
      }
    }

    return result.reversed.toList();
  }

  _NotifItem? _parseNotifItem(dynamic v) {
    if (v == null) return null;

    if (v is Map) {
      final String title = v['title']?.toString() ?? "";
      final String message = v['message']?.toString() ?? "";
      final int? time = v['timestamp'];

      if (message.isNotEmpty) {
        return _NotifItem(
          title: title,
          message: message,
          timestamp: time,
        );
      }
    }

    return _NotifItem(
      title: "",
      message: v.toString(),
      timestamp: null,
    );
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
          "การแจ้งเตือน",
          style: TextStyle(color: Colors.white, fontSize: 20),
        ),
      ),
      body: Center(
        child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.75,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: notifications.isEmpty
                ? const Center(
                    child: Text(
                      "ไม่มีการแจ้งเตือน",
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: notifications.length,
                    itemBuilder: (_, i) {
                      final n = notifications[i];

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          border: Border.all(color: primaryColor),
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
                    },
                  )),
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