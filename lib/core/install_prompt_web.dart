import 'dart:js_interop';

/// Web bridge to the install-prompt capture in web/index.html.
/// Chrome fires `beforeinstallprompt` once; index.html stores the
/// deferred event and exposes these three functions on `window`.
@JS('humrahInstallAvailable')
external bool _installAvailable();

@JS('humrahIsStandalone')
external bool _isStandalone();

@JS('humrahPromptInstall')
external JSPromise<JSBoolean> _promptInstall();

bool installPromptAvailable() {
  try {
    return _installAvailable();
  } catch (_) {
    return false;
  }
}

bool isRunningInstalled() {
  try {
    return _isStandalone();
  } catch (_) {
    return false;
  }
}

/// Shows the browser's own install prompt. Returns true when the
/// user accepted, false when they dismissed it or no prompt exists.
Future<bool> promptInstall() async {
  try {
    final accepted = await _promptInstall().toDart;
    return accepted.toDart;
  } catch (_) {
    return false;
  }
}
