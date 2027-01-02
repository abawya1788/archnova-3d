import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

/// Opens external URLs (Stripe Checkout, customer portal).
///
/// Wrapped in an interface so widget tests can assert that a URL was opened
/// without touching platform channels.
abstract interface class UrlOpener {
  Future<bool> open(Uri url);
}

/// Production implementation backed by `url_launcher`.
class SystemUrlOpener implements UrlOpener {
  const SystemUrlOpener();

  @override
  Future<bool> open(Uri url) {
    // A same-tab navigation on the web keeps the Stripe return URL working and
    // avoids popup blockers; native builds hand off to the system browser.
    return launchUrl(
      url,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: kIsWeb ? '_self' : null,
    );
  }
}
