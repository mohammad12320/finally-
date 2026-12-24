# Anjezli UI refresh — 2026-12

This pass improves the existing product without changing its Firebase collections, callable function names, authentication providers, request workflow, or service catalog.

## Flutter app
- Refined the shared Material 3 theme with consistent card surfaces, borders, and floating snackbars.
- Reworked the home screen hierarchy: stronger brand header, clearer greeting, location call-to-action, search clearing, category count, and more consistent category cards.
- Reworked sign-in presentation with a branded hero, clearer Google/phone paths, visible consent, and a blocking progress state.

## Admin web
- Updated the visual system to match the app's navy/teal identity.
- Improved responsive spacing, cards, form controls, navigation states, and mobile layout.
- No changes to admin authorization checks or callable function behavior.

## Security hygiene
- Removed the debug keystore from the public admin directory.
- Removed a duplicate workflow from the public admin directory and an irrelevant nested workflow folder.
- Kept the existing CI workflow at the repository root.

## Verification limits
- Source/archive integrity can be checked locally.
- Flutter/Dart SDK is not installed in this environment, so `flutter analyze`, widget tests, and APK compilation were not run.
- Firebase still uses placeholder configuration and must be connected to the owner's existing Firebase project before runtime testing.


## Premium Teal direction — implementation pass
- Made teal the primary action color in both light and dark Material 3 schemes; retained deep navy as the brand contrast color.
- Standardized chip, outlined/text button, progress, snackbar, card, input, and navigation treatments through the shared theme.
- Kept system-driven light/dark switching (`ThemeMode.system`) and Cairo typography.
- Polished the persistent bottom navigation while preserving its destinations, provider-only inbox visibility, unread count stream, and IndexedStack state retention.
- Aligned the request provider-summary tile with the teal theme instead of a hard-coded blue accent.
- No Firebase collections, security rules, callable functions, authentication providers, or request workflows were changed in this pass.

## Brand palette refinement — Premium Teal + Mint + Violet
- Primary identity: deep teal `#087F80` (light) / bright teal `#55CDB8` (dark).
- Supporting success/progress accent: mint `#72D6B2`.
- Premium/featured accent: violet `#7652B8` (light) / `#B69AE8` (dark), exposed as Material `tertiary` so screens can use it consistently.
- Updated the admin web palette to match the Flutter app, including a restrained violet accent and mint brand marker.
- Tuned dark surfaces toward a deep green-blue instead of generic navy-blue.
- Notification semantics remain distinct: success uses green/mint, ordinary updates use teal, attention uses amber, and failures use red. The native push-notification appearance is controlled by Android/iOS and FCM payload/platform configuration; this UI pass does not claim to recolor system notifications.
- No Firebase data model, rules, authentication, callable functions, subscription logic, or request flow was changed.

## Admin usability follow-up — December 2026
- Account moderation list now paginates in batches of 100 using Firestore document-ID ordering, with a load-more control and refresh reset.
- Search and status filters apply to the accounts loaded so far; load more to expand the searchable set.
- No account schema, callable contract, or moderation authorization was changed.
