import 'package:flutter/material.dart';

// Kelas HomePage adalah widget utama yang stateless, artinya tampilannya
// tidak akan berubah berdasarkan interaksi internal (state).
class HomePage extends StatelessWidget {
  // Daftar item menu yang akan ditampilkan di halaman utama.
  // Setiap item memiliki judul, ikon, dan warna yang berbeda.
  final List<MenuItem> menuItems = [
    MenuItem(title: 'Signal Analyze', icon: Icons.signal_cellular_alt, color: Colors.green),
    MenuItem(title: 'Maps', icon: Icons.map, color: Colors.orange),
    MenuItem(title: 'History', icon: Icons.history, color: Colors.purple),
    MenuItem(title: 'Chart', icon: Icons.bar_chart, color: Colors.red),
  ];

  @override
  Widget build(BuildContext context) {
    // WillPopScope digunakan untuk mencegat tombol "kembali" (back button) pada perangkat.
    // Ini memungkinkan kita untuk menampilkan dialog konfirmasi sebelum keluar dari aplikasi.
    return WillPopScope(
      onWillPop: () async {
        // Menampilkan dialog konfirmasi (AlertDialog).
        bool keluar = await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            title: const Text(
              'Exit Application?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: const Text('Are you sure you want to exit the application?'),
            actions: [
              // Tombol "Batal", jika ditekan akan menutup dialog dan mengembalikan nilai 'false'.
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              // Tombol "Keluar", jika ditekan akan menutup dialog dan mengembalikan nilai 'true'.
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Exit'),
              ),
            ],
          ),
        );
        // Mengembalikan nilai boolean dari dialog. Jika 'true', aplikasi akan ditutup.
        return keluar;
      },
      child: Scaffold(
        backgroundColor: Colors.blue,
        // AppBar adalah bar bagian atas aplikasi.
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          // Judul AppBar yang berisi logo dan nama aplikasi.
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                // Menampilkan gambar logo. Jika gagal dimuat, akan menampilkan ikon alternatif.
                child: Image.asset(
                  'assets/logo.jpeg',
                  height: 30,
                  width: 30,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(Icons.signal_cellular_alt, color: Colors.blue, size: 30);
                  },
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                '4G LTE Analyzer',
                style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          // Actions adalah kumpulan widget yang diletakkan di sebelah kanan AppBar.
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 8),
              child: IconButton(
                icon: const Icon(Icons.account_circle, size: 28, color: Colors.blue),
                // Ketika ikon ditekan, navigasi ke halaman profil.
                onPressed: () {
                  Navigator.pushNamed(context, '/profile');
                },
              ),
            ),
          ],
        ),
        // Body utama dari Scaffold, diatur dalam sebuah Column.
        body: Column(
          children: [
            const SizedBox(height: 20),
            // Container untuk judul "HOME".
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 25),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: Colors.white.withOpacity(0.3)),
              ),
              child: const Text(
                'HOME',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 30),
            // Expanded memastikan widget di dalamnya (Container) mengisi sisa ruang yang tersedia.
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(25),
                    topRight: Radius.circular(25),
                  ),
                ),
                // GridView.count digunakan untuk menampilkan item-item menu dalam format grid.
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: GridView.count(
                    crossAxisCount: 2, // Menampilkan 2 item per baris.
                    crossAxisSpacing: 16, // Jarak horizontal antar item.
                    mainAxisSpacing: 16, // Jarak vertikal antar item.
                    // Mengubah setiap item dari list 'menuItems' menjadi sebuah widget 'MenuCard'.
                    children: menuItems.map((item) {
                      return MenuCard(
                        title: item.title,
                        icon: item.icon,
                        color: item.color,
                        // Logika navigasi saat sebuah kartu menu ditekan.
                        onTap: () {
                          if (item.title == 'Maps') {
                            Navigator.pushNamed(context, '/maps');
                          } else if (item.title == 'History') {
                            Navigator.pushNamed(context, '/history');
                          } else if (item.title == 'Signal Analyze') {
                            Navigator.pushNamed(context, '/analyze');
                          } else if (item.title == 'Chart') {
                            Navigator.pushNamed(context, '/chart');
                          }
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Kelas sederhana untuk merepresentasikan data sebuah item menu.
class MenuItem {
  final String title;
  final IconData icon;
  final Color color;

  MenuItem({required this.title, required this.icon, required this.color});
}

// MenuCard adalah StatefulWidget karena tampilannya dapat berubah saat ditekan (memiliki state).
// Widget ini bertanggung jawab untuk menampilkan kartu menu yang interaktif dan beranimasi.
class MenuCard extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const MenuCard({
    Key? key,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  }) : super(key: key);

  @override
  State<MenuCard> createState() => _MenuCardState();
}

// State class untuk MenuCard. 'with SingleTickerProviderStateMixin' dibutuhkan untuk animasi.
class _MenuCardState extends State<MenuCard> with SingleTickerProviderStateMixin {
  // Controller untuk mengatur dan mengontrol animasi.
  late AnimationController _controller;
  // Animasi untuk mengubah skala (efek membesar/mengecil).
  late Animation<double> _scaleAnimation;
  // State untuk melacak apakah kartu sedang ditekan atau tidak.
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    // Inisialisasi AnimationController dengan durasi 150 milidetik.
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    // Mendefinisikan animasi skala dari 1.0 (ukuran normal) ke 0.95 (sedikit lebih kecil).
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  // Penting untuk melepaskan controller saat widget tidak lagi digunakan untuk mencegah memory leak.
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // GestureDetector mendeteksi berbagai interaksi sentuhan dari pengguna.
    return GestureDetector(
      // Saat jari pengguna menyentuh layar (tombol ditekan).
      onTapDown: (_) {
        setState(() => _isPressed = true); // Ubah state menjadi 'ditekan'.
        _controller.forward(); // Mulai animasi (mengecil).
      },
      // Saat jari pengguna diangkat dari layar (setelah menekan).
      onTapUp: (_) {
        setState(() => _isPressed = false); // Kembalikan state.
        _controller.reverse(); // Balikkan animasi (kembali ke ukuran normal).
        widget.onTap(); // Panggil fungsi onTap yang diberikan.
      },
      // Saat sentuhan dibatalkan (misal, jari digeser keluar area).
      onTapCancel: () {
        setState(() => _isPressed = false); // Kembalikan state.
        _controller.reverse(); // Balikkan animasi.
      },
      // AnimatedBuilder digunakan untuk membangun kembali widget saat nilai animasi berubah.
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          // Transform.scale menerapkan animasi skala ke child-nya.
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              // Dekorasi container akan berubah secara animasi berdasarkan state _isPressed.
              decoration: BoxDecoration(
                color: _isPressed ? widget.color.withOpacity(0.1) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isPressed ? widget.color : Colors.grey.shade200,
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _isPressed ? widget.color.withOpacity(0.3) : Colors.grey.withOpacity(0.1),
                    blurRadius: _isPressed ? 15 : 8,
                    offset: Offset(0, _isPressed ? 5 : 3),
                  ),
                ],
              ),
              // Material dan InkWell memberikan efek "ripple" saat ditekan.
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onTap,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Container untuk ikon yang juga berubah warna saat ditekan.
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _isPressed ? widget.color.withOpacity(0.2) : widget.color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(widget.icon, size: 40, color: widget.color),
                        ),
                        const SizedBox(height: 12),
                        // Teks judul yang juga berubah warna saat ditekan.
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _isPressed ? widget.color : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}