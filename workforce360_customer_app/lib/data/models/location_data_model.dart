class LocationData {
  final double? lat;
  final double? lng;

  LocationData({
    this.lat,
    this.lng,
  });

  Map<String, dynamic> toMap() {
    return {
      'lat': lat,
      'lng': lng,
    };
  }

  factory LocationData.fromMap(Map<String, dynamic> map) {
    return LocationData(
      lat: map['lat']?.toDouble(),
      lng: map['lng']?.toDouble(),
    );
  }
}
