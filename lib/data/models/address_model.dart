// Address model for multiple address support

class AddressModel {
  final String? id; // API address_id for updates
  final String unitName;
  final String address;
  final String city;
  final String state;
  // Optional coordinates for the address
  final double? lat;
  final double? lng;
  final String pincode;

  AddressModel({
    this.id,
    required this.unitName,
    required this.address,
    required this.city,
    required this.state,
    this.lat,
    this.lng,
    this.pincode = '',
  });

  factory AddressModel.fromMap(Map<String, dynamic> map) {
    // Debug: show available keys
    print('🔧 AddressModel.fromMap DEBUG: Available keys = ${map.keys.toList()}');

    final idValue = map['id'] ?? map['address_id'];
    final unitNameValue = map['unitName'] ?? map['unit_name'] ?? '';
    print('🔧 AddressModel.fromMap DEBUG: id="${map['id']}", address_id="${map['address_id']}", final id="$idValue"');
    print('🔧 AddressModel.fromMap DEBUG: unitName="${map['unitName']}", unit_name="${map['unit_name']}", final="$unitNameValue"');

    return AddressModel(
      id: idValue?.toString(),
      unitName: unitNameValue,
      address: map['address'] ?? '',
      city: map['city'] ?? '',
      state: map['state'] ?? '',
      // Accept multiple possible keys and numeric types for coordinates
      lat: (map['lat'] ?? map['latitude']) is num ? (map['lat'] ?? map['latitude']).toDouble() : null,
      lng: (map['lng'] ?? map['longitude']) is num ? (map['lng'] ?? map['longitude']).toDouble() : null,
      pincode: map['pincode'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'unitName': unitName,
      'address': address,
      'city': city,
      'state': state,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      'pincode': pincode,
    };
  }

  bool get isEmpty =>
      unitName.isEmpty &&
      address.isEmpty &&
      city.isEmpty &&
      state.isEmpty &&
      pincode.isEmpty;
}
