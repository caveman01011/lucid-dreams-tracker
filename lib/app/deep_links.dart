/// Maps widget, notification and app-shortcut URIs to routes (blueprint §7.2).
///
/// | URI                           | Route                              |
/// |-------------------------------|------------------------------------|
/// | lucidtracker://capture/voice  | /capture?mode=voice&autostart=1    |
/// | lucidtracker://capture/text   | /capture?mode=text                 |
/// | lucidtracker://journal        | /journal                           |
/// | lucidtracker://dream/{id}     | /dream/{id}                        |
/// | lucidtracker://reality-check  | /reality-check                     |
library;

const deepLinkScheme = 'lucidtracker';

/// Returns the in-app location for [uri], or null if it isn't one of ours.
String? routeForDeepLink(Uri uri) {
  if (uri.scheme != deepLinkScheme) return null;
  final segments = [
    if (uri.host.isNotEmpty) uri.host,
    ...uri.pathSegments.where((s) => s.isNotEmpty),
  ];
  return switch (segments) {
    ['capture', 'voice'] => '/capture?mode=voice&autostart=1',
    ['capture', 'text'] => '/capture?mode=text',
    ['capture'] => '/capture?mode=text',
    ['journal'] => '/journal',
    ['dream', final id] => '/dream/$id',
    ['reality-check'] => '/reality-check',
    _ => '/journal',
  };
}
