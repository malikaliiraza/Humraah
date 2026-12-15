/// Non-web fallback: native builds sign in with the platform
/// provider flow, never the web popup/redirect choice.
bool googleSignInPrefersRedirect() => false;
