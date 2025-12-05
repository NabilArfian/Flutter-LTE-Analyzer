import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Menggunakan StatefulWidget karena UI perlu berubah (rebuild)
// saat state 'isLoading' berubah (untuk menampilkan/menyembunyikan loading indicator).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Controller untuk setiap TextField agar bisa mengambil nilainya.
  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final phoneController = TextEditingController();

  // State untuk melacak apakah proses registrasi sedang berjalan.
  bool isLoading = false;

  // --- FUNGSI UTAMA UNTUK REGISTRASI ---
  // Fungsi ini 'async' karena akan berkomunikasi dengan server Supabase.
  Future<void> _register() async {
    // Mengambil semua nilai dari controller.
    final username = usernameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;
    final phone = phoneController.text.trim();

    // --- VALIDASI INPUT ---
    // Memastikan tidak ada field yang kosong.
    if (username.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua field wajib diisi')),
      );
      return; // Menghentikan fungsi jika ada yang kosong.
    }

    // Memastikan password dan konfirmasi password cocok.
    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password and confirmed password not match')),
      );
      return; // Menghentikan fungsi jika password tidak cocok.
    }

    // --- PROSES REGISTRASI KE SUPABASE ---
    // Memulai proses, set isLoading ke true untuk menampilkan CircularProgressIndicator.
    // setState akan memicu method build() untuk merender ulang UI.
    setState(() => isLoading = true);

    // try-catch-finally adalah blok yang sangat baik untuk menangani proses seperti ini.
    try {
      // Mengirim data baru ke tabel 'user' di Supabase.
      await Supabase.instance.client.from('user').insert({
        'username': username,
        'email': email,
        'password': password, // PERINGATAN: Password dikirim sebagai plain text!
        'phone_number': phone,
      });

      // Jika berhasil, tampilkan notifikasi sukses.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Register Success please login.')),
      );
      // Kembali ke halaman sebelumnya (halaman login).
      Navigator.pop(context);

    } catch (e) {
      // Jika terjadi error saat 'try' (misal: koneksi gagal, username duplikat),
      // tangkap errornya dan tampilkan pesan.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Register Failed: ${e.toString()}')),
      );
    } finally {
      // Blok 'finally' akan SELALU dieksekusi, baik proses 'try' berhasil maupun 'catch' error.
      // Ini tempat yang tepat untuk memastikan loading indicator disembunyikan.
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue[700],
      appBar: AppBar(
        // AppBar transparan agar menyatu dengan background body
        backgroundColor: Colors.transparent,
        elevation: 0,
        // Tombol kembali dengan warna putih agar terlihat
        leading: BackButton(
          color: Colors.white,
        ),
      ),
      body: Center(
        // SingleChildScrollView mencegah error 'bottom overflow' saat keyboard muncul.
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.network('https://mwsnygjlzqdtkoiiptrm.supabase.co/storage/v1/object/public/image//logo.jpeg', height: 80),
                const SizedBox(height: 20),
                const Text('Create New Account',
                    style: TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      TextField(controller: usernameController, decoration: const InputDecoration(labelText: 'Username')),
                      TextField(controller: emailController, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                      TextField(controller: passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                      TextField(controller: confirmPasswordController, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm Password')),
                      TextField(controller: phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number')),
                      const SizedBox(height: 25),
                      
                      // --- UI KONDISIONAL ---
                      // Jika 'isLoading' true, tampilkan CircularProgressIndicator.
                      // Jika false, tampilkan tombol ElevatedButton.
                      isLoading
                          ? const CircularProgressIndicator()
                          : ElevatedButton(
                              onPressed: _register,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue[700],
                                padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 15),
                              ),
                              child: const Text('REGISTER', style: TextStyle(color: Colors.white)),
                            ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context); // Kembali ke halaman login
                        },
                        child: const Text('Have an account? Login here'),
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