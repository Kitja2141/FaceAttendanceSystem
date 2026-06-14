
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';

class AddUserDialog {
  static String generateRandomEmail() {
    const chars = "abcdefghijklmnopqrstuvwxyz0123456789";
    final rand = Random();
    String randomTxt = List.generate(
      6,
      (_) => chars[rand.nextInt(chars.length)],
    ).join();
    return "$randomTxt@gmail.com";
  }

  static String generateRandomPassword() {
    const letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ";
    const numbers = "0123456789";
    const specials = "!@#\$%^&*()_+-=";
    const allChars =
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#\$%^&*()_+-=";

    final rand = Random();

    int length = rand.nextInt(5) + 8;

    List<String> password = [];

    password.add(letters[rand.nextInt(letters.length)]);
    password.add(numbers[rand.nextInt(numbers.length)]);
    password.add(specials[rand.nextInt(specials.length)]);

    for (int i = password.length; i < length; i++) {
      password.add(allChars[rand.nextInt(allChars.length)]);
    }

    password.shuffle(rand);

    return password.join();
  }

  static void show({
    required BuildContext context,
    required DatabaseReference teachersRef,
  }) {
    final emailCtrl = TextEditingController(text: generateRandomEmail());
    final firstCtrl = TextEditingController();
    final lastCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: generateRandomPassword());
    final teacherIdCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        String? emailError;
        String? firstError;
        String? lastError;
        String? passError;
        String? idError;

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text("เพิ่มอาจารย์ใหม่"),
              content: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                      controller: emailCtrl,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: "Email",
                        errorText: emailError,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: firstCtrl,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Zก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "ชื่อ",
                        errorText: firstError,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: lastCtrl,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Zก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "นามสกุล",
                        errorText: lastError,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: passCtrl,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: "รหัสผ่าน",
                        errorText: passError,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: teacherIdCtrl,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "Teacher ID",
                        errorText: idError,
                      ),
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
                  child: const Text("บันทึก"),
                  onPressed: () async {
                    setStateDialog(() {
                      emailError = null;
                      firstError = null;
                      lastError = null;
                      passError = null;
                      idError = null;
                    });

                    String email = emailCtrl.text.trim();
                    String first = firstCtrl.text.trim();
                    String last = lastCtrl.text.trim();
                    String pass = passCtrl.text.trim();
                    String tid = teacherIdCtrl.text.trim();

                    bool hasError = false;

                    if (first.isEmpty) {
                      firstError = "กรุณากรอกชื่อผู้ใช้";
                      hasError = true;
                    } else if (!RegExp(r'^[a-zA-Z]+$').hasMatch(first) &&
                        !RegExp(r'^[ก-๙]+$').hasMatch(first)) {
                      firstError = "ชื่อ ต้องเป็นภาษาเดียวกัน";
                      hasError = true;
                    }

                    if (last.isEmpty) {
                      lastError = "กรุณากรอกนามสกุล";
                      hasError = true;
                    } else if (!RegExp(r'^[a-zA-Z]+$').hasMatch(last) &&
                        !RegExp(r'^[ก-๙]+$').hasMatch(last)) {
                      lastError = "นามสกุล ต้องเป็นภาษาเดียวกัน";
                      hasError = true;
                    }

                    bool firstIsThai = RegExp(r'^[ก-๙]+$').hasMatch(first);
                    bool firstIsEng = RegExp(r'^[a-zA-Z]+$').hasMatch(first);

                    bool lastIsThai = RegExp(r'^[ก-๙]+$').hasMatch(last);
                    bool lastIsEng = RegExp(r'^[a-zA-Z]+$').hasMatch(last);

                    if ((firstIsThai && !lastIsThai) ||
                        (firstIsEng && !lastIsEng)) {
                      lastError = "ชื่อและนามสกุลต้องเป็นภาษาเดียวกัน";
                      hasError = true;
                    }
                    if (tid.isEmpty) {
                      idError = "กรุณากรอก Teacher ID";
                      hasError = true;
                    } else if (RegExp(r'[ก-๙]').hasMatch(tid)) {
                      idError = "Teacher ID ห้ามมีอักษรไทย";
                      hasError = true;
                    } else if (tid.length != 5) {
                      idError = "Teacher ID ต้องมี 5 ตัวอักษร";
                      hasError = true;
                    } else if (!RegExp(r'^[a-zA-Z0-9]+$').hasMatch(tid)) {
                      idError = "ใช้ได้เฉพาะภาษาอังกฤษและตัวเลข";
                      hasError = true;
                    }

                    if (hasError) {
                      setStateDialog(() {});
                      return;
                    }

                    final snapshot = await teachersRef.child(tid).get();
                    if (snapshot.exists) {
                      setStateDialog(() {
                        idError = "Teacher ID นี้มีอยู่แล้ว";
                      });
                      return;
                    }

                    final allTeachers = await teachersRef.get();

                    if (allTeachers.exists) {
                      Map data = Map.from(allTeachers.value as Map);

                      for (var t in data.values) {
                        if (t["email"] == email) {
                          setStateDialog(() {
                            emailError = "Email นี้ถูกใช้แล้ว";
                          });
                          return;
                        }
                      }
                    }

                    await teachersRef.child(tid).set({
                      "teacherId": tid,
                      "firstName": first,
                      "lastName": last,
                      "email": email,
                      "password": pass,
                      "role": "teacher",
                      "1stEmailChange": false,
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
}