import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/login_screen.dart';
import 'splash_screen.dart'; // Seharusnya 'screens/splash_screen.dart' jika lokasinya sama
import 'home.dart';
import 'screens/profile_screen.dart';
import 'screens/maps_screen.dart';
import 'screens/history_screen.dart';
import 'screens/analyze_screen.dart';
import 'screens/chart_screen.dart';
import 'screens/register_screen.dart';

// Fungsi 'main' adalah titik masuk utama aplikasi.
// Dibuat 'async' karena kita perlu menunggu Supabase selesai diinisialisasi.
void main() async {
  // Memastikan semua binding Flutter siap sebelum menjalankan kode async.
  // Ini wajib ada sebelum memanggil Supabase.initialize.
  WidgetsFlutterBinding.ensureInitialized();

  // --- INISIALISASI SUPABASE ---
  // Menghubungkan aplikasi Flutter dengan proyek Supabase Anda.
  await Supabase.initialize(
    url: 'https://mwsnygjlzqdtkoiiptrm.supabase.co', // URL proyek Supabase Anda
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im13c255Z2psenFkdGtvaWlwdHJtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDU4OTgxODMsImV4cCI6MjA2MTQ3NDE4M30.LDc517SxEg2zmTn-aU491zqDa_JOhLK4yE6cs10Oflg', // Kunci publik (anon) proyek Anda
  );

  runApp(MyApp()); // Menjalankan aplikasi setelah semua konfigurasi selesai.
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '4G LTE Analyzer',
      // Menonaktifkan banner "Debug" di pojok kanan atas.
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      
      // --- MANAJEMEN RUTE (NAVIGASI) ---
      // 'initialRoute' menentukan halaman mana yang pertama kali dibuka.
      initialRoute: '/start', 
      
      // 'routes' adalah peta yang mendefinisikan semua kemungkinan navigasi bernama
      // di dalam aplikasi. Menggunakan nama rute (misal: '/login') lebih rapi
      // daripada menggunakan MaterialPageRoute di setiap pemanggilan Navigator.
      routes: {
        '/start': (context) => SplashScreen(),
        '/login': (context) => LoginScreen(),
        '/register': (context) => RegisterScreen(), 
        '/home': (context) => HomePage(),
        '/profile': (context) => ProfileScreen(), 
        '/maps': (context) => MapsScreen(),
        '/history': (context) => HistoryTableScreen(),
        '/analyze': (context) => AnalyzeScreen(),
        '/chart': (context) => ChartScreen(),
      },
    );
  }
}