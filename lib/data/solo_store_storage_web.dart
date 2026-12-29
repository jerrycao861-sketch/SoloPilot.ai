import 'package:web/web.dart' as web;

const _key = 'solopilot.store.v1';

String? readSoloStore() {
  try {
    return web.window.localStorage.getItem(_key);
  } catch (_) {
    return null;
  }
}

void writeSoloStore(String value) {
  try {
    web.window.localStorage.setItem(_key, value);
  } catch (_) {
    // Private mode / quota: the in-memory store still works for this tab.
  }
}

void clearSoloStore() {
  try {
    web.window.localStorage.removeItem(_key);
  } catch (_) {
    // ignore
  }
}
