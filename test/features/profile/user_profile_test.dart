import 'package:flutter_test/flutter_test.dart';
import 'package:lovydate/features/profile/models/user_profile.dart';

void main() {
  group('UserProfile lifestyle details', () {
    test('does not report lifestyle details when the API omits them', () {
      final profile = UserProfile.fromJson(const {
        'userId': 'user-1',
        'displayName': 'Sam',
        'age': 25,
      });

      expect(profile.hasLifestyleDetails, isFalse);
      expect(profile.pets, isEmpty);
    });

    test('reports only lifestyle data supplied by the API', () {
      final profile = UserProfile.fromJson(const {
        'userId': 'user-2',
        'displayName': 'Alex',
        'age': 28,
        'pets': 'Has a cat',
      });

      expect(profile.hasLifestyleDetails, isTrue);
      expect(profile.pets, 'Has a cat');
      expect(profile.occupation, isEmpty);
      expect(profile.smoking, isEmpty);
      expect(profile.drinking, isEmpty);
      expect(profile.heightFormatted, isEmpty);
    });
  });
}
