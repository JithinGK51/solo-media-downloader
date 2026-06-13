To monetize the application effectively without annoying the user, we can integrate Google AdMob or AppLovin MAX with Flutter.

Here are the best ad types and placements tailored specifically to the layout of this application:

1. Ad Types to Use
Native Advanced Ads (Highly Recommended): These ads don't look like standard ads. They can be custom-styled to match the app's cyberpunk theme (dark backgrounds, neon borders, and custom fonts), making them blend in seamlessly with your existing cards.
Rewarded Video Ads (Most Profitable): The user chooses to watch a 15–30 second video in exchange for a benefit (e.g., faster download speeds or queue slots). Advertisers pay the highest rate for these because of high completion rates.
Banner Ads: Standard rectangular ads anchored at the bottom of the screen.
Interstitial Ads: Full-screen ads that should only be shown at natural transition points (e.g., after backing out of the media player).
2. Strategic placements (Non-Disruptive)
A. Native Ads Inside the Vault & Favorites Lists
Location: Every 5th or 6th tile in the scrollable lists in the Vault Screen (media_vault_screen.dart) and Favorites Screen (favorites_screen.dart).
How it works: Instead of showing a list item, you insert a NativeAdWidget styled exactly like your CyberBevelPainter cards.
Why it's good: It flows naturally with the user's scroll behavior. It does not interrupt them with popups, but gets high visibility (high click-through rates).
B. Rewarded Ads for "Boosted" Downloads
Location: Triggered when a user clicks the "Download" button on the Dashboard Screen.
How it works: Give users a choice:
Free Download: Normal speed.
Fast/Turbo Download: Watch a short video ad to download at maximum speed or download high-resolution videos (like 1080p+).
Why it's good: Users are highly motivated to watch the ad to get their files quickly, giving you a very high eCPM (revenue per 1000 views) while remaining completely optional.
C. Interstitial Ads on Media Exit
Location: When a user clicks the back button to exit the Player Screen (player_screen.dart) to go back to the Vault list.
How it works: An interstitial ad loads in the background and plays only when they exit the player.
Why it's good: This is a natural break point. The user has finished listening or watching, so they are not interrupted mid-activity.
IMPORTANT

To prevent user frustration, set an Ad Frequency Cap (e.g., show an interstitial ad maximum once every 10–15 minutes).

D. Bottom Banner Ad on the Dashboard
Location: A small banner ad anchored at the very bottom of the Dashboard Screen (below the download inputs).
Why it's good: It stays out of the way of the primary inputs and list actions, keeping the layout clean while earning passive views.

# AdMob Monetization Implementation Plan

This document outlines the package requirements, platform configurations, and implementation code snippets to integrate Google AdMob ads into the application at a later stage.

---

## 1. Prerequisites & Dependencies

To use AdMob in Flutter, we will use the official Google Mobile Ads SDK:

Add this to `pubspec.yaml` under dependencies:
```yaml
dependencies:
  flutter:
    sdk: flutter
  google_mobile_ads: ^5.1.0 # Or latest version
```

---

## 2. Platform Setup

### Android Setup
Update `android/app/src/main/AndroidManifest.xml` to include your AdMob App ID inside the `<application>` tag:

```xml
<manifest>
    <application>
        <!-- Sample AdMob App ID (Replace with real App ID from Google AdMob Console) -->
        <meta-data
            android:name="com.google.android.gms.ads.APPLICATION_ID"
            android:value="ca-app-pub-3940256099942544~3347511713"/>
    </application>
</manifest>
```

### iOS Setup
Update `ios/Runner/Info.plist` to include the AdMob App ID:

```xml
<key>GADApplicationIdentifier</key>
<string>ca-app-pub-3940256099942544~1458002511</string>
```

---

## 3. Initialization

Before loading any ads, initialize the SDK inside `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize the Mobile Ads SDK
  await MobileAds.instance.initialize();
  
  runApp(const MyApp());
}
```

---

## 4. Proposed Ad Placements & Templates

### Placement A: Native Ads in Media Vault Scroll Lists
Native ads blend directly into the cyberpunk theme. We will create a `CyberNativeAdWidget` that matches the background color and neon borders.

#### Helper Widget:
```dart
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class CyberNativeAdWidget extends StatefulWidget {
  const CyberNativeAdWidget({super.key});

  @override
  State<CyberNativeAdWidget> createState() => _CyberNativeAdWidgetState();
}

class _CyberNativeAdWidgetState extends State<CyberNativeAdWidget> {
  NativeAd? _nativeAd;
  bool _isLoaded = false;

  // Test Ad Unit ID for Android Native Ads
  final String _adUnitId = 'ca-app-pub-3940256099942544/2247696110';

  @override
  void initState() {
    super.initState();
    _loadAd();
  }

  void _loadAd() {
    _nativeAd = NativeAd(
      adUnitId: _adUnitId,
      factoryId: 'adFactoryCyberpunk', // Requires Android native registration
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          setState(() {
            _isLoaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          debugPrint('Ad failed to load: $error');
        },
      ),
      request: const AdRequest(),
    )..load();
  }

  @override
  void dispose() {
    _nativeAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded || _nativeAd == null) {
      return const SizedBox.shrink();
    }
    return Container(
      height: 90,
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF090912),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.35), width: 1.5),
      ),
      child: AdWidget(ad: _nativeAd!),
    );
  }
}
```

---

### Placement B: Rewarded Video Ads for "High Speed" Downloads
This yields the highest revenue. Users choose to watch an ad to remove download bandwidth limits or download higher resolution content.

#### Implementation helper:
```dart
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class RewardedAdManager {
  // Test Ad Unit ID for Android Rewarded Ads
  static const String adUnitId = 'ca-app-pub-3940256099942544/5224354917';
  
  RewardedAd? _rewardedAd;

  void loadRewardedAd(VoidCallback onLoaded) {
    RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          onLoaded();
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          debugPrint('Rewarded ad failed to load: $error');
        },
      ),
    );
  }

  void showRewardedAd({
    required VoidCallback onRewardEarned,
    required VoidCallback onDismissed,
  }) {
    if (_rewardedAd == null) {
      // Fallback if ad failed to load
      onRewardEarned();
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        onDismissed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        onDismissed();
      },
    );

    _rewardedAd!.show(
      onUserEarnedReward: (ad, reward) {
        onRewardEarned();
      },
    );
  }
}
```

---

### Placement C: Interstitial Ads when Exiting Media Player
Shown when the user has finished watching or listening and hits "back" to return to the Vault lists.

#### Implementation helper:
```dart
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class InterstitialAdManager {
  // Test Ad Unit ID for Android Interstitial Ads
  static const String adUnitId = 'ca-app-pub-3940256099942544/1033173712';
  
  InterstitialAd? _interstitialAd;
  bool _isReady = false;

  void loadAd() {
    InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      interstitialLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isReady = true;
        },
        onAdFailedToLoad: (error) {
          _isReady = false;
          debugPrint('Interstitial ad failed to load: $error');
        },
      ),
    );
  }

  void showAd(VoidCallback onFinished) {
    if (!_isReady || _interstitialAd == null) {
      onFinished();
      return;
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        onFinished();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        onFinished();
      },
    );

    _interstitialAd!.show();
    _isReady = false;
    _interstitialAd = null;
  }
}
```
