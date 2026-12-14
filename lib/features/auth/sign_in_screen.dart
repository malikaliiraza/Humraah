import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localization.dart';
import '../../core/app_theme.dart';
import '../../core/back_button.dart';
import '../../core/humrah_logo.dart';
import '../../core/install_app_button.dart';
import '../../core/page_container.dart';
import '../workspace/setup_wizard_screen.dart';
import 'verify_code_screen.dart';
import 'auth_service.dart';

/// First page, PITB-style clean form: labelled fields in a card,
/// show/hide password eye, Forgot Password on the right, one big
/// full-width Sign-In button, "Don't have an account? Register"
/// below, and Continue with Google below that with a divider.
/// No guest/demo entry. Sign-in first, then roles, then the Admin
/// code opens the portion.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _cnicController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _registerMode = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _emailBusy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _cnicController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  static bool _isValidEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

  /// CNIC is optional; when given it must be 13 digits, with or
  /// without the XXXXX-XXXXXXX-X dashes.
  static bool _isValidCnic(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty || digits.length == 13;
  }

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

  Future<void> _submit() async {
    if (_emailBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final l10n = AppLocalizations.of(context);
    final auth = context.read<AuthService>();
    setState(() => _emailBusy = true);
    final result = _registerMode
        ? await auth.createAccountWithEmail(
            _emailController.text.trim(),
            _passwordController.text,
            displayName: _nameController.text.trim(),
            cnic: _cnicController.text.trim(),
          )
        : await auth.signInWithEmail(
            _emailController.text.trim(), _passwordController.text);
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

  InputDecoration _field(String label, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      filled: true,
      fillColor: Colors.white,
    );
  }

  Widget _eye(bool obscure, VoidCallback onTap, AppLocalizations l10n,
      {Key? key}) {
    return IconButton(
      key: key,
      tooltip: obscure ? l10n.showPassword : l10n.hidePassword,
      onPressed: onTap,
      icon: Icon(
          obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
    final languageService = context.watch<LanguageService>();
    final busy = auth.busy || _emailBusy; // spinner only; controls stay enabled
    return PopScope(
      canPop: !_registerMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _registerMode) {
          setState(() => _registerMode = false);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: PageContainer(
                  maxWidth: 520,
                  alignment: Alignment.center,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_registerMode)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: HumrahBackButton(
                            preferOnBack: true,
                            onBack: () => setState(() => _registerMode = false),
                          ),
                        ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: SegmentedButton<AppLanguage>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                                value: AppLanguage.english,
                                label: Text('English')),
                            ButtonSegment(
                                value: AppLanguage.urdu, label: Text('اردو')),
                          ],
                          selected: {languageService.language},
                          onSelectionChanged: (s) =>
                              languageService.setLanguage(s.first),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(child: HumrahLogo(size: 104)),
                      const SizedBox(height: 12),
                      Text(
                        _registerMode ? l10n.registerTitle : l10n.signInButton,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: AutofillGroup(
                            child: Form(
                              key: _formKey,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_registerMode) ...[
                                    TextFormField(
                                      key: const Key('fullNameField'),
                                      controller: _nameController,
                                      enabled: true,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [AutofillHints.name],
                                      decoration: _field(l10n.fullNameField),
                                      validator: (v) => (v ?? '').trim().isEmpty
                                          ? l10n.nameRequired
                                          : null,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  TextFormField(
                                    key: const Key('emailField'),
                                    controller: _emailController,
                                    enabled: true,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    decoration: _field(l10n.emailField,
                                        hint: l10n.emailHint),
                                    validator: (v) => _isValidEmail(v ?? '')
                                        ? null
                                        : l10n.invalidEmailMessage,
                                  ),
                                  if (_registerMode) ...[
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      key: const Key('cnicField'),
                                      controller: _cnicController,
                                      enabled: true,
                                      keyboardType: TextInputType.number,
                                      textInputAction: TextInputAction.next,
                                      decoration: _field(l10n.cnicField,
                                          hint: '-----  ------- -'),
                                      validator: (v) => _isValidCnic(v ?? '')
                                          ? null
                                          : l10n.cnicInvalid,
                                    ),
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(l10n.cnicHint,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    key: const Key('passwordField'),
                                    controller: _passwordController,
                                    enabled: true,
                                    obscureText: _obscurePassword,
                                    textInputAction: _registerMode
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    autofillHints: [
                                      _registerMode
                                          ? AutofillHints.newPassword
                                          : AutofillHints.password,
                                    ],
                                    onFieldSubmitted: (_) {
                                      if (!_registerMode) _submit();
                                    },
                                    decoration: _field(l10n.passwordField,
                                        suffix: _eye(
                                          _obscurePassword,
                                          () => setState(() =>
                                              _obscurePassword =
                                                  !_obscurePassword),
                                          l10n,
                                          key: const Key(
                                              'passwordVisibilityToggle'),
                                        )),
                                    validator: (v) => (v ?? '').length >= 6
                                        ? null
                                        : l10n.passwordTooShort,
                                  ),
                                  if (_registerMode) ...[
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      key: const Key('confirmPasswordField'),
                                      controller: _confirmController,
                                      enabled: true,
                                      obscureText: _obscureConfirm,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) {
                                        _submit();
                                      },
                                      decoration:
                                          _field(l10n.confirmPasswordField,
                                              suffix: _eye(
                                                _obscureConfirm,
                                                () => setState(() =>
                                                    _obscureConfirm =
                                                        !_obscureConfirm),
                                                l10n,
                                              )),
                                      validator: (v) =>
                                          v == _passwordController.text
                                              ? null
                                              : l10n.passwordsDoNotMatch,
                                    ),
                                  ] else
                                    Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: TextButton(
                                        key: const Key('forgotPasswordButton'),
                                        onPressed: _forgotPassword,
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.primaryTeal,
                                          textStyle: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              decoration:
                                                  TextDecoration.underline),
                                        ),
                                        child: Text(l10n.forgotPassword),
                                      ),
                                    ),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    key: const Key('emailSubmitButton'),
                                    onPressed: _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryTeal,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(54),
                                      textStyle: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700),
                                    ),
                                    child: busy
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : Text(_registerMode
                                            ? l10n.registerLink
                                            : l10n.signInButton),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(_registerMode
                              ? l10n.alreadyHaveAccount
                              : l10n.dontHaveAccount),
                          TextButton(
                            key: const Key('toggleAuthModeButton'),
                            onPressed: () =>
                                setState(() => _registerMode = !_registerMode),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.primaryTeal,
                              textStyle: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  decoration: TextDecoration.underline),
                            ),
                            child: Text(_registerMode
                                ? l10n.signInLink
                                : l10n.registerLink),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(l10n.orDivider,
                                style: Theme.of(context).textTheme.bodySmall),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        key: const Key('googleSignInButton'),
                        onPressed: _google,
                        icon: const _GoogleMark(),
                        label: Text(l10n.continueWithGoogle),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF072E2E),
                          side: const BorderSide(
                              color: AppTheme.primaryTeal, width: 1.6),
                          textStyle: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const InstallAppButton(),
                      if (!auth.googleAvailable) ...[
                        const SizedBox(height: 16),
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.info_outline),
                            title: Text(l10n.googleSetupNotice,
                                style: Theme.of(context).textTheme.bodyMedium),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Text(l10n.versionLabel,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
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

/// Role selection after sign-in. Selecting a role opens nothing:
/// the Admin code for that role/trip opens the portion. The first
/// Admin instead creates the university workspace here.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthService>();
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
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: HumrahBackButton(
                        onBack: () => context.read<AuthService>().signOut(),
                      ),
                    ),
                    const Center(
                        child: HumrahLogo(size: 128, showTagline: false)),
                    const SizedBox(height: 24),
                    Text(l10n.roleTitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(l10n.roleBody,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium),
                    if (auth.email != null) ...[
                      const SizedBox(height: 8),
                      Text(auth.email!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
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
                    OutlinedButton(
                      key: const Key('roleSignOutButton'),
                      onPressed: () => context.read<AuthService>().signOut(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: Colors.white,
                      ),
                      child: Text(l10n.signOut),
                    ),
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
