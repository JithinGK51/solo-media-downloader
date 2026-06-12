import 'package:flutter/material.dart';
import 'legal_scaffold.dart';

class DataPolicyScreen extends StatelessWidget {
  const DataPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'DATA USAGE POLICY',
      subtitle: 'LOCAL STORAGE & DATA PRACTICES',
      themeColor: Color(0xFFF59E0B),
      icon: Icons.storage_rounded,
      lastUpdated: 'Last Updated: July 3, 2026',
      sections: [
        LegalSection(
          title: '1. Data Minimization Principle',
          content:
              'Shadow Monarch Media Hub follows a strict data minimization policy. We only store data that is absolutely necessary for the App to function. No analytics, telemetry, or usage tracking is implemented.',
        ),
        LegalSection(
          title: '2. Local App Preferences',
          content:
              'The following minimal data is stored locally using Android SharedPreferences:\n\n• Backend server URL (default: http://10.0.2.2:8000)\n• List of favorite task IDs\n• Custom user-defined media titles\n• Download quality preferences\n\nAll preferences are stored on your device only and are erased when you clear the app data or uninstall.',
        ),
        LegalSection(
          title: '3. Temporary Download Storage',
          content:
              'Downloaded media files are stored in temporary directories:\n\n• Video: system temp/purplehole_video/\n• Audio: system temp/purplehole_audio/\n• Thumbnails: system temp/purplehole_thumbnails/\n\nThese directories are in the OS temp folder and may be automatically cleared by the system. Files are also deleted automatically after being streamed to your device once.',
        ),
        LegalSection(
          title: '4. Backend Data (Self-Hosted)',
          content:
              'The backend server (Python/FastAPI) runs locally on your machine. Data managed by the backend:\n\n• Active download task queue (in-memory, lost on restart)\n• Downloads.json — list of active/queued tasks\n• Settings.json — backend configuration\n• Log files (backend.log, download.log, error.log)\n\nThis data resides entirely on the machine running the backend server, which you control.',
        ),
        LegalSection(
          title: '5. No Cloud Storage',
          content:
              'The App does not use any cloud storage service. There are no accounts, no remote databases, and no data synchronization to external servers operated by us.',
        ),
        LegalSection(
          title: '6. Cache & Log Files',
          content:
              'The backend may generate log files to assist with debugging. These logs contain:\n\n• Download progress and status messages\n• Error messages and stack traces\n• Timestamps of operations\n\nLogs do not contain personally identifiable information or the content of downloaded media.',
        ),
        LegalSection(
          title: '7. Data Retention',
          content:
              'Downloaded media files are ephemeral by design:\n\n• Backend files: deleted after being streamed once\n• App preferences: retained until app uninstall or data clear\n• Log files: retained until manually deleted\n• Task queue: cleared on backend server restart\n\nYou can clear all app data at any time via Android Settings.',
        ),
        LegalSection(
          title: '8. User Control',
          content:
              'You have full control over all data:\n\n• Delete individual downloads via the Media Vault screen\n• Clear all preferences by clearing app data in Android Settings\n• Delete backend log files by accessing the backend/logs/ directory\n• Stop the backend server at any time to halt all operations',
        ),
      ],
    );
  }
}
