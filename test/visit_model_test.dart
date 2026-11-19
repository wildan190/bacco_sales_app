import 'package:flutter_test/flutter_test.dart';
import 'package:bacco_sales_app/models/visit.dart';

void main() {
  test('S3 URL is preserved as-is', () {
    final visit = StoreVisit(
      id: 1,
      userId: 1,
      storeId: 1,
      photoUrl: 'https://s3.nevaobjects.id/huntr-dev/visits/test.jpg',
    );
    expect(
      visit.resolvedPhotoUrl,
      'https://s3.nevaobjects.id/huntr-dev/visits/test.jpg',
    );
  });

  test('Localhost photo URL is rewritten to active api origin', () {
    final visit = StoreVisit(
      id: 2,
      userId: 1,
      storeId: 1,
      photoUrl: 'http://localhost:8000/storage/visits/test.jpg',
    );
    expect(visit.resolvedPhotoUrl, isNotNull);
    expect(visit.resolvedPhotoUrl, contains('/storage/visits/test.jpg'));
  });

  test('Bare relative path photo URL is prefixed with storage', () {
    final visit = StoreVisit(
      id: 3,
      userId: 1,
      storeId: 1,
      photoUrl: 'visits/test.jpg',
    );
    expect(visit.resolvedPhotoUrl, isNotNull);
    expect(visit.resolvedPhotoUrl, contains('storage/visits/test.jpg'));
  });
}
