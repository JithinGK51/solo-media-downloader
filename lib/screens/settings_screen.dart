// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dungen/screens/legal/terms_screen.dart';
import 'package:dungen/screens/legal/privacy_screen.dart';
import 'package:dungen/screens/legal/data_policy_screen.dart';
import 'package:dungen/screens/legal/disclaimer_screen.dart';
import 'package:dungen/screens/legal/content_guidelines_screen.dart';
import 'package:dungen/screens/legal/open_source_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;

  String _selectedAudioQuality = '320kbps';
  String _selectedVideoQuality = '1080p';

  static const _audioQualities = ['64kbps', '128kbps', '192kbps', '320kbps'];
  static const _videoQualities = ['360p', '480p', '720p', '1080p', '1440p', '4K'];

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }


  void _navigateTo(Widget screen) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, _) => screen,
        transitionsBuilder: (context, animation, _, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05050A),
      body: Stack(
        children: [
          // Background gradient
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
                _buildHeader(),
                const SizedBox(height: 8),

                // Scrollable content
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    children: [
                      _buildSectionHeader('⚙️  APP CONFIGURATION', const Color(0xFF00E5FF)),
                      const SizedBox(height: 12),
                      _buildQualityCard(),
                      const SizedBox(height: 24),

                      _buildSectionHeader('📜  LEGAL', const Color(0xFF8B3CFF)),
                      const SizedBox(height: 12),
                      _buildNavTile(
                        icon: Icons.gavel_rounded,
                        color: const Color(0xFF8B3CFF),
                        title: 'Terms & Conditions',
                        subtitle: 'Rules governing your use of this app',
                        onTap: () => _navigateTo(const TermsScreen()),
                      ),
                      const SizedBox(height: 10),
                      _buildNavTile(
                        icon: Icons.privacy_tip_rounded,
                        color: const Color(0xFF00E5FF),
                        title: 'Privacy Policy',
                        subtitle: 'How we handle your data',
                        onTap: () => _navigateTo(const PrivacyScreen()),
                      ),
                      const SizedBox(height: 10),
                      _buildNavTile(
                        icon: Icons.storage_rounded,
                        color: const Color(0xFFF59E0B),
                        title: 'Data Usage Policy',
                        subtitle: 'Local storage and data practices',
                        onTap: () => _navigateTo(const DataPolicyScreen()),
                      ),
                      const SizedBox(height: 10),
                      _buildNavTile(
                        icon: Icons.info_outline_rounded,
                        color: Colors.grey,
                        title: 'Legal Disclaimer',
                        subtitle: 'Limitations of liability',
                        onTap: () => _navigateTo(const DisclaimerScreen()),
                      ),
                      const SizedBox(height: 24),

                      _buildSectionHeader('🛡️  SAFETY & COMPLIANCE', const Color(0xFF10B981)),
                      const SizedBox(height: 12),
                      _buildNavTile(
                        icon: Icons.rule_rounded,
                        color: const Color(0xFF10B981),
                        title: 'Content Guidelines',
                        subtitle: 'Acceptable use and prohibited content',
                        onTap: () => _navigateTo(const ContentGuidelinesScreen()),
                      ),
                      const SizedBox(height: 10),
                      _buildNavTile(
                        icon: Icons.code_rounded,
                        color: const Color(0xFF6366F1),
                        title: 'Open Source Licenses',
                        subtitle: 'Third-party software acknowledgements',
                        onTap: () => _navigateTo(const OpenSourceScreen()),
                      ),
                      const SizedBox(height: 24),

                      _buildSectionHeader('ℹ️  ABOUT', const Color(0xFFF59E0B)),
                      const SizedBox(height: 12),
                      _buildAboutCard(),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                    color: const Color(0xFF8B3CFF).withOpacity(0.5), width: 1.5),
                color: const Color(0xFF05050A),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF8B3CFF).withOpacity(0.2),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: const Icon(Icons.arrow_back_rounded,
                  color: Color(0xFF8B3CFF), size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SETTINGS',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 2.0,
                  ),
                ),
                Text(
                  'SYSTEM CONFIGURATION & LEGAL',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF8B3CFF).withOpacity(0.8),
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
          // Gear icon decoration
          AnimatedBuilder(
            animation: _glowController,
            builder: (context, child) {
              return Icon(
                Icons.settings_rounded,
                color: Color.lerp(
                  const Color(0xFF8B3CFF).withOpacity(0.4),
                  const Color(0xFF00E5FF).withOpacity(0.7),
                  _glowController.value,
                ),
                size: 26,
              );
            },
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2, end: 0);
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(color: color.withOpacity(0.5), blurRadius: 6, spreadRadius: 1),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: color,
            letterSpacing: 2.0,
          ),
        ),
      ],
    );
  }


  Widget _buildQualityCard() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.high_quality_rounded,
                  color: Color(0xFF8B3CFF), size: 18),
              const SizedBox(width: 10),
              Text(
                'DEFAULT DOWNLOAD QUALITY',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Audio quality
          Text(
            'AUDIO QUALITY',
            style: GoogleFonts.outfit(
                fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _audioQualities.map((q) {
              final selected = q == _selectedAudioQuality;
              return GestureDetector(
                onTap: () => setState(() => _selectedAudioQuality = q),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF8B3CFF).withOpacity(0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF8B3CFF)
                          : const Color(0xFF1A1A2E),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    q,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: selected ? const Color(0xFF8B3CFF) : Colors.grey,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          const Divider(color: Color(0xFF1A1A2E), height: 1),
          const SizedBox(height: 20),

          // Video quality
          Text(
            'VIDEO QUALITY',
            style: GoogleFonts.outfit(
                fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _videoQualities.map((q) {
              final selected = q == _selectedVideoQuality;
              return GestureDetector(
                onTap: () => setState(() => _selectedVideoQuality = q),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF00E5FF).withOpacity(0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF00E5FF)
                          : const Color(0xFF1A1A2E),
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    q,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: selected ? const Color(0xFF00E5FF) : Colors.grey,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNavTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: _buildCard(
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withOpacity(0.3)),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.outfit(
                        fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: color.withOpacity(0.6),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutCard() {
    return _buildCard(
      child: Column(
        children: [
          // App Logo area
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF8B3CFF), Color(0xFF00E5FF)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B3CFF).withOpacity(0.4),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(Icons.download_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 14),
          Text(
            'SHADOW MONARCH MEDIA HUB',
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Version 1.0.0',
            style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFF1A1A2E)),
          const SizedBox(height: 12),
          _buildAboutRow(Icons.shield_outlined, const Color(0xFF10B981),
              'Build', 'Release · Android'),
          const SizedBox(height: 8),
          _buildAboutRow(Icons.code_rounded, const Color(0xFF6366F1),
              'Framework', 'Flutter · FastAPI'),
          const SizedBox(height: 8),
          _buildAboutRow(Icons.download_rounded, const Color(0xFF8B3CFF),
              'Engine', 'yt-dlp · FFmpeg'),
          const SizedBox(height: 8),
          _buildAboutRow(Icons.copyright_rounded, Colors.grey,
              'License', '© 2026 Shadow Monarch Studio'),
        ],
      ),
    );
  }

  Widget _buildAboutRow(
      IconData icon, Color color, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 10),
        Text(
          '$label: ',
          style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(fontSize: 12, color: Colors.white),
        ),
      ],
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1A1A2E), width: 1),
      ),
      child: child,
    );
  }
}
