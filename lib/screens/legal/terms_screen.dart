import 'package:flutter/material.dart';
import 'legal_scaffold.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'TERMS & CONDITIONS',
      subtitle: 'BINDING USAGE AGREEMENT',
      themeColor: Color(0xFF8B3CFF),
      icon: Icons.gavel_rounded,
      lastUpdated: 'Last Updated: July 3, 2026',
      sections: [
        LegalSection(
          title: '1. Acceptance of Terms',
          content:
              'By downloading, installing, or using Shadow Monarch Media Hub ("the App"), you agree to be bound by these Terms and Conditions. If you do not agree to these terms, do not use the App.\n\nThese terms apply to all users of the App. The App is provided by Shadow Monarch Studio ("the Developer").',
        ),
        LegalSection(
          title: '2. License Grant',
          content:
              'The Developer grants you a limited, non-exclusive, non-transferable, revocable license to use the App strictly in accordance with these Terms.\n\nYou may not:\n• Copy, modify, or distribute the App source code\n• Reverse engineer or attempt to extract the source code\n• Use the App for any illegal purpose\n• Transfer the license to any other person',
        ),
        LegalSection(
          title: '3. Intended Use',
          content:
              'Shadow Monarch Media Hub is designed as a personal media management tool. You may only use it to download content:\n\n• That you have legal rights to download\n• That is in the public domain\n• For which the content creator has granted explicit permission\n• For personal, non-commercial use only\n\nCommercial use or redistribution of downloaded content is strictly prohibited.',
        ),
        LegalSection(
          title: '4. Copyright & Intellectual Property',
          content:
              'You are solely responsible for ensuring you have the right to download any content. The App does not grant you any intellectual property rights over downloaded content.\n\nThe Developer does not host, store, or transmit any third-party media content. All downloads are processed locally between your device and the original source.',
        ),
        LegalSection(
          title: '5. Prohibited Activities',
          content:
              'You agree not to use the App to:\n\n• Download copyrighted content without authorization\n• Circumvent digital rights management (DRM) systems\n• Download or distribute illegal, harmful, or offensive content\n• Engage in any activity that violates applicable laws\n• Use the App for commercial exploitation\n• Attempt to disrupt or damage the App or associated services',
        ),
        LegalSection(
          title: '6. Disclaimer of Warranties',
          content:
              'The App is provided "AS IS" without warranty of any kind. The Developer makes no warranties, express or implied, including but not limited to implied warranties of merchantability, fitness for a particular purpose, and non-infringement.\n\nThe Developer does not warrant that the App will be uninterrupted, error-free, or free of viruses.',
        ),
        LegalSection(
          title: '7. Limitation of Liability',
          content:
              'To the maximum extent permitted by applicable law, the Developer shall not be liable for any indirect, incidental, special, consequential, or punitive damages, including but not limited to loss of data, loss of revenue, or loss of business, arising from your use of the App.',
        ),
        LegalSection(
          title: '8. Termination',
          content:
              'The Developer reserves the right to terminate your license to use the App at any time if you violate these Terms. Upon termination, you must immediately stop using the App and delete all copies.',
        ),
        LegalSection(
          title: '9. Changes to Terms',
          content:
              'The Developer reserves the right to modify these Terms at any time. Continued use of the App after modifications constitutes your acceptance of the new Terms.',
        ),
        LegalSection(
          title: '10. Governing Law',
          content:
              'These Terms shall be governed by and construed in accordance with applicable laws. Any disputes arising from these Terms shall be resolved through appropriate legal channels.',
        ),
      ],
    );
  }
}
