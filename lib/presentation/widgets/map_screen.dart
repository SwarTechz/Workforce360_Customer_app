import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class PickLocationPage extends StatefulWidget {
  final Position initialPosition;

  const PickLocationPage({super.key, required this.initialPosition});

  @override
  State<PickLocationPage> createState() => _PickLocationPageState();
}

class _PickLocationPageState extends State<PickLocationPage> {
  late GoogleMapController _mapController;
  late LatLng _currentLatLng;
  String? _currentAddress;

  @override
  void initState() {
    super.initState();
    _currentLatLng = LatLng(widget.initialPosition.latitude, widget.initialPosition.longitude);
    _updateAddress(_currentLatLng);
  }

  void _onCameraMove(CameraPosition position) {
    _currentLatLng = position.target;
  }

  Future<void> _updateAddress(LatLng latLng) async {
    final placemarks = await placemarkFromCoordinates(latLng.latitude, latLng.longitude);
    if (placemarks.isNotEmpty) {
      final place = placemarks.first;
      setState(() {
        _currentAddress =
        "${place.name}, ${place.locality}, ${place.administrativeArea}, ${place.country}";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Pick Location"),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: () {
              Navigator.pop(context, _currentLatLng);
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _currentLatLng,
              zoom: 16,
            ),
            onMapCreated: (controller) => _mapController = controller,
            onCameraMove: _onCameraMove,
            onCameraIdle: () => _updateAddress(_currentLatLng),
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
          ),
          Center(
            child: Icon(
              Icons.location_on,
              size: 50,
              color: Colors.red,
            ),
          ),
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0,2))
                ],
              ),
              child: Text(
                _currentAddress ?? "Fetching address...",
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
