class GifUtils {
  /// Normalizes GIF URLs to enforce HTTPS, repair Giphy web links,
  /// and convert web page URLs to direct image CDN links.
  static String normalizeGifUrl(String rawUrl) {
    if (rawUrl.isEmpty) return rawUrl;
    var url = rawUrl.trim();

    // Enforce HTTPS over unencrypted HTTP
    if (url.startsWith('http://')) {
      url = url.replaceFirst('http://', 'https://');
    }

    // Giphy web page link parsing (e.g. https://giphy.com/gifs/funny-cat-3o7TKSjRrfIPjeiVyM)
    final giphyWebRegex = RegExp(
      r'giphy\.com/(?:gifs|clips)/(?:[^/]+-)?([a-zA-Z0-9]+)',
      caseSensitive: false,
    );
    final match = giphyWebRegex.firstMatch(url);
    if (match != null && match.groupCount >= 1) {
      final gifId = match.group(1);
      if (gifId != null &&
          gifId.isNotEmpty &&
          !url.contains('media.giphy.com') &&
          !url.contains('i.giphy.com')) {
        return 'https://i.giphy.com/media/$gifId/giphy.gif';
      }
    }

    // Tenor web page link parsing (e.g. https://tenor.com/view/happy-dog-gif-12345)
    final tenorWebRegex = RegExp(
      r'tenor\.com/view/(?:[^/]+-)?([0-9]+)',
      caseSensitive: false,
    );
    final tenorMatch = tenorWebRegex.firstMatch(url);
    if (tenorMatch != null && tenorMatch.groupCount >= 1) {
      final tenorId = tenorMatch.group(1);
      if (tenorId != null && tenorId.isNotEmpty && !url.endsWith('.gif')) {
        return 'https://media.tenor.com/images/$tenorId/raw.gif';
      }
    }

    return url;
  }
}
