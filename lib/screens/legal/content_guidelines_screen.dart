import 'package:flutter/material.dart';
import 'legal_scaffold.dart';

class ContentGuidelinesScreen extends StatelessWidget {
  const ContentGuidelinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'CONTENT GUIDELINES',
      subtitle: 'ACCEPTABLE USE & SAFETY RULES',
      themeColor: Color(0xFF10B981),
      icon: Icons.rule_rounded,
      lastUpdated: 'Last Updated: July 3, 2026',
      sections: [
        LegalSection(
          title: '1. Purpose',
          content:
              'These Content Guidelines define the acceptable use of Shadow Monarch Media Hub. They exist to promote responsible, legal, and ethical use of the App while protecting users, content creators, and the broader community.',
        ),
        LegalSection(
          title: '2. Permitted Content',
          content:
              'You may use the App to download:\n\n• Creative Commons licensed content\n• Public domain media\n• Content you have created yourself\n• Content for which you have explicit written permission from the rights holder\n• Educational content where your jurisdiction provides a fair use/dealing exception\n• Content explicitly marked as freely downloadable by the creator',
        ),
        LegalSection(
          title: '3. Prohibited Content',
          content:
              'You must NOT use the App to download:\n\n• Copyrighted content without authorization\n• Content depicting child exploitation or abuse (CSAM)\n• Content that incites violence, hatred, or discrimination\n• Private or confidential content without authorization\n• Content that violates another person\'s privacy\n• Malware, harmful software, or phishing content\n• Content that infringes trademarks or patents',
        ),
        LegalSection(
          title: '4. Responsible Downloading',
          content:
              'Best practices for safe and responsible use:\n\n• Always verify you have the right to download before proceeding\n• Use the App only on content from platforms you have accounts with and terms agreed to\n• Do not download excessive amounts of content that may harm platform infrastructure\n• Delete content you no longer need\n• Do not share downloaded content with others without rights holder permission',
        ),
        LegalSection(
          title: '5. Safe Usage Practices',
          content:
              'To keep your device secure:\n\n• Only configure the backend server to your own trusted device\n• Do not expose the backend API (port 8000) to public networks or the internet\n• Use the App on secure Wi-Fi networks\n• Keep the App and backend dependencies updated\n• Do not share your backend server URL with untrusted parties',
        ),
        LegalSection(
          title: '6. Age Appropriateness',
          content:
              'You are responsible for ensuring any content you download is appropriate for your age and the ages of any individuals who may access your device.\n\nParents and guardians are responsible for supervising minors\' use of this App.',
        ),
        LegalSection(
          title: '7. Reporting Violations',
          content:
              'If you discover that the App is being used in violation of these guidelines, or if you believe a feature of the App enables or encourages illegal activity, please report it immediately through the official support channel.\n\nWe take all reports seriously and will investigate promptly.',
        ),
        LegalSection(
          title: '8. Enforcement',
          content:
              'Violations of these Content Guidelines may result in:\n\n• Immediate termination of your license to use the App\n• Reporting to relevant authorities if illegal activity is detected\n• Civil or criminal liability as provided by applicable law\n\nThe Developer reserves the right to update these guidelines at any time.',
        ),
      ],
    );
  }
}
