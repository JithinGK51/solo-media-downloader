import 'package:flutter/material.dart';
import 'legal_scaffold.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'PRIVACY POLICY',
      subtitle: 'DATA PROTECTION STATEMENT',
      themeColor: Color(0xFF00E5FF),
      icon: Icons.privacy_tip_rounded,
      lastUpdated: 'Last Updated: July 3, 2026',
      sections: [
        LegalSection(
          title: '1. Overview',
          content:
              'Shadow Monarch Media Hub ("the App") is designed with your privacy in mind. This Privacy Policy explains how we collect, use, and protect your information.\n\nKey principle: The App operates almost entirely offline. Your media content is processed locally on your device and never sent to our servers.',
        ),
        LegalSection(
          title: '2. Information We Do NOT Collect',
          content:
              'We do not collect:\n\n• Personal identification information (name, email, phone)\n• Media content you download or play\n• URLs you paste for downloading\n• Your browsing history or search queries\n• Location data\n• Contact list or device identifiers\n• Financial or payment information',
        ),
        LegalSection(
          title: '3. Information Stored Locally',
          content:
              'The following data is stored exclusively on your device:\n\n• Backend server URL you configure\n• Favorite task IDs (stored in app preferences)\n• Custom renamed titles for media items\n• App settings and preferences\n\nThis data never leaves your device and is not accessible to us.',
        ),
        LegalSection(
          title: '4. Network Communications',
          content:
              'The App communicates only with:\n\n• The backend server you configure (default: local device at 10.0.2.2:8000) — for download task management\n• Third-party media platforms (YouTube, Instagram, TikTok, Facebook) — only to extract publicly available metadata and download content you request\n\nAll network communication occurs directly between your device and the services you use.',
        ),
        LegalSection(
          title: '5. Third-Party Services',
          content:
              'When you download content, your device may connect to:\n\n• YouTube (Google LLC)\n• Instagram (Meta Platforms Inc.)\n• TikTok (ByteDance Ltd.)\n• Facebook (Meta Platforms Inc.)\n\nThese services have their own privacy policies. We are not responsible for their data practices. Your use of content from these platforms is subject to their terms.',
        ),
        LegalSection(
          title: '6. File Storage',
          content:
              'Downloaded media files are temporarily stored in your device\'s system temp directory. These files:\n\n• Are deleted from the backend after you stream them\n• May be cleared by the OS automatically\n• Are never uploaded to any remote server by us\n• Remain your responsibility to manage',
        ),
        LegalSection(
          title: '7. Children\'s Privacy',
          content:
              'The App is not intended for children under 13 years of age. We do not knowingly collect any personal information from children under 13. If you believe a child has provided personal information, please contact us immediately.',
        ),
        LegalSection(
          title: '8. Data Security',
          content:
              'Since we do not collect personal data, there is minimal data security risk. However, we recommend:\n\n• Using the App on trusted networks only\n• Not exposing the backend server to public networks\n• Regularly deleting downloaded content you no longer need',
        ),
        LegalSection(
          title: '9. Your Rights',
          content:
              'Since all data is stored locally on your device, you have full control:\n\n• Clear app data through Android Settings > Apps to remove all locally stored preferences\n• Uninstall the App at any time\n• No account deletion request is needed as we hold no account data',
        ),
        LegalSection(
          title: '10. Contact',
          content:
              'If you have questions about this Privacy Policy, you may contact us through the official app support channel. We are committed to addressing your privacy concerns promptly.',
        ),
      ],
    );
  }
}
