import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/humrah_logo.dart';
import '../../core/page_container.dart';
import '../workspace/setup_wizard_screen.dart';
import 'verify_code_screen.dart';
import 'auth_service.dart';

/// First page: the ہمراہ logo, Continue with Google (real Firebase
/// popup, with a redirect fallback where popups cannot work), an
/// email and password form for every browser, and guest mode for the
/// university demo. Sign-in comes first, then role selection, then
/// the verification code. Guest mode always works.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _createMode = false;
  bool _obscurePassword = true;
  bool _emailBusy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  static bool _isValidEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

  String _errorText(AppLocalizations l10n, AuthResult result) {
    final message = switch (result.kind) {
      AuthErrorKind.cancelled => l10n.authErrorCancelled,
      AuthErrorKind.popupFailed => l10n.authErrorPopup,
      AuthErrorKind.unauthorizedDomain => l10n.authErrorUnauthorizedDomain,
      AuthErrorKind.invalidCredential => l10n.authErrorInvalidCredential,
      AuthErrorKind.userNotFound => l10n.authErrorUserNotFound,
      AuthErrorKind.emailInUse => l10n.authErrorEmailInUse,
      AuthErrorKind.accountExistsDifferent =>
        l10n.authErrorAccountExistsDifferent,
      AuthErrorKind.weakPassword => l10n.authErrorWeakPassword,
      AuthErrorKind.invalidEmail => l10n.authErrorInvalidEmail,
      AuthErrorKind.network => l10n.authErrorNetwork,
      AuthErrorKind.providerDisabled => l10n.authErrorProviderDisabled,
      AuthErrorKind.tooManyRequests => l10n.authErrorTooManyRequests,
      AuthErrorKind.userDisabled => l10n.authErrorUserDisabled,
      AuthErrorKind.notConfigured => l10n.authErrorNotConfigured,
      AuthErrorKind.unknown || null => l10n.authErrorUnknown,
    };
    // The raw code stays visible so a real failure can be reported
    // and fixed, instead of only a generic message.
    final code = result.code;
    return code == null || code.isEmpty ? message : '$message ($code)';
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _google() async {
    final l10n = AppLocalizations.of(context);
    final result = await context.read<AuthService>().signInWithGoogle();
    if (!mounted || result.ok) return;
    _showMessage(
        result.redirecting ? l10n.googleRedirecting : _errorText(l10n, result));
  }

  Future<void> _submitEmail() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final l10n = AppLocalizations.of(context);
    final auth = context.read<AuthService>();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    setState(() => _emailBusy = true);
    final result = _createMode
        ? await auth.createAccountWithEmail(email, password)
        : await auth.signInWithEmail(email, password);
    if (mounted) setState(() => _emailBusy = false);
    if (!mounted || result.ok) return;
    _showMessage(_errorText(l10n, result));
  }

  Future<void> _forgotPassword() async {
    final l10n = AppLocalizations.of(context);
    final email = _emailController.text.trim();
    if (!_isValidEmail(email)) {
      _showMessage(l10n.enterEmailForReset);
      return;
    }
    final result = await context.read<AuthService>().sendPasswordReset(email);
    if (!mounted) return;
    _showMessage(result.ok ? l10n.passwordResetSent : _errorText(l10n, result));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final languageService = context.watch<LanguageService>();
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: PageContainer(
                maxWidth: 560,
                alignment: Alignment.center,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: SegmentedButton<AppLanguage>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: AppLanguage.english,
                            label: Text('English'),
                          ),
                          ButtonSegment(
                            value: AppLanguage.urdu,
                            label: Text('اردو'),
                          ),
                        ],
                        selected: {languageService.language},
                        onSelectionChanged: auth.busy
                            ? null
                            : (s) => languageService.setLanguage(s.first),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Center(child: HumrahLogo(size: 112)),
                    const SizedBox(height: 12),
                    Text(
                      l10n.signInTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.signInBody,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      key: const Key('googleSignInButton'),
                      onPressed: auth.busy ? null : _google,
                      icon: const _GoogleMark(),
                      label: Text(l10n.continueWithGoogle),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppTheme.primaryTeal),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: auth.busy
                          ? null
                          : () => context.read<AuthService>().continueAsGuest(),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: Text(l10n.continueAsGuest),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.guestDemoNote,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            l10n.orSignInWithEmail,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: AutofillGroup(
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  key: const Key('emailField'),
                                  controller: _emailController,
                                  enabled: !auth.busy,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: InputDecoration(
                                    labelText: l10n.emailField,
                                    hintText: l10n.emailHint,
                                    prefixIcon: const Icon(Icons.mail_outline),
                                  ),
                                  validator: (value) =>
                                      _isValidEmail(value ?? '')
                                          ? null
                                          : l10n.invalidEmailMessage,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  key: const Key('passwordField'),
                                  controller: _passwordController,
                                  enabled: !auth.busy,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: [
                                    _createMode
                                        ? AutofillHints.newPassword
                                        : AutofillHints.password,
                                  ],
                                  onFieldSubmitted: (_) {
                                    if (!auth.busy) _submitEmail();
                                  },
                                  decoration: InputDecoration(
                                    labelText: l10n.passwordField,
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      key:
                                          const Key('passwordVisibilityToggle'),
                                      tooltip: _obscurePassword
                                          ? l10n.showPassword
                                          : l10n.hidePassword,
                                      onPressed: auth.busy
                                          ? null
                                          : () => setState(() =>
                                              _obscurePassword =
                                                  !_obscurePassword),
                                      icon: Icon(_obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined),
                                    ),
                                  ),
                                  validator: (value) =>
                                      (value ?? '').length >= 6
                                          ? null
                                          : l10n.passwordTooShort,
                                ),
                                if (!_createMode)
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: TextButton(
                                      key: const Key('forgotPasswordButton'),
                                      onPressed:
                                          auth.busy ? null : _forgotPassword,
                                      child: Text(l10n.forgotPassword),
                                    ),
                                  )
                                else
                                  const SizedBox(height: 12),
                                ElevatedButton(
                                  key: const Key('emailSubmitButton'),
                                  onPressed: auth.busy ? null : _submitEmail,
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(52),
                                  ),
                                  child: _emailBusy
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : Text(_createMode
                                          ? l10n.createAccountButton
                                          : l10n.signInButton),
                                ),
                                const SizedBox(height: 4),
                                TextButton(
                                  key: const Key('toggleAuthModeButton'),
                                  onPressed: auth.busy
                                      ? null
                                      : () => setState(() {
                                            _createMode = !_createMode;
                                          }),
                                  child: Text(_createMode
                                      ? l10n.haveAccountSignIn
                                      : l10n.noAccountCreate),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!auth.googleAvailable) ...[
                      const SizedBox(height: 16),
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.info_outline),
                          title: Text(
                            l10n.googleSetupNotice,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      l10n.versionLabel,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (constraints.maxWidth > 700) ...[
                      const SizedBox(height: 28),
                      const _HowStrip(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Google "G" drawn as four coloured arcs, no image asset needed.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(painter: _GoogleMarkPainter()),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const colors = [
      Color(0xFF4285F4),
      Color(0xFF34A853),
      Color(0xFFFBBC05),
      Color(0xFFEA4335),
    ];
    for (var i = 0; i < 4; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.18;
      canvas.drawArc(
          rect.deflate(size.width * 0.12), -0.4 + i * 1.57, 1.35, false, paint);
    }
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.52, size.height * 0.44, size.width * 0.46,
          size.height * 0.16),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Role selection after sign-in or guest entry.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final roles = <(UserRole, IconData, String, String)>[
      (UserRole.student, Icons.school, l10n.roleStudent, l10n.roleStudentBody),
      (
        UserRole.parent,
        Icons.family_restroom,
        l10n.roleParent,
        l10n.roleParentBody
      ),
      (
        UserRole.driver,
        Icons.directions_bus,
        l10n.roleDriver,
        l10n.roleDriverBody
      ),
      (
        UserRole.teacher,
        Icons.verified_user_outlined,
        l10n.roleTeacher,
        l10n.roleTeacherBody
      ),
      (
        UserRole.office,
        Icons.admin_panel_settings,
        l10n.roleOffice,
        l10n.roleOfficeBody
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: PageContainer(
                maxWidth: 640,
                alignment: Alignment.center,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                        child: HumrahLogo(size: 128, showTagline: false)),
                    const SizedBox(height: 24),
                    Text(
                      context.watch<AuthService>().isGuest
                          ? l10n.demoRoleTitle
                          : l10n.roleTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.watch<AuthService>().isGuest
                          ? l10n.demoRoleBody
                          : l10n.roleBody,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    for (final (role, icon, title, body) in roles) ...[
                      Card(
                        child: ListTile(
                          leading: Icon(icon),
                          title: Text(title),
                          subtitle: Text(body),
                          trailing: Icon(AppTheme.forwardChevron(context)),
                          onTap: () =>
                              context.read<AuthService>().chooseRole(role),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.key_outlined),
                        title: Text(l10n.haveVerificationCode),
                        subtitle: Text(l10n.haveVerificationCodeBody),
                        trailing: Icon(AppTheme.forwardChevron(context)),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const VerifyCodeScreen(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.domain_outlined),
                        title: Text(l10n.roleAdminSetup),
                        subtitle: Text(l10n.roleAdminSetupBody),
                        trailing: Icon(AppTheme.forwardChevron(context)),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SetupWizardScreen(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (constraints.maxWidth > 700) ...[
                      const SizedBox(height: 16),
                      const _HowStrip(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How Humrah works, in three short steps. Shown under the sign-in and
/// role cards on wide screens so the page is balanced, not half empty.
class _HowStrip extends StatelessWidget {
  const _HowStrip();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final steps = <(IconData, String)>[
      (Icons.route, l10n.howStep1),
      (Icons.my_location, l10n.howStep2),
      (Icons.qr_code_2, l10n.howStep3),
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    Icon(steps[i].$1, color: AppTheme.primaryTeal),
                    const SizedBox(height: 8),
                    Text(steps[i].$2,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
