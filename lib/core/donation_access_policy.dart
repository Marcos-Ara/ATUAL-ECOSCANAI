abstract final class DonationAccessPolicy {
  static bool hasGoogleIdentity({
    required Map<String, dynamic> appMetadata,
    required Iterable<String> identityProviders,
  }) {
    if (appMetadata['provider']?.toString().toLowerCase() == 'google') {
      return true;
    }
    final providers = appMetadata['providers'];
    if (providers is Iterable &&
        providers.any(
          (provider) => provider.toString().toLowerCase() == 'google',
        )) {
      return true;
    }
    return identityProviders.any(
      (provider) => provider.toLowerCase() == 'google',
    );
  }
}
