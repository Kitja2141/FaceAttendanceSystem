import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'student/register.dart';
import 'student/student_home.dart';
import 'teacher/teacher_home.dart';
import 'admin/admin_home.dart';
import 'loginPage.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ); 
    runApp(const StudentApp());
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(child: Text('เกิดข้อผิดพลาด $e')),
        ),
      ),
    );
  }
}

class StudentApp extends StatelessWidget {
  const StudentApp({super.key});

  @override
  Widget build(BuildContext context) {
    const Color color1 = Color(0xFFfefefe); 
    const Color color2 = Color(0xFF037266);
    const Color color3 = Color(0xFFc6e0dd);
    const Color color4 = Color(0xFF40978e);
    const Color color5 = Color(0xFF85bcb6);
    return MaterialApp(
      title: 'Student App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: color5, 
          brightness: Brightness.light, 
          surface: color1
        ),

        appBarTheme: const AppBarTheme(
          backgroundColor: color4,
          foregroundColor: color1, 
          centerTitle: true,
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: color4, 
            foregroundColor: color1, 
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12), 
            ),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder( 
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: color2)
          ),
          focusedBorder: OutlineInputBorder( 
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: color2, width: 2),
          ),
          labelStyle: const TextStyle(color: Colors.black), 
        ),

        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: color2,
          ),
        ),
        useMaterial3: true,
      ),
      debugShowCheckedModeBanner: false,
      initialRoute: '/',
      routes: {
        '/': (_) => const AuthGate(),
      },
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  
  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
    _checkLogin();
  });
  }
  Future<void> _checkLogin() async{
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");
    final role = prefs.getString("role");
    final userDataString = prefs.getString("userData");
    final Map<String, dynamic> userData =
    userDataString != null
        ? Map<String, dynamic>.from(jsonDecode(userDataString))
        : {};
    Widget nextPage;

    if(token != null && role != null && userData.isNotEmpty){
      switch (role) {
        case "student":
          nextPage = StudentHome(userData: userData);
          break;
        case "teacher":
          nextPage = TeacherHome(userData: userData);
          break;
        case "admin":
          nextPage = AdminHome(userData: userData);
          break;
        default:
          nextPage = const LoginPage();
      }
    }else {
      nextPage = const LoginPage();
    }
    print(nextPage);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextPage),
    );
  }

  @override
  Widget build(BuildContext context) {
    
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
} 