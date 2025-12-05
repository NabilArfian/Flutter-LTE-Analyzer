import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../home.dart'; // Pastikan file HomePage ada di lokasi ini
import 'register_screen.dart'; 
import 'package:shared_preferences/shared_preferences.dart';

class LoginScreen extends StatelessWidget {
  // --- KONTROLER INPUT ---
  // Controller digunakan untuk mengambil teks yang diketik oleh pengguna di TextField.
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  LoginScreen({super.key});

  // --- FUNGSI UTAMA UNTUK LOGIN ---
  // Fungsi ini bersifat 'async' karena kita akan melakukan operasi yang butuh waktu,
  // seperti request ke database (Supabase) dan menyimpan data lokal (SharedPreferences).
  void _login(BuildContext context) async {
    // Mengambil teks dari controller dan menghapus spasi di awal/akhir.
    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    // --- VALIDASI INPUT ---
    // Pengecekan sederhana untuk memastikan input tidak kosong.
    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Username dan Password wajib diisi')),
      );
      return; // Menghentikan eksekusi fungsi jika input tidak valid.
    }

    // --- PROSES LOGIN KE SUPABASE ---
    // 'try-catch' digunakan untuk menangani error yang mungkin terjadi,
    // misalnya tidak ada koneksi internet atau server Supabase bermasalah.
    try {
      // Membuat kueri ke tabel 'user' di Supabase.
      final user = await Supabase.instance.client
          .from('user')      // Dari tabel 'user'
          .select()          // Ambil semua kolom
          .eq('username', username) // Dimana kolom 'username' cocok dengan input
          .eq('password', password) // Dan kolom 'password' cocok dengan input
          .maybeSingle(); // Mengharapkan 0 atau 1 hasil. Jika lebih, akan error.

      // Jika 'user' tidak null, artinya data ditemukan (login berhasil).
      if (user != null) {
        // --- MANAJEMEN SESI LOKAL ---
        // Menyimpan informasi login di perangkat pengguna menggunakan SharedPreferences.
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('current_user_id', user['id']);
        await prefs.setString('current_user_username', user['username']);
        await prefs.setBool('is_logged_in', true); // Penanda bahwa user sudah login.

        // --- NAVIGASI KE HALAMAN UTAMA ---
        // Pindah ke HomePage dan mengganti halaman login saat ini.
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => HomePage()),
        );
      } else {
        // Jika 'user' null, artinya username atau password salah.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Username atau password salah')),
        );
      }
    } catch (e) {
      // Menampilkan pesan error jika terjadi masalah saat proses 'try'.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terjadi error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue[700],
      body: Center(
        child: SingleChildScrollView( // Mencegah overflow saat keyboard muncul
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.network('https://mwsnygjlzqdtkoiiptrm.supabase.co/storage/v1/object/public/image//logo.jpeg', height: 100),
                const SizedBox(height: 20),
                const Text(
                  '4G LTE Analyzer',
                  style: TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 30),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: usernameController,
                        decoration: const InputDecoration(labelText: 'USERNAME', icon: Icon(Icons.person)),
                      ),
                      TextField(
                        controller: passwordController,
                        obscureText: true, // Menyembunyikan teks password
                        decoration: const InputDecoration(labelText: 'PASSWORD', icon: Icon(Icons.lock)),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => _login(context), // Memanggil fungsi login saat ditekan
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[700],
                          padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                        ),
                        child: const Text(
                          'LOGIN',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          // 'Navigator.push' digunakan agar pengguna bisa kembali ke halaman login.
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RegisterScreen()),
                          );
                        },
                        child: const Text('Dont have an account yet? Register now'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}