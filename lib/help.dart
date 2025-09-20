import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'danger_map.dart';
import 'package:get/get.dart';

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  LatLng _mapCenter = LatLng(23.8103, 90.4125); // Default Dhaka
  double _zoom = 13.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Victims in Need"),
        backgroundColor: Colors.redAccent,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('help_in_need')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading alerts"));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                "No active SOS alerts",
                style: TextStyle(fontSize: 16, color: Colors.black54),
              ),
            );
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final lat = data['latitude'] as double?;
              final lon = data['longitude'] as double?;
              final email = data['userEmail'] ?? 'Anonymous';
              final time = (data['timestamp'] as Timestamp?)?.toDate();

              if (lat == null || lon == null) return const SizedBox.shrink();

              return ListTile(
                leading: const Icon(Icons.sos_rounded, color: Colors.redAccent),
                title: Text(email),
                subtitle: Text(
                  "Lat: ${lat.toStringAsFixed(4)}, Lon: ${lon.toStringAsFixed(4)}\n"
                  "${time != null ? time.toLocal().toString() : ''}",
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  // Navigate to DangerMap and focus on this location
                  Get.to(() => DangerMapFocused(target: LatLng(lat, lon)));
                },
              );
            },
          );
        },
      ),
    );
  }
}

/// This widget shows DangerMap focused on a single victim location
class DangerMapFocused extends StatefulWidget {
  final LatLng target;
  const DangerMapFocused({super.key, required this.target});

  @override
  State<DangerMapFocused> createState() => _DangerMapFocusedState();
}

class _DangerMapFocusedState extends State<DangerMapFocused> {
  final MapController _mapController = MapController();
  double _zoom = 17.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("SOS Location"),
        backgroundColor: Colors.redAccent,
      ),
      body: FlutterMap(
        mapController: _mapController,
        options: MapOptions(initialCenter: widget.target, initialZoom: _zoom),
        children: [
          TileLayer(
            urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
            userAgentPackageName: "CrookWatchApp/1.0",
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: widget.target,
                width: 50,
                height: 50,
                child: Icon(
                  Icons.sos_rounded,
                  color: Colors.redAccent,
                  size: 50,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
