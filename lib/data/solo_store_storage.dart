/// Storage for the single P0 demo store. Web uses localStorage; other
/// platforms keep an in-memory copy (the native app has no demo store UI).
library;

export 'solo_store_storage_native.dart'
    if (dart.library.js_interop) 'solo_store_storage_web.dart';
