import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChartScreen extends StatefulWidget {
  @override
  _ChartScreenState createState() => _ChartScreenState();
}

class _ChartScreenState extends State<ChartScreen> {
  final supabase = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> futureData;
  int? currentUserId;
  String currentUsername = '';
  String selectedMetric = 'RSSI';
  String selectedOperator = 'All';
  List<String> operators = ['All'];

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    final prefs = await SharedPreferences.getInstance();
    currentUserId = prefs.getInt('current_user_id');
    currentUsername = prefs.getString('current_user_username') ?? 'Unknown User';
    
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
      final response = await supabase
          .from('4g_analyze')
          .select()
          .eq('user_id', currentUserId!)
          .order('created_at', ascending: true);
      
      final data = List<Map<String, dynamic>>.from(response);
      
      // Extract unique operators
      final uniqueOperators = data
          .map((item) => item['operator'].toString())
          .toSet()
          .toList();
      
      setState(() {
        operators = ['All'] + uniqueOperators;
      });
      
      return data;
    } catch (e) {
      print('Error fetching user data: $e');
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

  List<ChartDataPoint> _generateChartData(List<Map<String, dynamic>> data, String metric) {
    final filteredData = selectedOperator == 'All' 
        ? data 
        : data.where((item) => item['operator'] == selectedOperator).toList();
    
    List<ChartDataPoint> points = [];
    
    for (int i = 0; i < filteredData.length; i++) {
      final item = filteredData[i];
      double value = 0;
      
      switch (metric) {
        case 'RSSI':
          value = double.tryParse(item['rssi'].toString()) ?? 0;
          break;
        case 'RSRP':
          value = double.tryParse(item['rsrp'].toString()) ?? 0;
          break;
        case 'RSRQ':
          value = double.tryParse(item['rsrq'].toString()) ?? 0;
          break;
        case 'SINR':
          value = double.tryParse(item['sinr'].toString()) ?? 0;
          break;
        case 'PING':
          value = double.tryParse(item['ping'].toString()) ?? 0;
          break;
      }
      
      points.add(ChartDataPoint(
        index: i,
        value: value,
        timestamp: item['created_at'],
        operator: item['operator'],
      ));
    }
    
    return points;
  }

  Color _getMetricColor(String metric) {
    switch (metric) {
      case 'RSSI':
        return Colors.blue;
      case 'RSRP':
        return Colors.green;
      case 'RSRQ':
        return Colors.orange;
      case 'SINR':
        return Colors.purple;
      case 'PING':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _getMetricUnit(String metric) {
    switch (metric) {
      case 'RSSI':
      case 'RSRP':
        return 'dBm';
      case 'RSRQ':
      case 'SINR':
        return 'dB';
      case 'PING':
        return 'ms';
      default:
        return '';
    }
  }

  Color _getOperatorColor(String? operator) {
    switch (operator?.toLowerCase()) {
      case 'telkomsel':
        return Colors.red;
      case 'indosat':
        return Colors.yellow.shade700;
      case 'xl':
        return Colors.blue;
      case 'tri':
        return Colors.purple;
      case 'smartfren':
        return Colors.pink;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Signal Analysis Chart'),
            Text(
              'User: $currentUsername',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshData,
          ),
        ],
      ),
      body: currentUserId == null
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('Please login to view charts'),
                ],
              ),
            )
          : FutureBuilder<List<Map<String, dynamic>>>(
              future: futureData,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error, size: 64, color: Colors.red),
                        const SizedBox(height: 16),
                        Text('Error loading data: ${snapshot.error}'),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _refreshData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.bar_chart, size: 64, color: Colors.grey),
                        const SizedBox(height: 16),
                        const Text('No data available for charts'),
                        const SizedBox(height: 8),
                        const Text(
                          'Start analyzing signals to see charts here',
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => Navigator.pushNamed(context, '/analyze'),
                          child: const Text('Start Analyzing'),
                        ),
                      ],
                    ),
                  );
                }

                final data = snapshot.data!;
                final chartData = _generateChartData(data, selectedMetric);

                return Column(
                  children: [
                    // Controls Card
                    Card(
                      margin: const EdgeInsets.all(16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Metric:', style: TextStyle(fontWeight: FontWeight.bold)),
                                      DropdownButton<String>(
                                        value: selectedMetric,
                                        isExpanded: true,
                                        items: ['RSSI', 'RSRP', 'RSRQ', 'SINR', 'PING']
                                            .map((metric) => DropdownMenuItem(
                                                  value: metric,
                                                  child: Text('$metric (${_getMetricUnit(metric)})'),
                                                ))
                                            .toList(),
                                        onChanged: (value) {
                                          setState(() {
                                            selectedMetric = value!;
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Operator:', style: TextStyle(fontWeight: FontWeight.bold)),
                                      DropdownButton<String>(
                                        value: selectedOperator,
                                        isExpanded: true,
                                        items: operators
                                            .map((operator) => DropdownMenuItem(
                                                  value: operator,
                                                  child: Text(operator),
                                                ))
                                            .toList(),
                                        onChanged: (value) {
                                          setState(() {
                                            selectedOperator = value!;
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Statistics Card
                    Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatistic('Records', '${data.length}', Colors.blue),
                            _buildStatistic('Operators', '${operators.length - 1}', Colors.green),
                            _buildStatistic('Avg ${selectedMetric}', 
                                chartData.isEmpty ? '0' : 
                                '${(chartData.map((point) => point.value).reduce((a, b) => a + b) / chartData.length).toStringAsFixed(1)}', 
                                _getMetricColor(selectedMetric)),
                          ],
                        ),
                      ),
                    ),

                    // Chart Area
                    Expanded(
                      child: Card(
                        margin: const EdgeInsets.all(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$selectedMetric Over Time',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Expanded(
                                child: chartData.isEmpty
                                    ? const Center(
                                        child: Text(
                                          'No data available for selected filters',
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      )
                                    : CustomLineChart(
                                        data: chartData,
                                        color: _getMetricColor(selectedMetric),
                                        metric: selectedMetric,
                                        unit: _getMetricUnit(selectedMetric),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Data Points List
                    Card(
                      margin: const EdgeInsets.all(16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Recent Data Points',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 120,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: chartData.take(10).length,
                                itemBuilder: (context, index) {
                                  final point = chartData[index];
                                  return Container(
                                    width: 120,
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: _getOperatorColor(point.operator).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: _getOperatorColor(point.operator),
                                        width: 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          point.operator,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: _getOperatorColor(point.operator),
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '$selectedMetric: ${point.value.toStringAsFixed(1)} ${_getMetricUnit(selectedMetric)}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Point ${point.index + 1}',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildStatistic(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}

class ChartDataPoint {
  final int index;
  final double value;
  final String timestamp;
  final String operator;

  ChartDataPoint({
    required this.index,
    required this.value,
    required this.timestamp,
    required this.operator,
  });
}

class CustomLineChart extends StatelessWidget {
  final List<ChartDataPoint> data;
  final Color color;
  final String metric;
  final String unit;

  const CustomLineChart({
    Key? key,
    required this.data,
    required this.color,
    required this.metric,
    required this.unit,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox();

    final minValue = data.map((p) => p.value).reduce((a, b) => a < b ? a : b);
    final maxValue = data.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    final padding = range * 0.1;

    return Container(
      width: double.infinity,
      height: double.infinity,
      child: CustomPaint(
        painter: LineChartPainter(
          data: data,
          color: color,
          minValue: minValue - padding,
          maxValue: maxValue + padding,
        ),
        child: Container(),
      ),
    );
  }
}

class LineChartPainter extends CustomPainter {
  final List<ChartDataPoint> data;
  final Color color;
  final double minValue;
  final double maxValue;

  LineChartPainter({
    required this.data,
    required this.color,
    required this.minValue,
    required this.maxValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty || data.length < 2) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final pointPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.3)
      ..strokeWidth = 1;

    final textPainter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );

    // Draw grid lines
    for (int i = 0; i <= 5; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    for (int i = 0; i <= 10; i++) {
      final x = size.width * i / 10;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        gridPaint,
      );
    }

    // Calculate points
    final points = <Offset>[];
    for (int i = 0; i < data.length; i++) {
      final x = size.width * i / (data.length - 1);
      final normalizedValue = (data[i].value - minValue) / (maxValue - minValue);
      final y = size.height - (size.height * normalizedValue);
      points.add(Offset(x, y));
    }

    // Draw line
    final path = Path();
    if (points.isNotEmpty) {
      path.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      canvas.drawPath(path, paint);
    }

    // Draw points
    for (final point in points) {
      canvas.drawCircle(point, 4, pointPaint);
      canvas.drawCircle(point, 4, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2);
    }

    // Draw Y-axis labels
    for (int i = 0; i <= 5; i++) {
      final value = minValue + (maxValue - minValue) * (5 - i) / 5;
      final y = size.height * i / 5;
      
      textPainter.text = TextSpan(
        text: value.toStringAsFixed(0),
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 10,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(-30, y - textPainter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}