/// Runtime mode for [production_system_online].
///
/// This repository is online-only: production and inventory data flows through
/// Supabase RPCs and table queries with no Drift read/write path.
final class AppRuntimeMode {
  const AppRuntimeMode._();

  static const bool onlineOnly = true;
}
