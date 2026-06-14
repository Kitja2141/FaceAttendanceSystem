import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'takePhoto.dart';
import 'package:firebase_database/firebase_database.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final studentIdController = TextEditingController();
  final passwordController = TextEditingController();
  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  final DatabaseReference _studentRef =
      FirebaseDatabase.instance.ref('students');
  DataSnapshot? userSnapshot;
  String? studentIdError;
  bool isCheckingStudentId = false;
  String? passwordError;
  String? confirmPasswordError;
  bool get canProceed {
    return studentIdController.text.isNotEmpty &&
        studentIdError == null &&
        !isCheckingStudentId &&
        passwordController.text.isNotEmpty &&
        passwordError == null &&
        confirmPasswordController.text.isNotEmpty &&
        confirmPasswordError == null &&
        firstNameController.text.isNotEmpty &&
        lastNameController.text.isNotEmpty &&
        emailController.text.isNotEmpty;
  }

  Future<void> _checkStudentId(String id) async {
    if (id.length < 9) {
      setState(() {
        studentIdError = "กรูณากรอกรหัสนักศึกษาให้ครบ";
      });
      return;
    }

    setState(() {
      isCheckingStudentId = true;
    });

    final snapshot = await _studentRef.child(id).get();

    setState(() {
      if (snapshot.exists) {
        studentIdError = "ขออภัย รหัสนักศึกษานี้ถูกลงทะเบียนไปแล้ว";
      } else {
        studentIdError = null;
      }
      isCheckingStudentId = false;
    });
  }

  Future<void> register() async {
    final id = studentIdController.text.trim();
    final password = passwordController.text.trim();
    final firstName = firstNameController.text.trim();
    final lastName = lastNameController.text.trim();
    final email = emailController.text.trim();

    Map<String, dynamic> studentData = {
      "role": 'student',
      "studentId": id,
      "password": password,
      "firstName": firstName,
      "lastName": lastName,
      "email": email,
    };

    await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TakePhotoPage(studentData: studentData),
        ));
  }

  void _validatePassword(String value) {
    if (value.contains(' ')) {
      passwordError = "รหัสผ่านห้ามมีช่องว่าง";
    } else if (RegExp(r'[ก-๙]').hasMatch(value)) {
      passwordError = "รหัสผ่านห้ามใช้ภาษาไทย";
    } else if (value.length < 8) {
      passwordError = "รหัสผ่านต้องมีอย่างน้อย 8 ตัวอักษร";
    } else if (!RegExp(r'[A-Za-z]').hasMatch(value)) {
      passwordError = "รหัสผ่านต้องมีอักษรอย่างน้อย 1 ตัว";
    } else if (!RegExp(r'[!@#$%^&*()_+\-=\[\]{};"|,.<>/?]').hasMatch(value)) {
      passwordError = "รหัสผ่านต้องมีอักขระพิเศษอย่างน้อย 1 ตัว";
    } else if (!RegExp(r'^[A-Za-z0-9!@#$%^&*()_+\-=\[\]{};"|,.<>/?]+$')
        .hasMatch(value)) {
      passwordError = "ใช้ได้เฉพาะภาษาอังกฤษ ตัวเลข และอักษรพิเศษ";
    } else {
      passwordError = null; 
    }
  }
  void _validateConfirmPassword(String value) {
    if (value != passwordController.text) {
      confirmPasswordError = "รหัสผ่านไม่ตรงกัน";
    } else {
      confirmPasswordError = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("สมัครสมาชิก")),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(children: [
            TextField(
              controller: studentIdController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
              onChanged: (value) {
                _checkStudentId(value.trim());
              },
              decoration: InputDecoration(
                labelText: "รหัสนักศึกษา",
                errorText: studentIdError,
                suffixIcon: isCheckingStudentId
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: firstNameController,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'[0-9]')),
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              onChanged: (value) => setState(() {}),
              decoration: const InputDecoration(
                labelText: "ชื่อจริง",
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: lastNameController,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'[0-9]')),
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              onChanged: (value) => setState(() {}),
              decoration: const InputDecoration(
                labelText: "นามสกุล",
              ),
            ),
            const SizedBox(height: 24),
            TextField(
                controller: emailController,
                onChanged: (value) => setState(() {}),
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                ],
                decoration: const InputDecoration(labelText: "อีเมล")),
            const SizedBox(height: 24),
            TextField(
              obscureText: _obscurePassword,
              controller: passwordController,
              onChanged: (value) => setState(() {
                _validatePassword(value);
              }),
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              decoration: InputDecoration(labelText: "รหัสผ่าน",
                errorText: passwordError,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              obscureText: _obscureConfirmPassword,
              controller: confirmPasswordController,
              onChanged: (value) => setState(() {
                _validateConfirmPassword(value);
              }),
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              decoration: InputDecoration(
                labelText: "ยืนยันรหัสผ่าน",
                errorText: confirmPasswordError,
                helperStyle: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscureConfirmPassword = !_obscureConfirmPassword;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: canProceed ? register : null,
              child: const Text("ขั้นตอนถัดไป"),
            ),
          ]),
        ),
      ),
    );
  }
}
