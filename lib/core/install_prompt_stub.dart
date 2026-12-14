/// Non-web fallback: there is no browser install prompt to trigger,
/// and a native build is already "installed", so the Install app
/// button stays hidden there.
bool installPromptAvailable() => false;

bool isRunningInstalled() => true;

Future<bool> promptInstall() async => false;
