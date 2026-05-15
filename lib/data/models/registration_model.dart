import 'package:cloud_firestore/cloud_firestore.dart';

import 'location_data_model.dart';
import 'address_model.dart';

class CompanyRegistration {
  final String companyId;
  final String userId;
  final String companyName;
  final String industry;
  final String? industryId;
  final String? gst;
  final String contactPersonName;
  final String email;
  final String phone;
  final String? countryCode;
  final String? registeredPhoneNumber;
  final String address;
  final String city;
  final String state;
  final String pincode;
  final LocationData? location;
  final List<String> regCertificateUrls;
  final List<String> gstCertificateUrls;
  final List<String> idProofUrls;
  final List<String> companyPhotosUrls;
  final String? logoUrl;
  final DateTime? createdAt;
  final List<AddressModel> addresses;

  CompanyRegistration({
    required this.companyId,
    required this.userId,
    required this.companyName,
    required this.industry,
    this.industryId,
    this.gst,
    required this.contactPersonName,
    required this.email,
    required this.phone,
    this.countryCode,
    this.registeredPhoneNumber,
    required this.address,
    required this.city,
    required this.state,
    required this.pincode,
    this.location,
    required this.regCertificateUrls,
    required this.gstCertificateUrls,
    required this.idProofUrls,
    required this.companyPhotosUrls,
    this.logoUrl,
    this.createdAt,
    this.addresses = const [],
  });

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'companyId': companyId,
      'userId': userId,
      'companyName': companyName,
      'industry': industry,
      'industryId': industryId,
      'gst': gst ?? '',
      'contactPersonName': contactPersonName,
      'email': email,
      'phone': phone,
      'countryCode': countryCode ?? '+91',
      'registeredPhoneNumber': registeredPhoneNumber,
      'address': address,
      'city': city,
      'state': state,
      'pincode': pincode,
      'location': location?.toMap(),
      'regCertificateUrls': regCertificateUrls,
      'gstCertificateUrls': gstCertificateUrls,
      'idProofUrls': idProofUrls,
      'companyPhotosUrls': companyPhotosUrls,
      'logoUrl': logoUrl,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'addresses': addresses.map((addr) => addr.toMap()).toList(),
    };
  }


  // Create from Firestore document
  factory CompanyRegistration.fromMap(Map<String, dynamic> map) {
    return CompanyRegistration(
      companyId: map['companyId'] ?? '',
      userId: map['userId'] ?? '',
      companyName: map['companyName'] ?? '',
      industry: map['industry'] ?? '',
      industryId: map['industryId'],
      gst: map['gst'],
      contactPersonName: map['contactPersonName'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      countryCode: map['countryCode'] ?? '+91',
      registeredPhoneNumber: map['registeredPhoneNumber'],
      address: map['address'] ?? '',
      city: map['city'] ?? '',
      state: map['state'] ?? '',
      pincode: map['pincode'] ?? '',
      location: map['location'] != null ? LocationData.fromMap(map['location']) : null,
      regCertificateUrls: List<String>.from(map['regCertificateUrls'] ?? []),
      gstCertificateUrls: List<String>.from(map['gstCertificateUrls'] ?? []),
      idProofUrls: List<String>.from(map['idProofUrls'] ?? []),
      companyPhotosUrls: List<String>.from(map['companyPhotosUrls'] ?? []),
      logoUrl: map['logoUrl'],
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as Timestamp).toDate()
          : null,
      addresses: (map['addresses'] as List<dynamic>?)
              ?.map((addr) => AddressModel.fromMap(addr as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  // Create from Firestore DocumentSnapshot
  factory CompanyRegistration.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CompanyRegistration.fromMap(data);
  }

  // Copy with method for updates
  CompanyRegistration copyWith({
    String? companyId,
    String? userId,
    String? companyName,
    String? industry,
    String? industryId,
    String? gst,
    String? contactPersonName,
    String? email,
    String? phone,
    String? countryCode,
    String? registeredPhoneNumber,
    String? address,
    String? city,
    String? state,
    String? pincode,
    LocationData? location,
    List<String>? regCertificateUrls,
    List<String>? gstCertificateUrls,
    List<String>? idProofUrls,
    List<String>? companyPhotosUrls,
    String? logoUrl,
    DateTime? createdAt,
    List<AddressModel>? addresses,
  }) {
    return CompanyRegistration(
      companyId: companyId ?? this.companyId,
      userId: userId ?? this.userId,
      companyName: companyName ?? this.companyName,
      industry: industry ?? this.industry,
      industryId: industryId ?? this.industryId,
      gst: gst ?? this.gst,
      contactPersonName: contactPersonName ?? this.contactPersonName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      countryCode: countryCode ?? this.countryCode,
      registeredPhoneNumber: registeredPhoneNumber ?? this.registeredPhoneNumber,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      location: location ?? this.location,
      regCertificateUrls: regCertificateUrls ?? this.regCertificateUrls,
      gstCertificateUrls: gstCertificateUrls ?? this.gstCertificateUrls,
      idProofUrls: idProofUrls ?? this.idProofUrls,
      companyPhotosUrls: companyPhotosUrls ?? this.companyPhotosUrls,
      logoUrl: logoUrl ?? this.logoUrl,
      createdAt: createdAt ?? this.createdAt,
      addresses: addresses ?? this.addresses,
    );
  }
}
