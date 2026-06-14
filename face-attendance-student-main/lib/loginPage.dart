import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'student/register.dart';
import 'student/student_home.dart';
import 'teacher/teacher_home.dart';
import 'admin/admin_home.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'forgotPassword.dart';


class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  //final String serverUrl = 'http://172.20.10.2:5222'; //คอมปั๊บเน็ตเชื่อมสาย
  //final String serverUrl = 'http://172.20.10.12:5222'; //คอมปั๊บเน็ตไม่เชื่อมสาย
  final String serverUrl = "http://172.20.10.7:5222"; // เน็ตปั๊บ macos
  //final String serverUrl = "http://10.224.149.137:5222"; // เน็ตบักจา
  //final String serverUrl = "http://10.224.149.5:5222";
  final _userIdController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _errorMessage;
  bool _obscurePassword = true;
  //final _dbRef = FirebaseDatabase.instance.ref();
  Map<String, dynamic>? data;
  Future<void> _login() async {
    final id = _userIdController.text.trim();
    final pw = _passwordController.text.trim();
    final prefs = await SharedPreferences.getInstance();

    setState(() {
      _errorMessage = null; 
    });
    if (id.isEmpty || pw.isEmpty) {
      setState(() {
        _errorMessage = "กรุณากรอกข้อมูลให้ครบ";
      });
      return;
    }
    final token = prefs.getString("token");
    final res = await http.post(
      Uri.parse("$serverUrl/login"),
      headers: {"Content-Type": "application/json", "Authorization": "Bearer $token",},
      body: jsonEncode({"userId": id, "password": pw}),
    );
    /* if (res.statusCode != 200) {
      _showMessage("เชื่อมต่อเซิร์ฟเวอร์ไม่สำเร็จ");
      return;
    } */
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final status = json["status"].toString();
    final role = json["role"].toString();
    if (status == "success") {
      final Map<String, dynamic> data =
      Map<String, dynamic>.from(json["userData"]);
      if (json["token"] != null) {
        await prefs.setString("token", json["token"]);
        await prefs.setString("role", json["role"]);
        await prefs.setString("userData",jsonEncode(json["userData"]),);
      }
      final nextPage = role == "student"
          ? StudentHome(userData: data)
          : role == "teacher"
              ? TeacherHome(userData: data)
              : AdminHome(userData: data);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => nextPage),
      );
    } else if (status == "wrong_password") {
      setState(() {
        _errorMessage = "รหัสผ่านไม่ถูกต้อง";
      });
    } else if (status == "not found") {
      setState(() {
        _errorMessage = "ไม่พบผู้ใช้";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_errorMessage != null)
                Align(
                  alignment: Alignment.centerLeft, 
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
            TextField(
              controller: _userIdController,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
                FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
              ],
              decoration: const InputDecoration(
                labelText: "รหัสประจำตัว",
                helperStyle: TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              obscureText: _obscurePassword,
              controller: _passwordController,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              decoration: InputDecoration(
                labelText: "รหัสผ่าน",
                helperStyle: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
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
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ForgotPasswordPage ()),
                );
              },
                child: const Text("ลืมรหัสผ่าน?"),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _login,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
              child: const Text("เข้าสู่ระบบ"),
            ),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterPage()),
                );
              },
              child: const Text("ยังไม่มีบัญชี? สมัครสมาชิก"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label,
      {bool obscure = false}) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      inputFormatters: [
        FilteringTextInputFormatter.deny(RegExp(r'\s')),
        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
 