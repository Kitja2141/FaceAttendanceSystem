import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';
import 'forgotPassword.dart';

Future<String?> getToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString("token");
}

class SettingPage extends StatefulWidget {
  final Map userData;

  const SettingPage({super.key, required this.userData});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  static const Color bgColor = Color(0xFFF6FBFA);
  static const Color primaryColor = Color(0xFF037266);
  static const Color secondaryColor = Color(0xFF40978E);
  static const Color accentColor = Color(0xFF85BCB6);
  static const Color cardColor = Colors.white;

  String? profileImageUrl;
  late DatabaseReference _notificationRef;
  late DatabaseReference _userRef;
  late DatabaseReference _teachersRef;

  String? _otpCode;
  String? _passwordOtp;
  String? _pendingPassword;

  bool _obscureOldPass = true;
  bool _obscureNewPass = true;
  bool _obscureConfirmPass = true;

  bool _isResettingPassword = false;
  String? _resetError;
  String? _resetSuccess;
  String? _resetOtp;
  String? _resetToken;
  TextEditingController _newPasswordController = TextEditingController();
  TextEditingController _confirmPasswordController = TextEditingController();
  TextEditingController _resetOtpController = TextEditingController();

  //final String serverUrl = 'http://172.20.10.7';
  final String serverUrl = 'http://172.20.10.7:5222'; // macos
  //final String serverUrl = 'http://172.20.10.2; //เน็ตนิววววว
  //final String serverUrl = 'http://10.224.149.137;//เน็ตบักจา
  //final String serverUrl = 'http://172.20.10.2; //คอมปั๊บ
  //final String serverUrl = 'http://172.20.10.12; //คอมปั๊บเน็ตไม่เชื่อมสาย

  @override
  void initState() {
    super.initState();
    String path = "";
    if (widget.userData['role'] == 'student') {
      path = "students/${widget.userData['studentId']}";
    } else if (widget.userData['role'] == 'teacher') {
      path = "teacher/${widget.userData['teacherId']}";
    } else if (widget.userData['role'] == 'admin') {
      path = "admin/${widget.userData['adminId']}";
    }

    final db = FirebaseDatabase.instance;

    FirebaseDatabase.instance.ref('notifications');
    _userRef = db.ref(path);
    _teachersRef = db.ref('teacher');
  }

  String? validatePassword(String pass) {
    if (pass.length < 8) return "ต้องมีอย่างน้อย 8 ตัวอักษร";
    if (!RegExp(r'[0-9]').hasMatch(pass)) return "ต้องมีตัวเลขอย่างน้อย 1 ตัว";
    if (!RegExp(r'[a-zA-Z]').hasMatch(pass))
      return "ต้องมีตัวอักษรอย่างน้อย 1 ตัว";
    if (!RegExp(r'[!@#\$&*~%^()_\-+=<>?/{}[\]|]').hasMatch(pass)) {
      return "ต้องมีอักษรพิเศษอย่างน้อย 1 ตัว";
    }
    return null;
  }

