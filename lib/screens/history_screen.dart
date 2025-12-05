import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HistoryTableScreen extends StatefulWidget {
  @override
  _HistoryTableScreenState createState() => _HistoryTableScreenState();
}

class _HistoryTableScreenState extends State<HistoryTableScreen> {
  final supabase = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> futureData;
  int? currentUserId;
  String currentUsername = '';

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    final prefs = await SharedPreferences.getInstance();
    currentUserId = prefs.getInt('current_user_id');
    currentUsername =
        prefs.getString('current_user_username') ?? 'Unknown User';

    if (currentUserId != null) {
      futureData = fetchUserData();
    } else {
      futureData = Future.value([]);
    }
    setState(() {});
  }

  Future<List<Map<String, dynamic>>> fetchUserData() async {
    if (currentUserId == null) return [];

    try {
      // Mengambil semua kolom yang diperlukan termasuk 'image'
      final response = await supabase
          .from('4g_analyze')
          .select(
            'id, created_at, operator, lat, long, rssi, rsrp, rsrq, sinr, ping, image',
          )
          .eq('user_id', currentUserId!)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error fetching user data: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error fetching data: $e')));
      }
      return [];
    }
  }

  Future<void> _refreshData() async {
    if (currentUserId != null) {
      setState(() {
        futureData = fetchUserData();
      });
    }
  }

  Future<void> _deleteRecord(String recordId) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete Record'),
            content: const Text('Are you sure you want to delete this record?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );

    if (shouldDelete == true) {
      try {
        await supabase
            .from('4g_analyze')
            .delete()
            .eq('id', recordId)
            .eq('user_id', currentUserId!);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Record deleted successfully')),
        );
        _refreshData();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error deleting record: $e')));
      }
    }
  }

  void _showFullImage(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(8),
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              InteractiveViewer(
                child: SizedBox(
                  width: double.infinity,
                  height: MediaQuery.of(context).size.height * 0.9,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      return progress == null
                          ? child
                          : const Center(child: CircularProgressIndicator());
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Icon(Icons.error, color: Colors.red, size: 50),
                      );
                    },
                  ),
                ),
              ),
              IconButton(
                icon: const CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, color: Colors.white),
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('LTE Data History'),
            Text('User: $currentUsername', style: TextStyle(fontSize: 14)),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refreshData),
        ],
      ),
      body:
          currentUserId == null
              ? const Center(child: Text('Please login to view your history'))
              : FutureBuilder<List<Map<String, dynamic>>>(
                future: futureData,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Center(
                      child: Text('No history data available.'),
                    );
                  }

                  final data = snapshot.data!;
                  return Column(
                    children: [
                      // Statistics Card
                      Card(
                        elevation: 4,
                        margin: const EdgeInsets.all(16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildStatItem(
                                Icons.format_list_numbered_rtl,
                                '${data.length}',
                                'Total Records',
                              ),
                              _buildStatItem(
                                Icons.router,
                                '${data.map((e) => e['operator']).toSet().length}',
                                'Operators',
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Data Table
                      Expanded(
                        child: Card(
                          elevation: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          clipBehavior: Clip.antiAlias,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 800,
                              ), // optional min width
                              child: SingleChildScrollView(
                                scrollDirection: Axis.vertical,
                                child: DataTable(
                                  columnSpacing: 24,
                                  horizontalMargin: 16,
                                  columns: const [
                                    DataColumn(
                                      label: Text(
                                        'Date/Time',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Operator',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Image',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'RSRP',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'RSRQ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'SINR',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'RSSI',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Ping',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Actions',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                  rows:
                                      data.map((item) {
                                        return DataRow(
                                          cells: [
                                            DataCell(
                                              Text(
                                                _formatDateTime(
                                                  item['created_at'],
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              _buildOperatorChip(
                                                item['operator'],
                                              ),
                                            ),
                                            DataCell(
                                              (item['image'] != null &&
                                                      item['image']
                                                          .toString()
                                                          .isNotEmpty)
                                                  ? GestureDetector(
                                                    onTap:
                                                        () => _showFullImage(
                                                          item['image'],
                                                        ),
                                                    child: ClipOval(
                                                      child: Transform.rotate(
                                                        angle:
                                                            90 *
                                                            3.1415926535 /
                                                            180,
                                                        child: Image.network(
                                                          item['image'],
                                                          width: 40,
                                                          height: 40,
                                                          fit: BoxFit.cover,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                  : const CircleAvatar(
                                                    backgroundColor:
                                                        Colors.black26,
                                                    child: Icon(
                                                      Icons.image_not_supported,
                                                      size: 20,
                                                      color: Colors.white70,
                                                    ),
                                                  ),
                                            ),
                                            _buildSignalCell(
                                              'RSRP',
                                              item['rsrp'],
                                            ),
                                            _buildSignalCell(
                                              'RSRQ',
                                              item['rsrq'],
                                            ),
                                            _buildSignalCell(
                                              'SINR',
                                              item['sinr'],
                                            ),
                                            _buildSignalCell(
                                              'RSSI',
                                              item['rssi'],
                                            ),
                                            _buildSignalCell(
                                              'PING',
                                              item['ping'],
                                            ),
                                            DataCell(
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  color: Colors.redAccent,
                                                ),
                                                onPressed:
                                                    () => _deleteRecord(
                                                      item['id'].toString(),
                                                    ),
                                                tooltip: 'Delete Record',
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                },
              ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Row(
      children: [
        Icon(icon, size: 40, color: Theme.of(context).primaryColor),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOperatorChip(String? operator) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _getOperatorColor(operator),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        operator ?? 'N/A',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  DataCell _buildSignalCell(String parameter, dynamic value) {
    final numValue =
        (value is String) ? num.tryParse(value) ?? 0 : value as num? ?? 0;
    final quality = _getParameterQuality(parameter, numValue);
    return DataCell(
      Text(
        numValue.toString(),
        style: TextStyle(
          color: _getQualityColor(quality),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _formatDateTime(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString).toLocal();
      return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}\n${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  Color _getOperatorColor(String? operator) {
    switch (operator?.toLowerCase()) {
      case 'telkomsel':
        return Colors.red.shade600;
      case 'indosat':
        return Colors.yellow.shade800;
      case 'xl':
        return Colors.blue.shade700;
      case 'tri':
        return Colors.deepOrange.shade600;
      case 'smartfren':
        return Colors.purple.shade600;
      case 'by.u':
        return Colors.pink.shade400;
      default:
        return Colors.grey.shade600;
    }
  }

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

  Color _getQualityColor(String quality) {
    switch (quality) {
      case 'Excellent':
        return Colors.green.shade600;
      case 'Good':
        return Colors.blue.shade600;
      case 'Fair':
        return Colors.orange.shade700;
      case 'Poor':
        return Colors.red.shade700;
      default:
        return Colors.black;
    }
  }
}
