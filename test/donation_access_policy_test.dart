import 'package:ecoscan_mobile/core/donation_access_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('somente uma identidade Google vinculada libera a doação', () {
    expect(
      DonationAccessPolicy.hasGoogleIdentity(
        appMetadata: const {'provider': 'google'},
        identityProviders: const [],
      ),
      isTrue,
    );
    expect(
      DonationAccessPolicy.hasGoogleIdentity(
        appMetadata: const {
          'provider': 'email',
          'providers': ['email', 'google'],
        },
        identityProviders: const ['email'],
      ),
      isTrue,
    );
    expect(
      DonationAccessPolicy.hasGoogleIdentity(
        appMetadata: const {'provider': 'email'},
        identityProviders: const ['google'],
      ),
      isTrue,
    );
  });

  test('visitante e login somente por e-mail não liberam a doação', () {
    expect(
      DonationAccessPolicy.hasGoogleIdentity(
        appMetadata: const {},
        identityProviders: const [],
      ),
      isFalse,
    );
    expect(
      DonationAccessPolicy.hasGoogleIdentity(
        appMetadata: const {
          'provider': 'email',
          'providers': ['email'],
        },
        identityProviders: const ['email'],
      ),
      isFalse,
    );
  });
}
