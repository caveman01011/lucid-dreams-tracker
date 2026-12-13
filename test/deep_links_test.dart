import 'package:flutter_test/flutter_test.dart';
import 'package:lucidtracker/app/deep_links.dart';

void main() {
  test('maps widget and shortcut URIs to routes', () {
    expect(
      routeForDeepLink(Uri.parse('lucidtracker://capture/voice')),
      '/capture?mode=voice&autostart=1',
    );
    expect(
      routeForDeepLink(Uri.parse('lucidtracker://capture/text')),
      '/capture?mode=text',
    );
    expect(routeForDeepLink(Uri.parse('lucidtracker://journal')), '/journal');
    expect(
      routeForDeepLink(Uri.parse('lucidtracker://dream/abc')),
      '/dream/abc',
    );
  });

  test('ignores in-app locations and unknown schemes', () {
    expect(routeForDeepLink(Uri.parse('/journal')), isNull);
    expect(routeForDeepLink(Uri.parse('https://example.com/journal')), isNull);
  });
}
