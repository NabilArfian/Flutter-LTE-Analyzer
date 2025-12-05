import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math' as math;

class MapsScreen extends StatefulWidget {
  @override
  _MapsScreenState createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  MapController? _mapController;
  List<SignalDataPoint> signalPoints = [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    loadSignalData();
  }

  Future<void> loadSignalData() async {
    try {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });

      // --- MODIFIED: Added 'rssi' to the select query ---
      final response = await Supabase.instance.client
          .from('4g_analyze')
          .select(
            'id, lat, long, rsrp, rsrq, sinr, ping, operator, image, created_at, rssi',
          )
          .order('created_at', ascending: false)
          .limit(100);

      print('Raw response count: ${response.length}');
      print('Sample data: ${response.isNotEmpty ? response.first : 'No data'}');

      List<SignalDataPoint> points = [];
      int validPoints = 0;
      int invalidPoints = 0;

      for (var data in response) {
        print('Processing data ID: ${data['id']}');

        LatLng? location = await extractLocationFromData(data);

        if (location != null) {
          // --- MODIFIED: Added 'rssi' to the SignalDataPoint ---
          points.add(
            SignalDataPoint(
              id: data['id']?.toString() ?? 'unknown',
              location: location,
              rsrp: _parseDouble(data['rsrp'], -100.0),
              rsrq: _parseDouble(data['rsrq'], -10.0),
              sinr: _parseDouble(data['sinr'], 0.0),
              rssi: _parseDouble(data['rssi'], -85.0), // Added RSSI
              ping: _parseDouble(data['ping'], 0.0),
              operator: data['operator']?.toString() ?? 'Unknown',
              imageUrl: data['image']?.toString(),
              timestamp: _parseDateTime(data['created_at']),
            ),
          );
          validPoints++;
          print(
            'Valid point created: ${location.latitude}, ${location.longitude}',
          );
        } else {
          invalidPoints++;
          print('Invalid point - no coordinates found for ID: ${data['id']}');
        }
      }

      print('Total valid points: $validPoints, invalid points: $invalidPoints');

      setState(() {
        signalPoints = points;
        isLoading = false;
      });

      await Future.delayed(Duration(milliseconds: 500));

