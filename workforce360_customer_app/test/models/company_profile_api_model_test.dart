import 'package:flutter_test/flutter_test.dart';
import 'package:workforce360_customer_app/data/models/company_profile_api_model.dart';
import 'package:workforce360_customer_app/data/models/address_model.dart';

void main() {
  group('CompanyProfileApiModel', () {
    // Sample API response from backend
    final sampleApiResponse = {
      'id': 'C001',
      'firebase_uid': 'uid-123',
      'company_name': 'ABC Pvt Ltd',
      'industry_id': 'ind-001',
      'industry_name': 'Manufacturing',
      'gst_number': '29ABCDE1234F1Z5',
      'auth_phone': '+91XXXXXXXXXX',
      'contact_person_name': 'John Doe',
      'contact_phone': '9876543210',
      'contact_email': 'john@abc.com',
      'logo_url': 'https://example.com/logo.png',
      'status': 'ACTIVE',
      'is_verified': true,
      'is_active': true,
      'profile_image': null,
      'addresses': [
        {
          'unitName': 'Main Office',
          'address': '123 Main St',
          'city': 'Mumbai',
          'state': 'MH',
          'pincode': '400001',
          'lat': 19.0760,
          'lng': 72.8777,
        },
        {
          'unitName': 'Branch Office',
          'address': '456 Branch Ave',
          'city': 'Delhi',
          'state': 'DL',
          'pincode': '110001',
        }
      ],
      'documents': [
        {
          'document_type': 'gst',
          'document_url': 'https://example.com/gst.pdf',
        },
        {
          'document_type': 'regCertificate',
          'document_url': 'https://example.com/reg.pdf',
        },
        {
          'document_type': 'gst',
          'document_url': 'https://example.com/gst2.pdf',
        }
      ],
      'created_at': '2025-01-22T10:30:00Z',
      'updated_at': '2025-01-22T15:45:00Z',
    };

    test('fromApi creates model from API response', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      expect(model.id, 'C001');
      expect(model.companyName, 'ABC Pvt Ltd');
      expect(model.industryName, 'Manufacturing');
      expect(model.contactEmail, 'john@abc.com');
      expect(model.status, 'ACTIVE');
      expect(model.isVerified, true);
      expect(model.isActive, true);
    });

    test('handles snake_case and camelCase field names', () {
      // Response with camelCase instead of snake_case
      final camelCaseResponse = {
        'id': 'C001',
        'firebaseUid': 'uid-123',
        'companyName': 'XYZ Corp',
        'industryId': 'ind-002',
        'industryName': 'IT Services',
        'gstNumber': 'GSTNUM123',
        'authPhone': '+919999999999',
        'contactPersonName': 'Jane Smith',
        'contactPhone': '9999999999',
        'contactEmail': 'jane@xyz.com',
        'logoUrl': 'https://example.com/logo2.png',
        'status': 'PENDING',
        'isVerified': false,
        'isActive': true,
        'addresses': [],
        'documents': [],
      };

      final model = CompanyProfileApiModel.fromApi(camelCaseResponse);

      expect(model.id, 'C001');
      expect(model.companyName, 'XYZ Corp');
      expect(model.firebaseUid, 'uid-123');
      expect(model.logoUrl, 'https://example.com/logo2.png');
      expect(model.status, 'PENDING');
    });

    test('handles nullable fields gracefully', () {
      final minimalResponse = {
        'id': 'C002',
        'firebase_uid': 'uid-456',
        'company_name': 'Simple Ltd',
        'industry_id': 'ind-003',
        'industry_name': 'Services',
        'contact_person_name': 'Bob',
        'contact_phone': '9876543210',
        'contact_email': 'bob@simple.com',
        'status': 'ACTIVE',
        'is_verified': false,
        'is_active': true,
        // No optional fields
        'addresses': [],
        'documents': [],
      };

      final model = CompanyProfileApiModel.fromApi(minimalResponse);

      expect(model.gstNumber, isNull);
      expect(model.authPhone, isNull);
      expect(model.logoUrl, isNull);
      expect(model.profileImage, isNull);
      expect(model.addresses.isEmpty, true);
      expect(model.documents.isEmpty, true);
    });

    test('parses addresses correctly', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      expect(model.addresses.length, 2);
      expect(model.addresses[0].unitName, 'Main Office');
      expect(model.addresses[0].city, 'Mumbai');
      expect(model.addresses[1].unitName, 'Branch Office');
      expect(model.addresses[1].city, 'Delhi');
    });

    test('parses documents correctly', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      expect(model.documents.length, 3);
      expect(model.documents[0].documentType, 'gst');
      expect(model.documents[1].documentType, 'regCertificate');
    });

    test('getDocumentsByType groups documents correctly', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      final grouped = model.getDocumentsByType();

      expect(grouped['gst']?.length, 2);
      expect(grouped['regCertificate']?.length, 1);
      expect(grouped['gst']?[0], 'https://example.com/gst.pdf');
      expect(grouped['gst']?[1], 'https://example.com/gst2.pdf');
    });

    test('getPrimaryAddress returns Main Office first', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      final primary = model.getPrimaryAddress();

      expect(primary, isNotNull);
      expect(primary!.unitName, 'Main Office');
    });

    test('getPrimaryAddress returns first if no Main Office', () {
      final responseWithoutMain = {
        ...sampleApiResponse,
        'addresses': [
          {
            'unitName': 'Branch A',
            'address': 'Address A',
            'city': 'CityA',
            'state': 'StateA',
            'pincode': '123456',
          },
          {
            'unitName': 'Branch B',
            'address': 'Address B',
            'city': 'CityB',
            'state': 'StateB',
            'pincode': '654321',
          }
        ]
      };

      final model = CompanyProfileApiModel.fromApi(responseWithoutMain);
      final primary = model.getPrimaryAddress();

      expect(primary, isNotNull);
      expect(primary!.unitName, 'Branch A');
    });

    test('getLogoUrl returns logo_url when available', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      expect(model.getLogoUrl(), 'https://example.com/logo.png');
    });

    test('getLogoUrl falls back to profile_image', () {
      final responseWithoutLogo = {
        ...sampleApiResponse,
        'logo_url': null,
        'profile_image': 'https://example.com/profile.png',
      };

      final model = CompanyProfileApiModel.fromApi(responseWithoutLogo);

      expect(model.getLogoUrl(), 'https://example.com/profile.png');
    });

    test('isBusinessActive reflects status and active flag', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      expect(model.isBusinessActive, true);

      final inactiveResponse = {
        ...sampleApiResponse,
        'is_active': false,
      };

      final inactiveModel = CompanyProfileApiModel.fromApi(inactiveResponse);
      expect(inactiveModel.isBusinessActive, false);

      final blockedResponse = {
        ...sampleApiResponse,
        'status': 'BLOCKED',
      };

      final blockedModel = CompanyProfileApiModel.fromApi(blockedResponse);
      expect(blockedModel.isBusinessActive, false);
    });

    test('parses timestamps correctly', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      expect(model.createdAt, isNotNull);
      expect(model.updatedAt, isNotNull);
      expect(model.createdAt!.isBefore(model.updatedAt!), true);
    });

    test('toCompanyRegistrationMap converts model correctly', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      final map = model.toCompanyRegistrationMap();

      expect(map['companyId'], 'C001');
      expect(map['companyName'], 'ABC Pvt Ltd');
      expect(map['industry'], 'Manufacturing');
      expect(map['email'], 'john@abc.com');
      expect(map['phone'], '9876543210');
      expect((map['addresses'] as List).length, 2);
    });

    test('handles empty documents gracefully', () {
      final responseWithEmptyDocs = {
        ...sampleApiResponse,
        'documents': [
          {
            'document_type': 'empty',
            'document_url': '', // Empty URL
          }
        ]
      };

      final model = CompanyProfileApiModel.fromApi(responseWithEmptyDocs);
      final grouped = model.getDocumentsByType();

      // Empty URLs should not be included
      expect(grouped['empty'], isNull);
    });

    test('toString returns readable representation', () {
      final model = CompanyProfileApiModel.fromApi(sampleApiResponse);

      final str = model.toString();

      expect(str, contains('C001'));
      expect(str, contains('ABC Pvt Ltd'));
      expect(str, contains('ACTIVE'));
    });
  });

  group('DocumentInfo', () {
    test('fromMap creates document from JSON', () {
      final doc = DocumentInfo.fromMap({
        'document_type': 'gst',
        'document_url': 'https://example.com/doc.pdf',
      });

      expect(doc.documentType, 'gst');
      expect(doc.documentUrl, 'https://example.com/doc.pdf');
    });

    test('handles snake_case and camelCase', () {
      final doc1 = DocumentInfo.fromMap({
        'document_type': 'gst',
        'document_url': 'https://example.com/1.pdf',
      });

      final doc2 = DocumentInfo.fromMap({
        'documentType': 'gst',
        'documentUrl': 'https://example.com/2.pdf',
      });

      expect(doc1.documentType, doc2.documentType);
      expect(doc1.documentUrl, doc2.documentUrl);
    });

    test('toMap returns serializable map', () {
      final doc = DocumentInfo(
        documentType: 'gst',
        documentUrl: 'https://example.com/doc.pdf',
      );

      final map = doc.toMap();

      expect(map['documentType'], 'gst');
      expect(map['documentUrl'], 'https://example.com/doc.pdf');
    });
  });
}