  Future<bool> getFirstEmailChange() async {
    final snapshot = await _userRef.child("1stEmailChange").get();

    if (!snapshot.exists) return true;

    return snapshot.value as bool;
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      "Content-Type": "application/json",
      "Authorization": "Bearer $token",
    };
  }

  Future<Map<String, dynamic>> _post(String path, Map body) async {
    final res = await http.post(
      Uri.parse("$serverUrl/$path"),
      headers: await _authHeaders(),
      body: jsonEncode(body),
    );

    return jsonDecode(res.body);
  }

  Future<void> _addNotification({
    required String title,
    required String message,
  }) async {
    final role = widget.userData['role'];

    String userId = '';
    String roleNode = '';

    if (role == 'student') {
      userId = widget.userData['studentId'];
      roleNode = 'students';
    }

    if (role == 'teacher') {
      userId = widget.userData['teacherId'];
      roleNode = 'teachers';
    }

    if (role == 'admin') {
      userId = widget.userData['adminId'];
      roleNode = 'admins';
    }

    await FirebaseDatabase.instance
        .ref('notifications/$roleNode/$userId')
        .push()
        .set({
      'title': title,
      'message': message,
      'timestamp': ServerValue.timestamp,
      'isRead': false,
    });
  }

  Future<void> _editEmail() async {
    int step = 0;
    String? error;
    String? newEmail;

    final otpController = TextEditingController();
    final emailController = TextEditingController();

    // เช็คว่าเปลี่ยนอีเมลครั้งแรกใช่มั้ย
    bool firstEmailChange = await getFirstEmailChange();

    if (firstEmailChange) {
      step = -1;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Widget content;
            String confirmText = "ถัดไป";

            if (step == -1) {
              confirmText = "ถัดไป";
              content = emailField(emailController, TextInputType.emailAddress,
                  "อีเมลใหม่", error);
            } else if (step == -2) {
              confirmText = "ยืนยัน";
              content = emailField(
                  otpController, TextInputType.number, "อีเมลใหม่", error);
            }

            //STEP 0: แจ้งว่าจะส่ง OTP ไปอีเมลเดิม
            else if (step == 0) {
              content = Text(
                "OTP จะถูกส่งไปยังอีเมลเดิมของคุณ\n${widget.userData['email']}",
                style: const TextStyle(fontSize: 14),
              );
            }

            //STEP 1: กรอก OTP จากอีเมลเก่า
            else if (step == 1) {
              content = emailField(otpController, TextInputType.number,
                  "OTP จากอีเมลเดิม", error);
            }

            //STEP 2: กรอกอีเมลใหม่
            else if (step == 2) {
              content = emailField(emailController, TextInputType.emailAddress,
                  "อีเมลใหม่", error);
            }

            //STEP 3: กรอก OTP จากอีเมลใหม่
            else {
              content = emailField(otpController, TextInputType.number,
                  "OTP จากอีเมลใหม่", error);
            }
            return AlertDialog(
              title: const Text("เปลี่ยนอีเมล"),
              content: content,
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("ยกเลิก"),
                ),
                TextButton(
                  onPressed: () async {
                    
                    if (step == -1) {
                      final inputEmail = emailController.text.trim();
                      final oldEmail = widget.userData['email'] ?? "";

                      setStateDialog(() => error = null);

                      if (inputEmail.isEmpty) {
                        setStateDialog(() => error = "กรุณากรอกอีเมล");
                        return;
                      }
                      final emailRegex =
                          RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,4}$');
                      if (!emailRegex.hasMatch(inputEmail)) {
                        setStateDialog(() => error = "รูปแบบอีเมลไม่ถูกต้อง");
                        return;
                      }

                      if (inputEmail == oldEmail) {
                        setStateDialog(() {
                          error = "อีเมลใหม่ต้องไม่เหมือนอีเมลเดิม";
                        });
                        return;
                      }

                      newEmail = inputEmail;

                      final json = await _post("request-otp", {
                        "type": "change_email_new",
                        "newEmail": newEmail,
                      });

                      if (json["status"] == "success") {
                        otpController.clear();

                        setStateDialog(() {
                          step = -2; // ไปกรอก OTP
                          error = null;
                        });
                      } else {
                        setStateDialog(() {
                          error = json["message"] ?? "เกิดข้อผิดพลาด";
                        });
                      }
                    } else if (step == -2) {
                      final otp = otpController.text.trim();

                      if (otp.isEmpty) {
                        setStateDialog(() => error = "กรุณากรอก OTP");
                        return;
                      }

                      final json = await _post("verify-otp", {"otp": otp});

                      if (json["status"] == "success") {
                        await _userRef.update({
                          "email": newEmail,
                          "1stEmailChange": false,
                        });

                        final prefs = await SharedPreferences.getInstance();

                        widget.userData['email'] = newEmail;
                        widget.userData['1stEmailChange'] = false;

                        await prefs.setString(
                          "userData",
                          jsonEncode(widget.userData),
                        );

                        setState(() {});

                        _showSuccessDialog('เปลี่ยนอีเมลสำเร็จ');
                      } else {
                        setStateDialog(() => error = "OTP ไม่ถูกต้อง");
                      }
                    }
                    if (step == 0) {
                      final json = await _post(
                          "request-otp", {"type": "change_email_old"});

                      if (json["status"] == "success") {
                        setStateDialog(() => step = 1);
                      } else {
                        setStateDialog(() {
                          error = json["message"] ?? "เกิดข้อผิดพลาด";
                        });
                      }
                    } else if (step == 1) {
                      final otp = otpController.text.trim();

                      if (otp.isEmpty) {
                        setStateDialog(() => error = "กรุณากรอก OTP");
                        return;
                      }
                      final json = await _post("verify-otp", {"otp": otp});

                      if (json["status"] == "success") {
                        otpController.clear();
                        FocusScope.of(context).unfocus();
                        setStateDialog(() {
                          step = 2;
                          error = null;
                        });
                      } else {
                        setStateDialog(() => error = "OTP ไม่ถูกต้อง");
                      }
                    } else if (step == 2) {
                      newEmail = emailController.text.trim();

                      setStateDialog(() => error = null);

                      if (newEmail!.isEmpty) {
                        setStateDialog(() => error = "กรุณากรอกอีเมล");
                        return;
                      }

                      final emailRegex =
                          RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,4}$');
                      if (!emailRegex.hasMatch(newEmail!)) {
                        setStateDialog(() => error = "รูปแบบอีเมลไม่ถูกต้อง");
                        return;
                      }

                      if (newEmail == widget.userData['email']) {
                        setStateDialog(() {
                          error = "อีเมลใหม่ต้องไม่เหมือนอีเมลเดิม";
                        });
                        return;
                      }

                      final json = await _post("request-otp", {
                        "type": "change_email_new",
                        "newEmail": newEmail,
                      });

                      if (json["status"] == "success") {
                        FocusScope.of(context).unfocus();
                        otpController.clear();
                        setStateDialog(() {
                          step = 3;
                          error = null;
                        });
                      } else {
                        setStateDialog(() {
                          error = json["message"] ?? "เกิดข้อผิดพลาด";
                        });
                      }
                    } else {
                      final otp = otpController.text.trim();

                      if (otp.isEmpty) {
                        setStateDialog(() => error = "กรุณากรอก OTP");
                        return;
                      }

                      final json = await _post("verify-otp", {"otp": otp});

                      if (json["status"] == "success") {
                        final changeRes = await http.post(
                          Uri.parse("$serverUrl/change-email"),
                          headers: await _authHeaders(),
                        );

                        final changeJson = jsonDecode(changeRes.body);

                        if (changeJson["status"] == "success") {
                          FocusScope.of(context).unfocus();
                          widget.userData['email'] = newEmail;
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setString(
                            "userData",
                            jsonEncode(widget.userData),
                          );
                          setState(() {});

                          _showSuccessDialog('เปลี่ยนอีเมลสำเร็จ');
                        } else {
                          setStateDialog(() {
                            error = changeJson["message"] ?? "เกิดข้อผิดพลาด";
                          });
                        }
                      } else {
                        setStateDialog(() => error = "OTP ไม่ถูกต้อง");
                      }
                    }
                  },
                  child: Text(confirmText),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget emailField(TextEditingController controller, TextInputType kbType,
      String? label, String? error) {
    return TextField(
      controller: controller,
      keyboardType: kbType,
      inputFormatters: [
        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        errorText: error,
      ),
    );
  }

  Future<void> _editPassword() async {
    TextEditingController oldPassController = TextEditingController();
    TextEditingController newPassController = TextEditingController();
    TextEditingController confirmPassController = TextEditingController();

    String? oldPassError;
    String? newPassError;
    String? confirmPassError;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text("แก้ไขรหัสผ่าน"),
              content: SingleChildScrollView(
                child: Column(
                  children: [
                    TextFormField(
                      controller: oldPassController,
                      obscureText: _obscureOldPass,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "รหัสผ่านเก่า",
                        border: OutlineInputBorder(),
                        errorText: oldPassError,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureOldPass
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureOldPass = !_obscureOldPass;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: newPassController,
                      obscureText: _obscureNewPass,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "รหัสผ่านใหม่",
                        border: OutlineInputBorder(),
                        errorText: newPassError,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureNewPass
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureNewPass = !_obscureNewPass;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirmPassController,
                      obscureText: _obscureConfirmPass,
                      inputFormatters: [
                        FilteringTextInputFormatter.deny(RegExp(r'[ก-๙]')),
                      ],
                      decoration: InputDecoration(
                        labelText: "ยืนยันรหัสผ่านใหม่",
                        border: OutlineInputBorder(),
                        errorText: confirmPassError,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPass
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPass = !_obscureConfirmPass;
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ForgotPasswordPage()),
                    );
                  },
                  child: const Text(
                    "ลืมรหัสผ่าน?",
                    style: TextStyle(color: primaryColor),
                  ),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      side: const BorderSide(color: Colors.grey),
                    ),
                    child: const Text(
                      "ยกเลิก",
                      style: TextStyle(color: primaryColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () async {
                      String oldPass = oldPassController.text.trim();
                      String newPass = newPassController.text.trim();
                      String confirmPass = confirmPassController.text.trim();

                      setStateDialog(() {
                        oldPassError = null;
                        newPassError = null;
                        confirmPassError = null;
                      });

                      final passError = validatePassword(newPass);

                      if (passError != null) {
                        setStateDialog(() {
                          newPassError = passError;
                        });
                        return;
                      }
                      try {
                        final json = await _post("change-password", {
                          "userId": widget.userData['studentId'] ??
                              widget.userData['teacherId'] ??
                              widget.userData['adminId'],
                          "oldPassword": oldPass,
                          "newPassword": newPass,
                          "role": widget.userData['role'],
                        });

                        if (json["status"] == "success") {
                          _showSuccessDialog('เปลี่ยนรหัสผ่านสำเร็จ');
                        } else if (json["status"] == "same_password") {
                          setStateDialog(() {
                            oldPassError = "รหัสผ่านใหม่ต้องไปซ้ำกับรหัสเดิม";
                          });
                        } else {
                          setStateDialog(() {
                            oldPassError = "รหัสผ่านเก่าไม่ถูกต้อง";
                          });
                        }
                      } catch (e) {
                        setStateDialog(() {
                          oldPassError = "เกิดข้อผิดพลาดในการเชื่อมต่อ";
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: const Text(
                      "ยืนยัน",
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ]),
              ],
            );
          },
        );
      },
    );
  }

  void _showSuccessDialog(String titleText) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(
          titleText,
          style: const TextStyle(color: primaryColor),
        ),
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
    final String fullName =
        "${widget.userData['firstName'] ?? ""} ${widget.userData['lastName'] ?? ""}";
    final String email = widget.userData['email'] ?? "ไม่พบอีเมล";

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: secondaryColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "ตั้งค่า",
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(
                      fullName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                color: Colors.white,
                child: Column(
                  children: [
                    _buildMenuItem(
                      icon: Icons.email_outlined,
                      title: "แก้ไขอีเมล",
                      subtitle: email,
                      onTap: _editEmail,
                    ),
                    _buildMenuItem(
                      icon: Icons.lock_outline,
                      title: "เปลี่ยนรหัสผ่าน",
                      onTap: _editPassword,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.red,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text(
                            "คุณต้องการออกจากระบบใช่หรือไม่?",
                            style: TextStyle(fontSize: 16),
                          ),
                          actions: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                  },
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 28, vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    side: const BorderSide(color: Colors.grey),
                                  ),
                                  child: const Text(
                                    "ยกเลิก",
                                    style: TextStyle(color: primaryColor),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton(
                                  onPressed: () async {
                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.remove("token");
                                    await prefs.remove("role");
                                    await prefs.remove("userData");
                                    Navigator.pop(context);
                                    Navigator.pushNamedAndRemoveUntil(
                                        context, '/', (route) => false);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 28, vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                  ),
                                  child: const Text(
                                    "ออกจากระบบ",
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            )
                          ],
                        ),
                      );
                    },
                    child: const Text(
                      "ออกจากระบบ",
                      style: TextStyle(fontSize: 16, color: Colors.red),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Color? titleColor,
    Color? iconColor,
    bool showArrow = true,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icon, color: iconColor ?? secondaryColor, size: 24),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          color: titleColor ?? Colors.black87,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (showArrow)
                  const Icon(Icons.chevron_right, color: primaryColor),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: Colors.grey.shade200, indent: 56),
      ],
    );
  }
}