      if (points.isNotEmpty && _mapController != null) {
        print('Fitting map to ${points.length} points');
        _fitMapToPoints();
      } else {
        print('No valid points found');
      }
    } catch (e) {
      print('Error in loadSignalData: $e');
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
      });
    }
  }

  double _parseDouble(dynamic value, double defaultValue) {
    if (value == null) return defaultValue;

    try {
      if (value is String) {
        return double.parse(value);
      } else if (value is num) {
        return value.toDouble();
      }
    } catch (e) {
      print('Error parsing double value: $value, error: $e');
    }

    return defaultValue;
  }

  DateTime _parseDateTime(dynamic value) {
    if (value == null) return DateTime.now();

    try {
      if (value is String) {
        return DateTime.parse(value);
      } else if (value is DateTime) {
        return value;
      }
    } catch (e) {
      print('Error parsing DateTime value: $value, error: $e');
    }

    return DateTime.now();
  }

  Future<LatLng?> extractLocationFromData(Map<String, dynamic> data) async {
    if (data['lat'] != null && data['long'] != null) {
      try {
        double lat = _parseDouble(data['lat'], 999);
        double lng = _parseDouble(data['long'], 999);

        if (lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
          return LatLng(lat, lng);
        } else {
          print('Invalid coordinates: lat=$lat, lng=$lng');
          return null;
        }
      } catch (e) {
        print('Error parsing lat/long: $e');
      }
    }
    print('No valid coordinates found in data');
    return null;
  }

  void _fitMapToPoints() {
    if (signalPoints.isEmpty || _mapController == null) return;

    try {
      LatLngBounds bounds = LatLngBounds.fromPoints(
        signalPoints.map((p) => p.location).toList(),
      );
      _mapController!.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: EdgeInsets.all(50)),
      );
    } catch (e) {
      print('Error fitting map to bounds: $e');
      if (signalPoints.isNotEmpty) {
        _mapController!.move(signalPoints.first.location, 13.0);
      }
    }
  }

  Color _getOperatorColor(String operator) {
    switch (operator.toLowerCase()) {
      case 'telkomsel':
        return Colors.red;
      case 'indosat':
      case 'indosat ooredoo':
        return Colors.yellow.shade700;
      case 'xl':
      case 'xl axiata':
        return Colors.blue;
      case 'tri':
      case '3':
      case 'three':
        return Colors.orange;
      case 'smartfren':
        return Colors.purple;
      case 'by.u':
        return Colors.pink;
      default:
        return Colors.grey;
    }
  }

  String _getOperatorShortName(String operator) {
    switch (operator.toLowerCase()) {
      case 'telkomsel':
        return 'TSEL';
      case 'indosat':
      case 'indosat ooredoo':
        return 'ISAT';
      case 'xl':
      case 'xl axiata':
        return 'XL';
      case 'tri':
      case '3':
      case 'three':
        return '3';
      case 'smartfren':
        return 'SMRT';
      case 'by.u':
        return 'BYU';
      default:
        return operator.length > 4
            ? operator.substring(0, 4).toUpperCase()
            : operator.toUpperCase();
    }
  }

  Color _getSignalColor(SignalDataPoint point) {
    String quality = _getSignalQuality(point);
    switch (quality) {
      case 'Excellent':
        return Colors.green;
      case 'Good':
        return Colors.orange;
      case 'Fair':
        return Colors.red;
      case 'Poor':
      default:
        return Colors.grey;
    }
  }

  /// --- MODIFIED: Unified analysis logic based on the provided table ---
  String _getSignalQuality(SignalDataPoint point) {
    int excellentCount = 0;
    int goodCount = 0;
    int fairCount = 0;
    int poorCount = 0;

    // RSRP Analysis based on the table
    if (point.rsrp >= -80)
      excellentCount++;
    else if (point.rsrp >= -90)
      goodCount++;
    else if (point.rsrp >= -100)
      fairCount++;
    else
      poorCount++;

    // RSRQ Analysis based on the table
    if (point.rsrq >= -10)
      excellentCount++;
    else if (point.rsrq >= -15)
      goodCount++;
    else if (point.rsrq >= -20)
      fairCount++;
    else
      poorCount++;

    // SINR Analysis based on the table
    if (point.sinr >= 20)
      excellentCount++;
    else if (point.sinr >= 13)
      goodCount++;
    else if (point.sinr >= 0)
      fairCount++;
    else
      poorCount++;

    // RSSI Analysis based on the table
    if (point.rssi >= -65)
      excellentCount++;
    else if (point.rssi >= -75)
      goodCount++;
    else if (point.rssi >= -85)
      fairCount++;
    else
      poorCount++;

    // Ping Analysis based on the table
    if (point.ping > 0 && point.ping <= 50)
      excellentCount++;
    else if (point.ping <= 100)
      goodCount++;
    else if (point.ping <= 150)
      fairCount++;
    else
      poorCount++;

    // --- Unified Hierarchical Logic (for 5 parameters) ---
    if (excellentCount >= 4) {
      return 'Excellent';
    } else if ((excellentCount + goodCount) >= 4 && poorCount == 0) {
      return 'Good';
    } else if (poorCount <= 1) {
      return 'Fair';
    } else {
      return 'Poor';
    }
  }

  void _showSignalDetails(SignalDataPoint point) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Signal Details - ${point.operator}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 150,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.grey[300],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child:
                        point.imageUrl != null && point.imageUrl!.isNotEmpty
                            ? Transform.rotate(
                              angle:
                                  90 *
                                  math.pi /
                                  180, // rotasi 90 derajat searah jarum jam
                              child: Image.network(
                                point.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  print('Error loading network image: $error');
                                  return _buildFallbackImage();
                                },
                                loadingBuilder: (
                                  context,
                                  child,
                                  loadingProgress,
                                ) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      value:
                                          loadingProgress.expectedTotalBytes !=
                                                  null
                                              ? loadingProgress
                                                      .cumulativeBytesLoaded /
                                                  loadingProgress
                                                      .expectedTotalBytes!
                                              : null,
                                    ),
                                  );
                                },
                              ),
                            )
                            : _buildFallbackImage(),
                  ),
                ),
                SizedBox(height: 16),
                _buildDetailRow(
                  'Location',
                  '${point.location.latitude.toStringAsFixed(6)}, ${point.location.longitude.toStringAsFixed(6)}',
                ),
                _buildDetailRow('RSRP', '${point.rsrp.toStringAsFixed(1)} dBm'),
                _buildDetailRow('RSRQ', '${point.rsrq.toStringAsFixed(1)} dB'),
                _buildDetailRow('SINR', '${point.sinr.toStringAsFixed(1)} dB'),
                // --- MODIFIED: Added RSSI to the details view ---
                _buildDetailRow('RSSI', '${point.rssi.toStringAsFixed(1)} dBm'),
                _buildDetailRow('Ping', '${point.ping.toStringAsFixed(0)} ms'),
                _buildDetailRow('Quality', _getSignalQuality(point)),
                _buildDetailRow('Operator', point.operator),
                _buildDetailRow(
                  'Timestamp',
                  '${point.timestamp.day}/${point.timestamp.month}/${point.timestamp.year} ${point.timestamp.hour}:${point.timestamp.minute.toString().padLeft(2, '0')} WIB',
                ),
                if (point.imageUrl != null && point.imageUrl!.isNotEmpty)
                  _buildDetailRow('Image URL', point.imageUrl!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFallbackImage() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue[200]!, Colors.blue[400]!],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.signal_cellular_alt, size: 40, color: Colors.white),
            SizedBox(height: 8),
            Text(
              'Signal Measurement',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value, style: TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('4G Signal Map'),
        leading: IconButton(
          icon: Icon(Icons.home),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        actions: [
          IconButton(icon: Icon(Icons.refresh), onPressed: loadSignalData),
        ],
      ),
      body: Column(
        children: [
          // Header
          Container(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  '4G LTE Analyzer - Maps View',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                if (signalPoints.isNotEmpty)
                  Text(
                    '${signalPoints.length} measurement points',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
              ],
            ),
          ),

          // Map
          Expanded(
            child:
                isLoading
                    ? Center(child: CircularProgressIndicator())
                    : errorMessage != null
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(errorMessage!),
                          SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: loadSignalData,
                            child: Text('Retry'),
                          ),
                        ],
                      ),
                    )
                    : Stack(
                      children: [
                        if (_mapController != null)
                          FlutterMap(
                            mapController: _mapController!,
                            options: MapOptions(
                              initialCenter: LatLng(-6.595038, 106.816635),
                              initialZoom: 13.0,
                              onTap: (tapPosition, point) {
                                print(
                                  'Map tapped at: ${point.latitude}, ${point.longitude}',
                                );
                              },
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",
                                subdomains: const ['a', 'b', 'c'],
                              ),
                              MarkerLayer(
                                markers:
                                    signalPoints.map((point) {
                                      return Marker(
                                        width: 80.0,
                                        height: 60.0,
                                        point: point.location,
                                        child: GestureDetector(
                                          onTap: () {
                                            print(
                                              'Marker tapped: ${point.id} - ${point.operator}',
                                            );
                                            _showSignalDetails(point);
                                          },
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: _getOperatorColor(
                                                    point.operator,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: Colors.white,
                                                    width: 1,
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.black26,
                                                      blurRadius: 2,
                                                      offset: Offset(0, 1),
                                                    ),
                                                  ],
                                                ),
                                                child: Text(
                                                  _getOperatorShortName(
                                                    point.operator,
                                                  ),
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 8,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(height: 2),
                                              Container(
                                                width: 40,
                                                height: 40,
                                                decoration: BoxDecoration(
                                                  color: _getSignalColor(point),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: Colors.white,
                                                    width: 2,
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.black26,
                                                      blurRadius: 4,
                                                      offset: Offset(0, 2),
                                                    ),
                                                  ],
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    _getSignalQuality(point)[0],
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                              ),
                            ],
                          ),
                        if (_mapController == null)
                          Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 16),
                                Text('Initializing map...'),
                              ],
                            ),
                          ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Markers: ${signalPoints.length}',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
          ),

          // Legend
          Container(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Signal Quality Legend',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildLegendItem(
                              Colors.green,
                              'Excellent\n4+ params Exc.',
                            ),
                            _buildLegendItem(
                              Colors.orange,
                              'Good\n4+ params Good+',
                            ),
                            _buildLegendItem(
                              Colors.red,
                              'Fair\n< 2 poor params',
                            ),
                            _buildLegendItem(
                              Colors.grey,
                              'Poor\n2+ poor params',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Operator Legend',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _buildOperatorLegend(Colors.red, 'TSEL'),
                            _buildOperatorLegend(
                              Colors.yellow.shade700,
                              'ISAT',
                            ),
                            _buildOperatorLegend(Colors.blue, 'XL'),
                            _buildOperatorLegend(Colors.orange, '3'),
                            _buildOperatorLegend(Colors.purple, 'SMRT'),
                            _buildOperatorLegend(Colors.pink, 'BYU'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperatorLegend(Color color, String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Column(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1),
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10),
        ),
      ],
    );
  }
}

// --- MODIFIED: Added 'rssi' to the data class ---
class SignalDataPoint {
  final String id;
  final LatLng location;
  final double rsrp;
  final double rsrq;
  final double sinr;
  final double rssi; // Added RSSI
  final double ping;
  final String operator;
  final String? imageUrl;
  final DateTime timestamp;

  SignalDataPoint({
    required this.id,
    required this.location,
    required this.rsrp,
    required this.rsrq,
    required this.sinr,
    required this.rssi, // Added RSSI
    required this.ping,
    required this.operator,
    this.imageUrl,
    required this.timestamp,
  });
}
