// Browser install-prompt access (PWA "Install app").
//
// On web this talks to the `beforeinstallprompt` capture in
// web/index.html; everywhere else it reports "already installed"
// so the Install app button never shows inside a native build.
export 'install_prompt_stub.dart'
    if (dart.library.js_interop) 'install_prompt_web.dart';
