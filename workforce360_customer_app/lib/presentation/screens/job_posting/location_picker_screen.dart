import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_places_flutter/google_places_flutter.dart';
import 'package:google_places_flutter/model/prediction.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import '../../../config/api_keys.dart';

class LocationPickerScreen extends StatefulWidget {
  final LatLng initialLocation;

  const LocationPickerScreen({
    super.key,
    required this.initialLocation,
  });

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  late GoogleMapController _mapController;
  LatLng? _selectedLocation;
  String _selectedAddress = "Tap on the map to select location";
  bool _isLoading = false;
  Set<Marker> _markers = {};
  final TextEditingController _searchController = TextEditingController();


  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;
    _updateMarker();
    _getAddressFromLatLng(widget.initialLocation);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _updateMarker() {
    setState(() {
      _markers = {
        if (_selectedLocation != null)
          Marker(
            markerId: const MarkerId('selected'),
            position: _selectedLocation!,
            draggable: true,
            onDragEnd: (LatLng position) {
              _onLocationSelected(position);
            },
            infoWindow: const InfoWindow(
              title: 'Selected Job Location',
              snippet: 'Drag to adjust position',
            ),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          ),
      };
    });
  }

  void _onLocationSelected(LatLng location) {
    setState(() {
      _selectedLocation = location;
      _isLoading = true;
    });
    _updateMarker();
    _getAddressFromLatLng(location);
  }

  Future<void> _getAddressFromLatLng(LatLng location) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final address = "${place.name ?? ''}, ${place.locality ?? ''}, ${place.administrativeArea ?? ''}, ${place.country ?? ''}";
        setState(() {
          _selectedAddress = address.replaceAll(RegExp(r'^, |, $'), '').replaceAll(RegExp(r', ,'), ', ');
          _isLoading = false;
        });
      } else {
        setState(() {
          _selectedAddress = "Selected Location (${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)})";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _selectedAddress = "Selected Location (${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)})";
        _isLoading = false;
      });
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  void _confirmLocation() {
    if (_selectedLocation != null) {
      Navigator.pop(context, _selectedLocation);
    }
  }

  void _getCurrentLocation() async {
    try {
      // Use the initial location for now - in a real app, you'd get current position
      final currentLocation = widget.initialLocation;
      _mapController.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: currentLocation,
            zoom: 15,
          ),
        ),
      );
      _onLocationSelected(currentLocation);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Could not get current location")),
      );
    }
  }

  Future<void> _moveToPlace(String placeId) async {
    try {
      final url = 'https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=${ApiKeys.googleMapsApiKey}';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'OK') {
          final location = data['result']['geometry']['location'];
          final lat = location['lat'];
          final lng = location['lng'];

          final newLocation = LatLng(lat, lng);

          setState(() {
            _selectedLocation = newLocation;
          });

          _updateMarker();

          _mapController.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: newLocation,
                zoom: 16,
              ),
            ),
          );

          await _getAddressFromLatLng(newLocation);
          _searchController.clear();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error selecting location: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final searchBackgroundColor = isDarkMode ? Theme.of(context).cardColor : Colors.white;
    final hintColor = isDarkMode ? Colors.grey[500] : Colors.grey[400];

    return Scaffold(
      appBar: AppBar(
        title: const Text("Select Job Location"),
        actions: [
          IconButton(
            onPressed: _getCurrentLocation,
            icon: const Icon(Icons.my_location),
            tooltip: "My Location",
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar with Google Places autocomplete
          Container(
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              color: searchBackgroundColor,
              child: GooglePlaceAutoCompleteTextField(
                textEditingController: _searchController,
                googleAPIKey: ApiKeys.googleMapsApiKey,
                inputDecoration: InputDecoration(
                  hintText: 'Search location',
                  hintStyle: TextStyle(color: hintColor),
                  prefixIcon: Icon(Icons.search, color: Theme.of(context).primaryColor),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: searchBackgroundColor,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
                debounceTime: 400,
                countries: const ["in"], // Restrict to India, change as needed
                isLatLngRequired: true,
                getPlaceDetailWithLatLng: (Prediction prediction) {
                  if (prediction.placeId != null) {
                    _moveToPlace(prediction.placeId!);
                  }
                },
                itemClick: (Prediction prediction) {
                  _searchController.text = prediction.description ?? "";
                  _searchController.selection = TextSelection.fromPosition(
                    TextPosition(offset: _searchController.text.length),
                  );
                },
                seperatedBuilder: const Divider(height: 1),
                containerHorizontalPadding: 0,
                itemBuilder: (context, index, Prediction prediction) {
                  final iconColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
                  final secondaryTextColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];
                  final arrowColor = isDarkMode ? Colors.grey[600] : Colors.grey[400];

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.location_on, color: iconColor, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prediction.structuredFormatting?.mainText ?? prediction.description ?? "",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(context).textTheme.bodyLarge?.color,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (prediction.structuredFormatting?.secondaryText != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  prediction.structuredFormatting!.secondaryText!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondaryTextColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(Icons.north_west, color: arrowColor, size: 16),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

          // Address display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: isDarkMode
                ? Theme.of(context).cardColor.withValues(alpha: 0.5)
                : Colors.blue.shade50,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Selected Address:",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Theme.of(context).textTheme.titleMedium?.color,
                  ),
                ),
                const SizedBox(height: 4),
                if (_isLoading)
                  Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "Getting address...",
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ],
                  )
                else
                  Text(
                    _selectedAddress,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).textTheme.bodyMedium?.color,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  "Tip: Tap anywhere on the map or drag the marker to select location",
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey,
                  ),
                ),
              ],
            ),
          ),

          // Map
          Expanded(
            child: GoogleMap(
              onMapCreated: _onMapCreated,
              initialCameraPosition: CameraPosition(
                target: widget.initialLocation,
                zoom: 15,
              ),
              markers: _markers,
              onTap: _onLocationSelected,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
              mapToolbarEnabled: false,
            ),
          ),

          // Confirm button
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            child: ElevatedButton.icon(
              onPressed: _selectedLocation != null ? _confirmLocation : null,
              icon: const Icon(Icons.check),
              label: const Text("Confirm Location"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
