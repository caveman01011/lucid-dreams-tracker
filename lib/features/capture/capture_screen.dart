import 'package:material_ui/material_ui.dart';

enum CaptureMode { voice, text }

/// Capture route (spec §4.1). Filled in by M1 (text) and M2 (voice).
class CaptureScreen extends StatelessWidget {
  const CaptureScreen({
    super.key,
    required this.mode,
    this.autostart = false,
    this.dreamId,
  });

  final CaptureMode mode;
  final bool autostart;
  final String? dreamId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(mode == CaptureMode.voice ? 'Record dream' : 'Write dream'),
      ),
      body: const Center(child: Text('Capture arrives in the next phase.')),
    );
  }
}
