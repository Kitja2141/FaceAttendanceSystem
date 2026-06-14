import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
Future<String?> getToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString("token");
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const Color bgColor = Color(0xFFF6FBFA);
  static const Color primaryColor = Color(0xFF037266);
  static const Color secondaryColor = Color(0xFF40978E);
  
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  
  String? _errorMessage;
  String? _successMessage;
  bool _isLoading = false;
  bool _otpSent = false;
  bool _otpVerified = false;
  String _step = 'email'; 
  String? _userId;
  String? _userRole;
  String? _userEmail;
  String? _otpToken;

  //final String serverUrl = 'http://172.20.10.2:5222'; //คอมปั๊บเน็ตเชื่อมสาย
  //final String serverUrl = 'http://172.20.10.12:5222'; //คอมปั๊บเน็ตไม่เชื่อมสาย
  final String serverUrl = "http://172.20.10.7:5222"; // เน็ตปั๊บ macos
  //final String serverUrl = "http://10.224.149.137:5222"; // เน็ตบักจา
  //final String serverUrl = "http://10.224.149.5:5222";

  Future<void> _sendResetOTP() async {
    final userId = _emailController.text.trim();
    
    if (userId.isEmpty) {
      setState(() {
        _errorMessage = "กรุณากรอกรหัสผู้ใช้";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse("$serverUrl/request-otp"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "userId": userId,
          "type":"reset_password"
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _userEmail = data['email'];
            _userId = data['userId'];
            _step = 'otp';
          });
        } else {
          setState(() {
            _errorMessage = data['message'] ?? "ไม่พบอีเมลนี้ในระบบ";
          });
        }
      } else {
        setState(() {
          _errorMessage = "เกิดข้อผิดพลาดในการเชื่อมต่อ";
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "เกิดข้อผิดพลาด: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _verifyOTP() async {
    final otp = _otpController.text.trim();
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");
    
    if (otp.length != 6) {
      setState(() {
        _errorMessage = "กรุณากรอก OTP 6 หลักให้ถูกต้อง";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse("$serverUrl/verify-otp"),
        headers: {"Content-Type": "application/json",},
        body: jsonEncode({
          "userId": _userId,
          "otp": otp,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _otpToken = data['resetToken'];
            _step = 'password';
          });
        } else {
          setState(() {
            _errorMessage = data['message'] ?? "OTP ไม่ถูกต้องหรือหมดอายุ";
          });
        }
      } else {
        setState(() {
          _errorMessage = "เกิดข้อผิดพลาดในการยืนยัน OTP";
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "เกิดข้อผิดพลาด: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _resetPassword() async {
    final newPassword = _newPasswordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();
    
    if (newPassword.length < 8) {
      setState(() {
        _errorMessage = "รหัสผ่านต้องมีความยาวอย่างน้อย 8 ตัวอักษร";
      });
      return;
    }
    
    if (!RegExp(r'[0-9]').hasMatch(newPassword)) {
      setState(() {
        _errorMessage = "รหัสผ่านต้องมีตัวเลขอย่างน้อย 1 ตัว";
      });
      return;
    }
    
    if (!RegExp(r'[a-zA-Z]').hasMatch(newPassword)) {
      setState(() {
        _errorMessage = "รหัสผ่านต้องมีตัวอักษรอย่างน้อย 1 ตัว";
      });
      return;
    }
    
    if (newPassword != confirmPassword) {
      setState(() {
        _errorMessage = "รหัสผ่านไม่ตรงกัน";
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse("$serverUrl/reset-password"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "email": _userEmail,
          "newPassword": newPassword,
          "userId": _userId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _successMessage = "เปลี่ยนรหัสผ่านสำเร็จ!";
          });
          
          _showSuccessDialog();
        } else {
          setState(() {
            _errorMessage = data['message'] ?? "เปลี่ยนรหัสผ่านไม่สำเร็จ";
          });
        }
      } else {
        final data = jsonDecode(response.body);
        if (data['status'] == 'same_password') {
          setState(() {
            _errorMessage = "รหัสต้องไม่ซ้ำกับรหัสเดิม";
          });
        }
        setState(() {
          _errorMessage = "เกิดข้อผิดพลาดในการเปลี่ยนรหัสผ่าน";
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "เกิดข้อผิดพลาด: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text(
          "เปลี่ยนรหัสผ่านสำเร็จ",
          style: TextStyle(color: primaryColor),
        ),
        content: const Text("คุณได้เปลี่ยนรหัสผ่านเรียบร้อยแล้ว\nกรุณาเข้าสู่ระบบอีกครั้ง"),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); 
              Navigator.pop(context); 
            },
            child: const Text("ตกลง"),
          ),
        ],
      ),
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
          "ลืมรหัสผ่าน",
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 30),
                  
                  if (_step == 'email') ...[
                    const Text(
                      "กรุณากรอกรหัสประจำตัวที่ใช้สมัครสมาชิก",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: "รหัสประจำตัว",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    
                  ],
                  
                  if (_step == 'otp') ...[
                    const Text(
                      "กรุณากรอกรหัส OTP ที่ส่งไปยังอีเมล",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _userEmail ?? "",
                      style: const TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _otpController,
                      decoration: InputDecoration(
                        labelText: "รหัส OTP (6 หลัก)",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                    ),
                    const SizedBox(height: 10),
                  ],
                  
                  if (_step == 'password') ...[
                    const Text(
                      "กรุณาตั้งรหัสผ่านใหม่",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _newPasswordController,
                      obscureText: true,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "รหัสผ่านใหม่",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _confirmPasswordController,
                      obscureText: true,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "ยืนยันรหัสผ่านใหม่",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "• ต้องมีความยาวอย่างน้อย 8 ตัวอักษร\n• ต้องมีตัวเลขอย่างน้อย 1 ตัว\n• ต้องมีตัวอักษรอย่างน้อย 1 ตัว",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 20),
                  
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.red),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ),               
                  
                  const SizedBox(height: 30),
                  
                  SizedBox(
                    width: double.infinity,
                    child: _isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: primaryColor,
                            ),
                          )
                        : ElevatedButton(
                            onPressed: () {
                              if (_step == 'email') {
                                _sendResetOTP();
                              } else if (_step == 'otp') {
                                _verifyOTP();
                              } else if (_step == 'password') {
                                _resetPassword();
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              _step == 'email' ? "ส่ง OTP" 
                              : _step == 'otp' ? "ยืนยัน OTP" 
                              : "เปลี่ยนรหัสผ่าน",
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}