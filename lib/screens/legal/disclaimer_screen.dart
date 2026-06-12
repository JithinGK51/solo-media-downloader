import 'package:flutter/material.dart';
import 'legal_scaffold.dart';

class DisclaimerScreen extends StatelessWidget {
  const DisclaimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'LEGAL DISCLAIMER',
      subtitle: 'LIMITATIONS OF LIABILITY',
      themeColor: Colors.grey,
      icon: Icons.info_outline_rounded,
      lastUpdated: 'Last Updated: July 3, 2026',
      sections: [
        LegalSection(
          title: '1. No Warranty',
          content:
              'Shadow Monarch Media Hub is provided "AS IS" and "AS AVAILABLE" without warranty of any kind, express or implied. The Developer expressly disclaims all warranties including, but not limited to, implied warranties of merchantability, fitness for a particular purpose, accuracy, and non-infringement.',
        ),
        LegalSection(
          title: '2. Copyright Responsibility',
          content:
              'THE DEVELOPER EXPRESSLY DISCLAIMS ANY LIABILITY for copyright infringement committed by users of this App. You are solely and entirely responsible for ensuring you have the legal right to download any content.\n\nDownloading copyrighted material without authorization from the rights holder is illegal in most jurisdictions. The existence of this tool does not grant you any rights to download any content.',
        ),
        LegalSection(
          title: '3. Limitation of Liability',
          content:
              'To the maximum extent permitted by applicable law, the Developer shall not be liable for:\n\n• Any indirect, incidental, special, consequential, or punitive damages\n• Loss of data, profits, revenue, or business\n• Legal consequences of your use of the App\n• Third-party claims arising from your use\n• Service interruptions or App unavailability\n• Accuracy of downloaded content metadata',
        ),
        LegalSection(
          title: '4. Third-Party Platform Terms',
          content:
              'Use of this App to download content from platforms like YouTube, Instagram, TikTok, and Facebook may violate those platforms\' Terms of Service. The Developer makes no representation that use of this App is compliant with any third-party terms.\n\nYou are responsible for reviewing and complying with the terms of any platform from which you download content.',
        ),
        LegalSection(
          title: '5. Jurisdictional Variations',
          content:
              'Laws regarding content downloading vary by country and jurisdiction. What is permissible in one jurisdiction may be illegal in another. You are solely responsible for ensuring your use of this App complies with the laws of your jurisdiction.',
        ),
        LegalSection(
          title: '6. Software Defects',
          content:
              'The Developer does not warrant that the App is free from software defects, bugs, or errors. The App may at times be unavailable due to maintenance, updates, or technical issues. The Developer shall not be liable for any loss arising from App unavailability.',
        ),
        LegalSection(
          title: '7. Indemnification',
          content:
              'You agree to indemnify, defend, and hold harmless the Developer and its affiliates from and against any claims, liabilities, damages, losses, costs, expenses, or fees (including reasonable attorneys\' fees) arising from:\n\n• Your use of the App in violation of these Terms\n• Your violation of any third-party rights\n• Your violation of any applicable laws',
        ),
        LegalSection(
          title: '8. Severability',
          content:
              'If any provision of this Disclaimer is found to be invalid or unenforceable, the remaining provisions shall remain in full force and effect. The invalid provision will be modified to the minimum extent necessary to make it enforceable.',
        ),
      ],
    );
  }
}
