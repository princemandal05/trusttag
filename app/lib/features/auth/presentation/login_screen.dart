import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/inline_error.dart';

/// Multi-role sign-in screen (Customer mobile OTP; Business/Admin email).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  UserRole _selectedRole = UserRole.customer;
  bool _otpSent = false;
  bool _consentAccepted = true;
  String? _errorMessage;

  final _phoneController = TextEditingController(text: '90000 00001');
  final _otpController = TextEditingController(text: '123456');
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _selectRole(UserRole role) {
    setState(() {
      _selectedRole = role;
      _otpSent = false;
      _errorMessage = null;
      _emailController.text = switch (role) {
        UserRole.retailer => 'desk@metro-demo.in',
        UserRole.manufacturer => 'compliance@aster-demo.in',
        UserRole.admin => 'admin@trusttag-demo.in',
        _ => '',
      };
      _passwordController.text = 'TrustTagDemo@1';
    });
  }

  void _submitCustomer() {
    final digits = _phoneController.text.replaceAll(RegExp(r'[^\d]'), '');
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
      setState(() => _errorMessage = AppStrings.invalidPhone);
      return;
    }
    if (!_consentAccepted) {
      setState(() => _errorMessage = AppStrings.consentRequired);
      return;
    }
    if (!_otpSent) {
      setState(() {
        _otpSent = true;
        _errorMessage = null;
      });
      return;
    }
    if (_otpController.text.trim() != '123456') {
      setState(() => _errorMessage = AppStrings.invalidOtp);
      return;
    }
    _enterRole(UserRole.customer);
  }

  void _submitBusiness() {
    final email = _emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _errorMessage = AppStrings.invalidEmail);
      return;
    }
    _enterRole(_selectedRole);
  }

  void _enterRole(UserRole role) {
    ref.read(stubAuthRoleProvider.notifier).setRole(role);
    context.go(AppRoutes.homeForRole(role));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isCustomer = _selectedRole == UserRole.customer;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appName),
        actions: [
          TextButton(
            onPressed: () => context.go(AppRoutes.themePreview),
            child: const Text(AppStrings.openThemePreview),
          ),
          IconButton(
            tooltip: AppStrings.toggleThemeLabel,
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              size: AppSizes.iconDefault,
            ),
          ),
          const SizedBox(width: AppSpace.s),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.l),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.formSingleMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BrandHeader(palette: palette),
                const SizedBox(height: AppSpace.xl),
                Text(AppStrings.signInTitle, style: textTheme.headlineMedium),
                const SizedBox(height: AppSpace.xs),
                Text(AppStrings.signInSubtitle, style: textTheme.bodyMedium),
                const SizedBox(height: AppSpace.l),
                _RolePicker(
                  selectedRole: _selectedRole,
                  onSelected: _selectRole,
                ),
                const SizedBox(height: AppSpace.l),
                Material(
                  color: palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    side: BorderSide(
                      color: palette.border,
                      width: AppSizes.borderWidth,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_errorMessage != null) ...[
                          InlineError(message: _errorMessage!),
                          const SizedBox(height: AppSpace.m),
                        ],
                        if (isCustomer)
                          _CustomerAuthFields(
                            phoneController: _phoneController,
                            otpController: _otpController,
                            otpSent: _otpSent,
                            consentAccepted: _consentAccepted,
                            onConsentChanged: (v) =>
                                setState(() => _consentAccepted = v ?? false),
                            onSubmit: _submitCustomer,
                          )
                        else
                          _BusinessAuthFields(
                            role: _selectedRole,
                            emailController: _emailController,
                            passwordController: _passwordController,
                            onSubmit: _submitBusiness,
                          ),
                        const SizedBox(height: AppSpace.m),
                        Text(
                          AppStrings.authDemoNote,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.m),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpace.m),
                  decoration: BoxDecoration(
                    color: palette.infoSoft,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    border: Border.all(
                      color: palette.border,
                      width: AppSizes.borderWidth,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: AppSizes.iconDense,
                        color: palette.info,
                      ),
                      const SizedBox(width: AppSpace.s),
                      Expanded(
                        child: Text(
                          AppStrings.mockBannerNotice,
                          style: AppTypography.bodySmall(palette.info),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: AppSizes.touchTarget,
          height: AppSizes.touchTarget,
          decoration: BoxDecoration(
            color: palette.primarySoft,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: palette.border,
              width: AppSizes.borderWidth,
            ),
          ),
          child: Icon(
            Icons.verified_user_outlined,
            size: AppSizes.iconDefault,
            color: palette.primary,
          ),
        ),
        const SizedBox(width: AppSpace.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.appName, style: textTheme.titleLarge),
              Text(AppStrings.appTagline, style: textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _RolePicker extends StatelessWidget {
  const _RolePicker({
    required this.selectedRole,
    required this.onSelected,
  });

  final UserRole selectedRole;
  final ValueChanged<UserRole> onSelected;

  @override
  Widget build(BuildContext context) {
    const roles = [
      (UserRole.customer, AppStrings.roleCustomer, Icons.account_balance_wallet_outlined),
      (UserRole.retailer, AppStrings.roleRetailer, Icons.storefront_outlined),
      (UserRole.manufacturer, AppStrings.roleManufacturer, Icons.factory_outlined),
      (UserRole.admin, AppStrings.roleAdmin, Icons.admin_panel_settings_outlined),
    ];

    return Wrap(
      spacing: AppSpace.s,
      runSpacing: AppSpace.s,
      children: [
        for (final item in roles)
          ChoiceChip(
            avatar: Icon(item.$3, size: AppSizes.iconDense),
            label: Text(item.$2),
            selected: selectedRole == item.$1,
            onSelected: (_) => onSelected(item.$1),
          ),
      ],
    );
  }
}

class _CustomerAuthFields extends StatelessWidget {
  const _CustomerAuthFields({
    required this.phoneController,
    required this.otpController,
    required this.otpSent,
    required this.consentAccepted,
    required this.onConsentChanged,
    required this.onSubmit,
  });

  final TextEditingController phoneController;
  final TextEditingController otpController;
  final bool otpSent;
  final bool consentAccepted;
  final ValueChanged<bool?> onConsentChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.phoneLabel, style: textTheme.labelLarge),
        const SizedBox(height: AppSpace.xs),
        TextField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            prefixText: '+91 ',
            hintText: AppStrings.phoneHint,
          ),
        ),
        if (otpSent) ...[
          const SizedBox(height: AppSpace.m),
          Text(AppStrings.otpLabel, style: textTheme.labelLarge),
          const SizedBox(height: AppSpace.xs),
          TextField(
            controller: otpController,
            keyboardType: TextInputType.number,
          ),
        ],
        const SizedBox(height: AppSpace.s),
        CheckboxListTile(
          value: consentAccepted,
          onChanged: onConsentChanged,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(AppStrings.consentText, style: textTheme.bodySmall),
        ),
        const SizedBox(height: AppSpace.m),
        SizedBox(
          width: double.infinity,
          height: AppSizes.buttonMobileHeight,
          child: FilledButton(
            onPressed: onSubmit,
            child: Text(
              otpSent ? AppStrings.verifyAndContinue : AppStrings.sendOtp,
            ),
          ),
        ),
      ],
    );
  }
}

class _BusinessAuthFields extends StatelessWidget {
  const _BusinessAuthFields({
    required this.role,
    required this.emailController,
    required this.passwordController,
    required this.onSubmit,
  });

  final UserRole role;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.emailLabel, style: textTheme.labelLarge),
        const SizedBox(height: AppSpace.xs),
        TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: AppSpace.m),
        Text(AppStrings.passwordLabel, style: textTheme.labelLarge),
        const SizedBox(height: AppSpace.xs),
        TextField(
          controller: passwordController,
          obscureText: true,
        ),
        const SizedBox(height: AppSpace.l),
        SizedBox(
          width: double.infinity,
          height: AppSizes.buttonMobileHeight,
          child: FilledButton(
            onPressed: onSubmit,
            child: Text('${AppStrings.signInAction} (${role.name})'),
          ),
        ),
      ],
    );
  }
}
