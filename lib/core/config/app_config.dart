/// Feature switches for the free (Firebase Spark) setup.
///
/// All three are OFF by default so the app works with no paid plan. Turn a
/// switch on only after enabling the paid Firebase service it needs:
///   PHONE_LOGIN     -> Phone sign-in (SMS)          needs the Blaze plan
///   STORAGE_UPLOADS -> ID/receipt photo uploads     needs Blaze (Cloud Storage)
///   CLOUD_FUNCTIONS -> in-app subscription screen   needs Blaze (Functions)
/// In GitHub: Settings > Secrets and variables > Actions > Variables, add
/// PHONE_LOGIN / STORAGE_UPLOADS / CLOUD_FUNCTIONS = true.
class AppConfig {
  AppConfig._();

  static const bool phoneLogin = bool.fromEnvironment('PHONE_LOGIN');
  static const bool storageUploads = bool.fromEnvironment('STORAGE_UPLOADS');
  static const bool cloudFunctions = bool.fromEnvironment('CLOUD_FUNCTIONS');
}
