import 'package:flutter/material.dart';
import 'package:intl/intl.dart'; // Digunakan untuk memformat tanggal dan waktu.
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AnalyzeScreen extends StatefulWidget {
  const AnalyzeScreen({super.key});

  @override
  State<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends State<AnalyzeScreen> {
  // --- STATE MANAGEMENT ---
  // Variabel untuk menyimpan informasi pengguna yang sedang login.
  int? id;
  String? username;

  // Variabel untuk mengontrol status UI.
  bool isLoading = false; // True saat sedang memuat data dari database.
  bool isAnalyzing = false; // True saat proses analisis sedang berjalan.
  bool hasAnalyzed = false; // True jika analisis telah selesai dilakukan.

  // Variabel untuk menyimpan data dari sensor/alat IoT.
  Map<String, dynamic>? latestIotData;
  String? analysisResult; // Menyimpan hasil akhir analisis (misal: "Good", "Poor").

  // State untuk melacak apakah alat/perangkat IoT dianggap online atau offline.
  bool isDeviceOnline = false;

  // Batas waktu toleransi. Alat dianggap OFFLINE jika data terakhir lebih tua dari durasi ini.
  final Duration offlineThreshold = const Duration(minutes: 1);

  @override
  void initState() {
    super.initState();
    // Memuat informasi pengguna saat halaman pertama kali dibuka.
    _loadUserInfo();
  }

  // Fungsi untuk memuat ID dan username pengguna dari penyimpanan lokal (SharedPreferences).
  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getInt('current_user_id');
    final savedUsername = prefs.getString('username');

    if (savedId != null) {
      setState(() {
        id = savedId;
        username = savedUsername;
      });
      // Setelah info user didapat, panggil fungsi untuk mengambil data IoT terbaru.
      _fetchLatestIotData();
    } else {
      debugPrint('User ID not found in SharedPreferences');
    }
  }

  // Fungsi utama untuk mengambil data IoT terbaru dan mengecek status koneksi perangkat.
  Future<void> _fetchLatestIotData() async {
    if (id == null) return; // Jangan lakukan apa-apa jika user belum login.

    // Reset semua state sebelum memulai proses fetch data.
    setState(() {
      isLoading = true;
      hasAnalyzed = false;
      analysisResult = null;
      isDeviceOnline = false;
    });

    try {
      // Mengambil 1 baris data terbaru dari tabel 'iot_data' di Supabase.
      final response = await Supabase.instance.client
          .from('iot_data')
          .select()
          .order('created_at', ascending: false) // Urutkan berdasarkan waktu, terbaru di atas.
          .limit(1); // Ambil hanya 1 data teratas.

      if (mounted && response.isNotEmpty) {
        final data = response.first;
        final createdAtString = data['created_at'] as String;
        final dataTimestamp = DateTime.parse(createdAtString).toLocal(); // Waktu data diterima.
        final now = DateTime.now(); // Waktu saat ini.
        final difference = now.difference(dataTimestamp); // Hitung selisih waktu.

        // LOGIKA PENGECEKAN STATUS PERANGKAT
        if (difference > offlineThreshold) {
          // Jika selisih waktu lebih besar dari batas toleransi, anggap OFFLINE.
          setState(() {
            isDeviceOnline = false;
            latestIotData = data; // Tetap simpan data untuk info "last seen".
          });
        } else {
          // Jika data masih baru, anggap ONLINE.
          setState(() {
            isDeviceOnline = true;
            latestIotData = data;
          });
        }
      } else {
        // Jika tidak ada data sama sekali di database.
        setState(() {
          latestIotData = null;
          isDeviceOnline = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching IoT data: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false; // Sembunyikan loading indicator.
        });
      }
    }
  }

  /// Fungsi ini adalah "otak" dari analisis. Ia mengambil kesimpulan kualitas sinyal
  /// secara keseluruhan berdasarkan 5 parameter (RSRP, RSRQ, SINR, RSSI, Ping).
  String _getUnifiedAnalysis(Map<String, dynamic> data) {
    // Fungsi bantuan untuk mengubah nilai menjadi double secara aman.
    double _parseDouble(dynamic value) {
        if (value is num) return value.toDouble();
        if (value is String) return double.tryParse(value) ?? 0.0;
        return 0.0;
    }

    final rsrp = _parseDouble(data['rsrp']);
    final rsrq = _parseDouble(data['rsrq']);
    final sinr = _parseDouble(data['sinr']);
    final rssi = _parseDouble(data['rssi']);
    final ping = _parseDouble(data['ping']);

    // Counter untuk setiap kategori kualitas.
    int excellentCount = 0;
    int goodCount = 0;
    int fairCount = 0;
    int poorCount = 0;

    // Analisis setiap parameter dan tingkatkan counter yang sesuai.
    if (rsrp >= -80) excellentCount++; else if (rsrp >= -90) goodCount++; else if (rsrp >= -100) fairCount++; else poorCount++;
    if (rsrq >= -10) excellentCount++; else if (rsrq >= -15) goodCount++; else if (rsrq >= -20) fairCount++; else poorCount++;
    if (sinr >= 20) excellentCount++; else if (sinr >= 13) goodCount++; else if (sinr >= 0) fairCount++; else poorCount++;
    if (rssi >= -65) excellentCount++; else if (rssi >= -75) goodCount++; else if (rssi >= -85) fairCount++; else poorCount++;
    if (ping > 0 && ping <= 50) excellentCount++; else if (ping <= 100) goodCount++; else if (ping <= 150) fairCount++; else poorCount++;

    // LOGIKA PENENTUAN KESIMPULAN AKHIR SECARA HIRARKIS
    if (excellentCount >= 4) { // Mayoritas (4 dari 5) Excellent.
      return 'Excellent';
    } else if ((excellentCount + goodCount) >= 4 && poorCount == 0) { // Mayoritas Good/Excellent dan tidak ada yang Poor.
      return 'Good';
    } else if (poorCount <= 1) { // Tidak masuk Excellent/Good, tapi maksimal hanya 1 parameter yang Poor.
      return 'Fair';
    } else { // Jika 2 atau lebih parameter bernilai Poor.
      return 'Poor';
    }
  }

  // Fungsi yang dipanggil saat tombol "Start Analysis" ditekan.
  Future<void> _startAnalysis() async {
    // Analisis tidak bisa dimulai jika perangkat offline atau tidak ada data.
    if (latestIotData == null || id == null || !isDeviceOnline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot start analysis. Device is offline.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => isAnalyzing = true);

    try {
      // 1. Lakukan analisis menggunakan data yang ada.
      final result = _getUnifiedAnalysis(latestIotData!);
      
      // 2. Simpan hasil pengukuran ke database '4g_analyze' untuk histori.
      await Supabase.instance.client
          .from('4g_analyze')
          .insert({
            'user_id': id!,
            'lat': latestIotData!['lat'],
            'long': latestIotData!['long'],
            'rssi': latestIotData!['rssi'],
            'rsrp': latestIotData!['rsrp'],
            'rsrq': latestIotData!['rsrq'],
            'sinr': latestIotData!['sinr'],
            'ping': latestIotData!['ping'],
            'operator': latestIotData!['operator'], 
            'image': latestIotData!['image'],
          });

      // 3. Update UI untuk menampilkan hasil analisis.
      setState(() {
        analysisResult = result;
        hasAnalyzed = true;
      });

    } catch (e) {
      debugPrint('Error performing analysis: $e');
    } finally {
      setState(() => isAnalyzing = false);
    }
  }

  // Widget khusus untuk ditampilkan saat perangkat terdeteksi offline.
  Widget _buildDeviceOfflineCard() {
    // Format waktu agar mudah dibaca menggunakan package intl.
    final lastSeenTimestamp = DateTime.parse(latestIotData!['created_at'] as String).toLocal();
    final formattedTime = DateFormat('d MMMM yyyy, HH:mm:ss').format(lastSeenTimestamp);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 64,
            color: Colors.red.shade600,
          ),
          const SizedBox(height: 16),
          Text(
            'Device Offline',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.red.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The device is not sending new data. Analysis cannot be performed on stale data.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.red.shade700,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Last data received on:\n$formattedTime',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500
            ),
          ),
        ],
      ),
    );
  }

  // Widget untuk membangun satu baris parameter sinyal (misal: baris untuk RSRP).
  Widget _buildSignalParameterRow({
    required String parameter,
    required String value,
    required String unit,
    required String quality,
    required Color qualityColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          // Nama Parameter
          Expanded(
            flex: 2,
            child: Text(
              parameter,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
          // Nilai dan unit
          Expanded(
            flex: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          // Indikator kualitas
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: qualityColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: qualityColor.withOpacity(0.3)),
              ),
              child: Text(
                quality,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: qualityColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Fungsi untuk menentukan kualitas sebuah parameter berdasarkan nilainya.
  String _getParameterQuality(String parameter, num value) {
    switch (parameter) {
      case 'RSRP':
        if (value >= -80) return 'Excellent';
        if (value >= -90) return 'Good';
        if (value >= -100) return 'Fair';
        return 'Poor';
      case 'RSRQ':
        if (value >= -10) return 'Excellent';
        if (value >= -15) return 'Good';
        if (value >= -20) return 'Fair';
        return 'Poor';
      case 'SINR':
        if (value >= 20) return 'Excellent';
        if (value >= 13) return 'Good';
        if (value >= 0) return 'Fair';
        return 'Poor';
      case 'RSSI':
        if (value >= -65) return 'Excellent';
        if (value >= -75) return 'Good';
        if (value >= -85) return 'Fair';
        return 'Poor';
      case 'PING':
        if (value > 0 && value <= 50) return 'Excellent';
        if (value <= 100) return 'Good';
        if (value <= 150) return 'Fair';
        return 'Poor';
      default:
        return 'Normal';
    }
  }

  // Fungsi untuk menentukan warna berdasarkan label kualitas.
  Color _getQualityColor(String quality) {
    switch (quality) {
      case 'Excellent':
        return Colors.green;
      case 'Good':
        return Colors.blue;
      case 'Fair':
        return Colors.orange;
      case 'Poor':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('4G LTE Analyzer'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchLatestIotData,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- LOGIKA UTAMA RENDER UI ---
            // Tampilkan loading indicator jika sedang memuat data.
            if (isLoading)
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Loading and checking signal data...'),
                  ],
                ),
              )
            // Jika tidak loading, periksa apakah ada data IoT.
            else if (latestIotData != null) ...[
              
              // KASUS 1: Perangkat terdeteksi ONLINE.
              if (isDeviceOnline) ...[
                
                // Jika analisis BELUM dilakukan, tampilkan tombol "Start Analysis".
                if (!hasAnalyzed) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          spreadRadius: 1,
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.analytics,
                          size: 64,
                          color: Colors.blue.shade600,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '4G LTE Signal Analysis',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Ready to analyze your signal quality',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 24),
                        
                        // Tombol Start Analysis
                        if (id != null)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: isAnalyzing ? null : _startAnalysis,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green[700],
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: isAnalyzing
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.play_arrow, size: 20),
                                        SizedBox(width: 8),
                                        Text(
                                          'Start Analysis',
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                
                // Jika analisis SUDAH dilakukan, tampilkan hasilnya.
                if (hasAnalyzed && analysisResult != null) ...[
                  // Widget kartu untuk hasil analisis
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          spreadRadius: 1,
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Ikon sesuai hasil analisis
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: _getQualityColor(analysisResult!).withOpacity(0.1),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _getQualityColor(analysisResult!),
                              width: 3,
                            ),
                          ),
                          child: Icon(
                            Icons.signal_cellular_alt,
                            size: 40,
                            color: _getQualityColor(analysisResult!),
                          ),
                        ),
                        
                        const SizedBox(height: 20),
                        
                        Text(
                          'Analysis Complete!',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        
                        const SizedBox(height: 8),
                        
                        Text(
                          'Your Signal Quality:',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Badge Kualitas Sinyal
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          decoration: BoxDecoration(
                            color: _getQualityColor(analysisResult!).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(
                              color: _getQualityColor(analysisResult!),
                              width: 2,
                            ),
                          ),
                          child: Text(
                            analysisResult!.toUpperCase(),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _getQualityColor(analysisResult!),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 20),
                        
                        // Info Operator
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.sim_card,
                                color: Colors.grey.shade600,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Operator: ${latestIotData!['operator'] ?? 'Unknown'}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Bagian Parameter Sinyal
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          spreadRadius: 1,
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.settings_input_antenna, color: Colors.blue, size: 24),
                            SizedBox(width: 8),
                            Text('Signal Parameters', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 20),
                        
                        // Baris-baris parameter sinyal
                        _buildSignalParameterRow(
                          parameter: 'RSRP',
                          value: '${latestIotData!['rsrp']}',
                          unit: 'dBm',
                          quality: _getParameterQuality('RSRP', latestIotData!['rsrp'] as num),
                          qualityColor: _getQualityColor(_getParameterQuality('RSRP', latestIotData!['rsrp'] as num)),
                        ),
                        
                        _buildSignalParameterRow(
                          parameter: 'RSRQ',
                          value: '${latestIotData!['rsrq']}',
                          unit: 'dB',
                          quality: _getParameterQuality('RSRQ', latestIotData!['rsrq'] as num),
                          qualityColor: _getQualityColor(_getParameterQuality('RSRQ', latestIotData!['rsrq'] as num)),
                        ),
                        
                        _buildSignalParameterRow(
                          parameter: 'SINR',
                          value: '${latestIotData!['sinr']}',
                          unit: 'dB',
                          quality: _getParameterQuality('SINR', latestIotData!['sinr'] as num),
                          qualityColor: _getQualityColor(_getParameterQuality('SINR', latestIotData!['sinr'] as num)),
                        ),
                        
                        _buildSignalParameterRow(
                          parameter: 'RSSI',
                          value: '${latestIotData!['rssi']}',
                          unit: 'dBm',
                          quality: _getParameterQuality('RSSI', latestIotData!['rssi'] as num),
                          qualityColor: _getQualityColor(_getParameterQuality('RSSI', latestIotData!['rssi'] as num)),
                        ),
                        
                        _buildSignalParameterRow(
                          parameter: 'Ping',
                          value: '${latestIotData!['ping']}',
                          unit: 'ms',
                          quality: _getParameterQuality('PING', latestIotData!['ping'] as num),
                          qualityColor: _getQualityColor(_getParameterQuality('PING', latestIotData!['ping'] as num)),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Tombol untuk Analisis Ulang
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          hasAnalyzed = false;
                          analysisResult = null;
                        });
                      },
                      child: const Text('Analyze Again'),
                    ),
                  ),
                ],
              ] 
              
              // KASUS 2: Perangkat terdeteksi OFFLINE.
              else ...[
                _buildDeviceOfflineCard(),
              ]
            ] 
            
            // KASUS 3: Tidak ada data sama sekali di database.
            else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.signal_cellular_no_sim,
                      size: 48,
                      color: Colors.blue.shade600,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No Signal Data Available',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            // Tampilkan peringatan jika pengguna belum login.
            if (id == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  'Please login first to analyze signal data',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.red.shade700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}