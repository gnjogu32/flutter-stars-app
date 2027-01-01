import 'package:flutter_test/flutter_test.dart';
import 'package:starpage/services/video_handover_manager.dart';

void main() {
  group('VideoHandoverManager.sanitizeUrl', () {
    test('preserves encoded Firebase Storage paths and query parameters', () {
      const url =
          'https://firebasestorage.googleapis.com/v0/b/example/o/'
          'posts%2Fvideos%2Ftest%20clip.mp4?alt=media&token=example%2Btoken';
      expect(VideoHandoverManager.sanitizeUrl('  $url  '), url);
      expect(Uri.parse(VideoHandoverManager.sanitizeUrl(url)).toString(), url);
    });

    test('preserves existing HTTPS URLs with encoded characters', () {
      const url = 'https://example.com/video%20name.mp4?signature=a%2Bb%3D';
      expect(VideoHandoverManager.sanitizeUrl(url), url);
    });

    test('retains the existing HTTP to HTTPS upgrade', () {
      expect(
        VideoHandoverManager.sanitizeUrl(' http://example.com/a%2Fb.mp4 '),
        'https://example.com/a%2Fb.mp4',
      );
    });
  });
}
