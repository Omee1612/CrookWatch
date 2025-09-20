import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

class DangerMap extends StatefulWidget {
  const DangerMap({super.key});

  @override
  State<DangerMap> createState() => _DangerMapState();
}

class _DangerMapState extends State<DangerMap> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _dangerData = []; // raw danger data
  List<Marker> _dangerMarkers = [];
  List<Marker> _sosMarkers = [];
  List<Map<String, dynamic>> _searchResults = [];

  LatLng _mapCenter = LatLng(23.8103, 90.4125); // Dhaka
  double _zoom = 13.0;
  Position? _currentPosition;

  final double _dangerRadiusMeters = 100;

  @override
  void initState() {
    super.initState();
    _loadDangerMarkers();
    _loadSOSMarkers();
    _getUserLocation();
  }

  Future<void> _getUserLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) return;
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    setState(() => _currentPosition = position);
    _mapController.move(LatLng(position.latitude, position.longitude), _zoom);
  }

  /// Load danger markers
  /// Load danger markers with cluster-based coloring
  void _loadDangerMarkers() {
    FirebaseFirestore.instance.collection('danger_zones').snapshots().listen((
      snapshot,
    ) {
      final now = DateTime.now();
      final List<QueryDocumentSnapshot> validDocs = snapshot.docs.where((doc) {
        final ts = (doc['timestamp'] as Timestamp?)?.toDate();
        return ts != null && now.difference(ts) <= const Duration(hours: 2);
      }).toList();

      List<List<QueryDocumentSnapshot>> clusters = [];

      // Group into clusters based on distance
      for (var doc in validDocs) {
        final docLat = doc['latitude'] as double;
        final docLon = doc['longitude'] as double;
        final point = LatLng(docLat, docLon);

        bool added = false;
        for (var cluster in clusters) {
          final first = cluster.first;
          final firstLat = first['latitude'] as double;
          final firstLon = first['longitude'] as double;

          final distance = Distance().as(
            LengthUnit.Meter,
            LatLng(firstLat, firstLon),
            point,
          );

          if (distance <= _dangerRadiusMeters) {
            cluster.add(doc);
            added = true;
            break;
          }
        }

        if (!added) clusters.add([doc]);
      }

      // Build markers from clusters
      List<Marker> newMarkers = [];

      for (var cluster in clusters) {
        final centerLat =
            cluster
                .map((d) => d['latitude'] as double)
                .reduce((a, b) => a + b) /
            cluster.length;
        final centerLon =
            cluster
                .map((d) => d['longitude'] as double)
                .reduce((a, b) => a + b) /
            cluster.length;
        final point = LatLng(centerLat, centerLon);
        final count = cluster.length;

        Color color;
        double size;

        if (count >= 20) {
          color = Colors.red;
          size = 50;
        } else if (count >= 10) {
          color = Colors.yellow;
          size = 40;
        } else {
          color = Colors.grey;
          size = 30;
        }

        final descriptions = cluster.map((d) => d['description']).join('\n\n');

        newMarkers.add(
          Marker(
            point: point,
            width: size,
            height: size,
            child: GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text('Danger Zone ($count reports)'),
                    content: Text(descriptions),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
              child: Icon(Icons.warning, color: color, size: size),
            ),
          ),
        );
      }

      setState(() => _dangerMarkers = newMarkers);
    });
  }

  /// Recalculate marker colors based on nearby points
  void _rebuildDangerMarkers() {
    List<Marker> newMarkers = [];

    for (var d in _dangerData) {
      final point = LatLng(d['latitude'], d['longitude']);

      // Count nearby markers (within radius)
      int count = _dangerData.where((other) {
        final distance = Distance().as(
          LengthUnit.Meter,
          LatLng(other['latitude'], other['longitude']),
          point,
        );
        return distance <= _dangerRadiusMeters;
      }).length;

      // Determine color and size based on nearby count
      Color color;
      double size;
      if (count >= 20) {
        color = Colors.red;
        size = 50;
      } else if (count >= 10) {
        color = Colors.yellow;
        size = 40;
      } else {
        color = Colors.grey;
        size = 30;
      }

      newMarkers.add(
        Marker(
          point: point,
          width: size,
          height: size,
          child: GestureDetector(
            onTap: () => _showDangerDialog(d['description']),
            child: Icon(Icons.warning, color: color, size: size),
          ),
        ),
      );
    }

    setState(() => _dangerMarkers = newMarkers);
  }

  void _showDangerDialog(String description) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Danger'),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _addDangerMarker(LatLng point) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Report Danger'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Describe the danger'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (text == null || text.isEmpty) return;

    // Add to Firestore
    await FirebaseFirestore.instance.collection('danger_zones').add({
      'latitude': point.latitude,
      'longitude': point.longitude,
      'description': text,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // Update locally and recalc colors
    _dangerData.add({
      'latitude': point.latitude,
      'longitude': point.longitude,
      'description': text,
    });

    _rebuildDangerMarkers();
  }

  /// Load SOS markers (2h limit)
  void _loadSOSMarkers() {
    FirebaseFirestore.instance.collection('help_in_need').snapshots().listen((
      snapshot,
    ) {
      final now = DateTime.now();
      List<Marker> newMarkers = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final ts = (data['timestamp'] as Timestamp?)?.toDate();
        if (ts == null || now.difference(ts) > const Duration(hours: 2))
          continue;

        final latRaw = data['latitude'];
        final lonRaw = data['longitude'];
        if (latRaw == null || lonRaw == null) continue;

        final lat = latRaw is double ? latRaw : (latRaw as num).toDouble();
        final lon = lonRaw is double ? lonRaw : (lonRaw as num).toDouble();
        final userEmail = (data['userEmail'] ?? 'Unknown').toString();

        newMarkers.add(
          Marker(
            point: LatLng(lat, lon),
            width: 50,
            height: 50,
            child: GestureDetector(
              onTap: () => _showSOSDialog(userEmail),
              child: const Icon(Icons.sos, color: Colors.red, size: 50),
            ),
          ),
        );
      }

      setState(() => _sosMarkers = newMarkers);
    });
  }

  void _showSOSDialog(String email) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('SOS Alert'),
        content: Text("User $email needs help here!"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendSOS() async {
    if (_currentPosition == null) {
      Get.snackbar("Error", "Location not available yet.");
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Get.snackbar("Error", "You must be logged in to send SOS.");
      return;
    }

    await user.reload();

    final sosData = {
      'userId': user.uid,
      'userEmail': user.email ?? 'Unknown',
      'latitude': _currentPosition!.latitude,
      'longitude': _currentPosition!.longitude,
      'timestamp': FieldValue.serverTimestamp(),
    };

    await FirebaseFirestore.instance.collection('help_in_need').add(sosData);

    _loadSOSMarkers(); // refresh

    Get.snackbar(
      "SOS Sent",
      "Your emergency alert has been sent!",
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  /// Search via Nominatim
  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) {
      setState(() => _searchResults.clear());
      return;
    }

    final url =
        "https://nominatim.openstreetmap.org/search?q=$query&countrycodes=BD&format=json&addressdetails=1&limit=5";
    final response = await http.get(
      Uri.parse(url),
      headers: {'User-Agent': 'FlutterMapApp/1.0'},
    );

    if (response.statusCode == 200) {
      final List results = json.decode(response.body);
      setState(() {
        _searchResults = results
            .map((place) {
              final latRaw = place['lat'];
              final lonRaw = place['lon'];
              if (latRaw == null || lonRaw == null) return null;

              final lat = double.parse(latRaw.toString());
              final lon = double.parse(lonRaw.toString());
              final name = place['display_name'] ?? 'Unknown';

              return {'lat': lat, 'lon': lon, 'display_name': name};
            })
            .whereType<Map<String, dynamic>>()
            .toList();
      });
    }
  }

  void _goToLocation(double lat, double lon) {
    setState(() {
      _mapCenter = LatLng(lat, lon);
      _zoom = 15.0;
      _searchController.clear();
      _searchResults.clear();
    });
    _mapController.move(_mapCenter, _zoom);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Danger Map")),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.redAccent,
        onPressed: _sendSOS,
        child: const Icon(Icons.sos, size: 28),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _mapCenter,
              initialZoom: _zoom,
              onTap: (tap, point) => _addDangerMarker(point),
            ),
            children: [
              TileLayer(
                urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                userAgentPackageName: "CrookWatchApp/1.0",
              ),
              MarkerLayer(
                markers: [
                  ..._dangerMarkers,
                  ..._sosMarkers,
                  if (_currentPosition != null)
                    Marker(
                      point: LatLng(
                        _currentPosition!.latitude,
                        _currentPosition!.longitude,
                      ),
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.person_pin_circle,
                        color: Colors.blue,
                        size: 40,
                      ),
                    ),
                ],
              ),
            ],
          ),
          // Search bar
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(8),
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search location...',
                      prefixIcon: Icon(Icons.search),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(12),
                    ),
                    onChanged: _searchLocation,
                  ),
                ),
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: const [
                        BoxShadow(blurRadius: 4, color: Colors.black26),
                      ],
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final result = _searchResults[index];
                        return ListTile(
                          title: Text(result['display_name']),
                          onTap: () =>
                              _goToLocation(result['lat'], result['lon']),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
