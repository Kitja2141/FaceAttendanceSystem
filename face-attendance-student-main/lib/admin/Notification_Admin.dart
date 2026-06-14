import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../Setting.dart';
import 'Requesting.dart';
import 'Add_User.dart';
import 'admin_home.dart';

class NotificationAdmin extends StatefulWidget {
  final Map adminData;

  const NotificationAdmin({
    super.key,
    required this.adminData,
    required Map userData,
  });

  @override
  State<NotificationAdmin> createState() => _NotificationAdminState();
}

class _NotificationAdminState extends State<NotificationAdmin> {
  static const Color bgColor = Color(0xFFF6FBFA); //3
  static const Color primaryColor = Color(0xFF037266); //2
  static const Color secondaryColor = Color(0xFF40978E); //4
  static const Color accentColor = Color(0xFF85BCB6); //5
  static const Color cardColor = Colors.white; //1
  late DatabaseReference _notifyRef;
  late DatabaseReference _teachersRef;
  List<_NotifItem> notifications = [];
  late String adminId;

  @override
  void initState() {
    super.initState();

    final userId = widget.adminData['adminId'] ?? widget.adminData['id'] ?? "";

    adminId = widget.adminData["adminId"] ?? "";

    final db = FirebaseDatabase.instance;

    _notifyRef = db.ref('notifications_admins/$adminId');
    _teachersRef = db.ref('teacher');

    _notifyRef.onValue.listen((event) {
      final items = _parse(event.snapshot.value);
      setState(() => notifications = items);
    });
  }

  List<_NotifItem> _parse(dynamic data) {
    List<_NotifItem> r = [];
    if (data == null) return [];

    if (data is Map) {
      data.forEach((k, v) {
        final item = _conv(v);
        if (item != null) r.add(item);
      });
    } else if (data is List) {
      for (var v in data) {
        final item = _conv(v);
        if (item != null) r.add(item);
      }
    }

    return r.reversed.toList();
  }

  _NotifItem? _conv(dynamic v) {
    if (v == null) return null;

    if (v is Map) {
      return _NotifItem(
        message: v['message']?.toString() ?? "",
        timestamp: v['timestamp']?.toString(),
      );
    }
    return _NotifItem(message: v.toString());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: secondaryColor,
          elevation: 0,
          iconTheme: const IconThemeData(color: cardColor),
          title: const Text(
            "Admin Notifications",
            style: TextStyle(color: cardColor, fontSize: 20),
          ),
          
        ),
        body: Center(
          child: Container(
            width: 420,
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
                              n.message,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15),
                            ),
                            if (n.timestamp != null)
                              Text(
                                n.timestamp!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: primaryColor,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
        );
  }
}

class _NotifItem {
  final String message;
  final String? timestamp;

  _NotifItem({required this.message, this.timestamp});
}
