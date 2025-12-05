import 'package:flutter/material.dart';
import 'dart:async';
import 'screens/login_screen.dart'; // Pastikan file ini ada di lokasi yang benar

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _scaleController;

  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    _fadeController = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
    );
    
    _scaleController = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    // Memulai semua animasi.
    _fadeController.forward();
    _scaleController.forward();

    // --- NAVIGASI OTOMATIS ---
    // Menjalankan fungsi setelah durasi 7 detik untuk pindah ke halaman Login.
    Timer(Duration(seconds: 7), () {
      // Pengecekan 'mounted' penting untuk memastikan widget masih ada di tree.
      // Ini mencegah error jika pengguna keluar dari aplikasi sebelum timer selesai.
      if (mounted) {
        // 'pushReplacement' digunakan agar pengguna tidak bisa kembali ke SplashScreen
        // dengan menekan tombol "back".
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => LoginScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    // --- PEMBERSIHAN RESOURCE ---
    // Sangat penting untuk melepaskan controller saat widget tidak lagi digunakan
    // untuk mencegah kebocoran memori (memory leak).
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        // Dekorasi untuk membuat background gradient yang menarik.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A237E), // Deep indigo
              Color(0xFF270499), // Original purple
              Color(0xFF4A148C), // Deep purple
            ],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            // --- BUILDER UNTUK ANIMASI ---
            // AnimatedBuilder adalah widget yang sangat efisien untuk animasi.
            // Ia hanya akan me-rebuild widget di dalam 'builder'-nya, bukan seluruh halaman.
            // Listenable.merge digunakan karena kita mendengarkan perubahan dari dua animasi sekaligus.
            child: AnimatedBuilder(
              animation: Listenable.merge([_fadeAnimation, _scaleAnimation]),
              builder: (context, child) {
                // Menerapkan animasi fade (opacity) dan scale (ukuran) pada child.
                return FadeTransition(
                  opacity: _fadeAnimation,
                  child: ScaleTransition(
                    scale: _scaleAnimation,
                    child: child,
                  ),
                );
              },
              // 'child' ini adalah konten yang akan dianimasikan.
              // Memisahkannya di sini membuatnya tidak perlu di-build ulang setiap frame animasi.
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // --- LOGO APLIKASI ---
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 15,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      // Image.network untuk memuat gambar dari URL.
                      child: Image.network(
                        'https://mwsnygjlzqdtkoiiptrm.supabase.co/storage/v1/object/public/image//logo.jpeg',
                        fit: BoxFit.cover,
                        // 'loadingBuilder' menampilkan progress indicator saat gambar sedang diunduh.
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          );
                        },
                        // 'errorBuilder' menampilkan icon jika gambar gagal dimuat.
                        errorBuilder: (context, error, stackTrace) {
                          return Center(
                            child: Icon(Icons.network_cell, size: 60, color: Colors.white),
                          );
                        },
                      ),
                    ),
                  ),
                  
                  SizedBox(height: 30),
                  
                  // --- JUDUL APLIKASI ---
                  Text(
                    '4G LTE Analyzer',
                    style: TextStyle(
                      fontSize: 32,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2.0,
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.5),
                          offset: Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 50),
                  
                  // --- INDIKATOR LOADING ---
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    strokeWidth: 3,
                  ),
                  
                  SizedBox(height: 20),
                  
                  Text(
                    'Loading...',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.7),
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}