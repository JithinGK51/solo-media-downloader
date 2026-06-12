// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

class OpenSourceScreen extends StatelessWidget {
  const OpenSourceScreen({super.key});

  static const _licenses = [
    _OSSLicense(
      name: 'Flutter',
      version: '3.x',
      license: 'BSD 3-Clause',
      author: 'Google LLC',
      url: 'https://flutter.dev',
      description:
          'Google\'s UI toolkit for building natively compiled applications for mobile, web, and desktop from a single codebase.',
    ),
    _OSSLicense(
      name: 'yt-dlp',
      version: '2024.x',
      license: 'Unlicense',
      author: 'yt-dlp contributors',
      url: 'https://github.com/yt-dlp/yt-dlp',
      description:
          'A youtube-dl fork with additional features and fixes. Used for media metadata extraction and downloading.',
    ),
    _OSSLicense(
      name: 'FastAPI',
      version: '0.110+',
      license: 'MIT',
      author: 'Sebastián Ramírez (tiangolo)',
      url: 'https://fastapi.tiangolo.com',
      description:
          'A modern, fast web framework for building APIs with Python based on standard Python type hints.',
    ),
    _OSSLicense(
      name: 'FFmpeg',
      version: 'latest',
      license: 'LGPL v2.1 / GPL v2',
      author: 'FFmpeg Team',
      url: 'https://ffmpeg.org',
      description:
          'A complete, cross-platform solution to record, convert and stream audio and video. Used for media conversion and audio extraction.',
    ),
    _OSSLicense(
      name: 'just_audio',
      version: '0.9.38',
      license: 'Apache 2.0',
      author: 'Ryan Heise',
      url: 'https://pub.dev/packages/just_audio',
      description:
          'A feature-rich audio player for Flutter, supporting various audio formats and platforms.',
    ),
    _OSSLicense(
      name: 'just_audio_background',
      version: '0.0.1-beta.17',
      license: 'Apache 2.0',
      author: 'Ryan Heise',
      url: 'https://pub.dev/packages/just_audio_background',
      description:
          'Background audio and media notification support for just_audio.',
    ),
    _OSSLicense(
      name: 'video_player',
      version: '2.8.6',
      license: 'BSD 3-Clause',
      author: 'Flutter Team',
      url: 'https://pub.dev/packages/video_player',
      description:
          'Flutter plugin for displaying inline video with other Flutter widgets.',
    ),
    _OSSLicense(
      name: 'flutter_riverpod',
      version: '2.5.1',
      license: 'MIT',
      author: 'Remi Rousselet',
      url: 'https://riverpod.dev',
      description:
          'A reactive caching and data-binding framework for Flutter.',
    ),
    _OSSLicense(
      name: 'flutter_animate',
      version: '4.5.2',
      license: 'MIT',
      author: 'GSkinner',
      url: 'https://pub.dev/packages/flutter_animate',
      description:
          'A powerful, easy-to-use Flutter animation library that makes adding beautiful animations trivial.',
    ),
    _OSSLicense(
      name: 'google_fonts',
      version: '6.2.1',
      license: 'Apache 2.0',
      author: 'material-foundation',
      url: 'https://pub.dev/packages/google_fonts',
      description:
          'A Flutter package to use fonts from fonts.google.com. Uses the Outfit typeface in this App.',
    ),
    _OSSLicense(
      name: 'shared_preferences',
      version: '2.2.3',
      license: 'BSD 3-Clause',
      author: 'Flutter Team',
      url: 'https://pub.dev/packages/shared_preferences',
      description:
          'Flutter plugin for reading and writing simple key-value pairs. Used for local favorites and settings.',
    ),
    _OSSLicense(
      name: 'share_plus',
      version: '7.2.1',
      license: 'BSD 3-Clause',
      author: 'FlutterCommunity',
      url: 'https://pub.dev/packages/share_plus',
      description:
          'Flutter plugin for sharing content via the platform share dialog.',
    ),
    _OSSLicense(
      name: 'Pydantic',
      version: '2.6.4+',
      license: 'MIT',
      author: 'Samuel Colvin',
      url: 'https://docs.pydantic.dev',
      description:
          'Data validation library for Python. Used for API request/response schema validation.',
    ),
    _OSSLicense(
      name: 'Uvicorn',
      version: '0.28+',
      license: 'BSD 3-Clause',
      author: 'encode',
      url: 'https://www.uvicorn.org',
      description:
          'A lightning-fast ASGI server implementation, using uvloop and httptools.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    const themeColor = Color(0xFF6366F1);

    return Scaffold(
      backgroundColor: const Color(0xFF05050A),
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF05050A),
                    Color(0xFF090912),
                    Color(0xFF0D0D18),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 14),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: themeColor.withOpacity(0.5), width: 1.5),
                            color: const Color(0xFF05050A),
                            boxShadow: [
                              BoxShadow(
                                color: themeColor.withOpacity(0.2),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.arrow_back_rounded,
                              color: themeColor, size: 20),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'OPEN SOURCE LICENSES',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1.5,
                              ),
                            ),
                            Text(
                              'THIRD-PARTY ACKNOWLEDGEMENTS',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: themeColor.withOpacity(0.8),
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: themeColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: themeColor.withOpacity(0.3)),
                        ),
                        child: const Icon(Icons.code_rounded,
                            color: themeColor, size: 20),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 400.ms),

                // Subtitle banner
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: themeColor.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: themeColor.withOpacity(0.2)),
                  ),
                  child: Text(
                    'Shadow Monarch Media Hub is built upon the following open-source projects. We are grateful to all their contributors.',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.grey.shade400,
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ).animate().fadeIn(delay: 100.ms),

                const SizedBox(height: 16),

                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 4),
                    itemCount: _licenses.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _licenses[index]
                          .build()
                          .animate()
                          .fadeIn(
                              delay: Duration(milliseconds: 50 * index))
                          .slideY(begin: 0.08, end: 0);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OSSLicense {
  final String name;
  final String version;
  final String license;
  final String author;
  final String url;
  final String description;

  const _OSSLicense({
    required this.name,
    required this.version,
    required this.license,
    required this.author,
    required this.url,
    required this.description,
  });

  static const _licenseColors = {
    'MIT': Color(0xFF10B981),
    'Apache 2.0': Color(0xFF00E5FF),
    'BSD 3-Clause': Color(0xFF6366F1),
    'Unlicense': Color(0xFFF59E0B),
    'LGPL v2.1 / GPL v2': Color(0xFFEF4444),
  };

  Widget build() {
    final badgeColor = _licenseColors[license] ?? const Color(0xFF6366F1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1A1A2E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor.withOpacity(0.5)),
                ),
                child: Text(
                  license,
                  style: GoogleFonts.outfit(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                'v$version',
                style: GoogleFonts.outfit(
                    fontSize: 10,
                    color: Colors.grey,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              const Text('·',
                  style: TextStyle(color: Colors.grey, fontSize: 10)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  author,
                  style: GoogleFonts.outfit(
                      fontSize: 10, color: Colors.grey),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: Colors.grey.shade500,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
