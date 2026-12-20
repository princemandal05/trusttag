import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/inline_error.dart';

/// Compact claymorphism + glassmorphism multi-role sign-in screen.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: -AppSpace.xxxxl,
            right: -AppSpace.xxl,
            child: Container(
              width: AppSizes.heroOrbLarge,
              height: AppSizes.heroOrbLarge,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.heroOrbLight,
              ),
            ),
          ),
          Positioned(
            bottom: -AppSpace.xxxl,
            left: -AppSpace.xl,
            child: Container(
              width: AppSizes.heroOrbSmall,
              height: AppSizes.heroOrbSmall,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.heroOrbTeal,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpace.l),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.formSingleMaxWidth,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CompactBrandBar(
                        palette: palette,
                        isDark: isDark,
                        onToggleTheme: () =>
                            ref.read(themeModeProvider.notifier).toggle(),
                        onOpenPreview: () =>
                            context.go(AppRoutes.themePreview),
                      ),
                      const SizedBox(height: AppSpace.m),
                      Text(
                        AppStrings.signInTitle,
                        style: AppTypography.title(palette.textPrimary),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        AppStrings.signInSubtitle,
                        style: AppTypography.bodySmall(palette.textSecondary),
                      ),
                      const SizedBox(height: AppSpace.m),
                      _RolePillRow(
                        selectedRole: _selectedRole,
                        onSelected: _selectRole,
                      ),
                      const SizedBox(height: AppSpace.m),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          boxShadow: AppDecorations.softShadow(palette),
                        ),
                        child: GlassSurface(
                          useSurfaceTint: true,
                          borderRadius: AppRadius.card,
                          padding: const EdgeInsets.all(AppSpace.l),
                          child: Material(
                            color: Colors.transparent,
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
                                    onConsentChanged: (v) => setState(
                                      () => _consentAccepted = v ?? false,
                                    ),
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
                                Row(
                                  children: [
                                    Icon(
                                      Icons.lock_outline,
                                      size: AppSizes.iconDense,
                                      color: palette.textTertiary,
                                    ),
                                    const SizedBox(width: AppSpace.xs),
                                    Expanded(
                                      child: Text(
                                        AppStrings.authDemoNote,
                                        style: textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.m),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.m,
                            vertical: AppSpace.s,
                          ),
                          decoration: BoxDecoration(
                            color: palette.infoSoft,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            border: Border.all(
                              color: palette.border,
                              width: AppSizes.borderWidth,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: AppSizes.iconDense,
                                color: palette.info,
                              ),
                              const SizedBox(width: AppSpace.xs),
                              Flexible(
                                child: Text(
                                  AppStrings.mockBannerNotice,
                                  style: AppTypography.chipLabel(palette.info),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactBrandBar extends StatelessWidget {
  const _CompactBrandBar({
    required this.palette,
    required this.isDark,
    required this.onToggleTheme,
    required this.onOpenPreview,
  });

  final AppPalette palette;
  final bool isDark;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenPreview;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: AppSizes.logoBadgeWidth,
          height: AppSizes.logoBadgeHeight,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.primaryBright, palette.primary],
            ),
            borderRadius: BorderRadius.circular(AppSpace.xs),
            boxShadow: AppDecorations.softShadow(palette),
          ),
          child: const Icon(
            Icons.verified_user_rounded,
            color: AppColors.onPrimary,
            size: AppSizes.skeletonLineHeight,
          ),
        ),
        const SizedBox(width: AppSpace.s),
        Expanded(
          child: Text(
            AppStrings.appName,
            style: AppTypography.heading(palette.textPrimary),
          ),
        ),
        Container(
          decoration: AppDecorations.neuTile(palette),
          child: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: AppStrings.openThemePreview,
            onPressed: onOpenPreview,
            icon: Icon(
              Icons.palette_outlined,
              color: palette.textSecondary,
              size: AppSizes.iconDense,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s),
        Container(
          decoration: AppDecorations.neuTile(palette),
          child: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: AppStrings.toggleThemeLabel,
            onPressed: onToggleTheme,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: palette.textSecondary,
              size: AppSizes.iconDense,
            ),
          ),
        ),
      ],
    );
  }
}

class _RolePillRow extends StatelessWidget {
  const _RolePillRow({
    required this.selectedRole,
    required this.onSelected,
  });

  final UserRole selectedRole;
  final ValueChanged<UserRole> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const roles = [
      (
        UserRole.customer,
        AppStrings.roleCustomer,
        Icons.account_balance_wallet_outlined
      ),
      (UserRole.retailer, AppStrings.roleRetailer, Icons.storefront_outlined),
      (
        UserRole.manufacturer,
        AppStrings.roleManufacturer,
        Icons.factory_outlined
      ),
      (
        UserRole.admin,
        AppStrings.roleAdmin,
        Icons.admin_panel_settings_outlined
      ),
    ];

    return Wrap(
      spacing: AppSpace.s,
      runSpacing: AppSpace.s,
      children: [
        for (final item in roles)
          _RolePillTile(
            label: item.$2,
            icon: item.$3,
            selected: selectedRole == item.$1,
            palette: palette,
            onTap: () => onSelected(item.$1),
          ),
      ],
    );
  }
}

class _RolePillTile extends StatelessWidget {
  const _RolePillTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? palette.onPrimary : palette.textPrimary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: selected
          ? AppDecorations.neuSelected(palette)
          : AppDecorations.neuTile(palette),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.m,
              vertical: AppSpace.s,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: AppSizes.iconDense, color: fg),
                const SizedBox(width: AppSpace.xs),
                Text(
                  label,
                  style: AppTypography.chipLabel(fg),
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ),
      ),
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
            prefixIcon: Icon(Icons.phone_outlined, size: AppSizes.iconDense),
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
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.pin_outlined, size: AppSizes.iconDense),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.s),
        CheckboxListTile(
          value: consentAccepted,
          onChanged: onConsentChanged,
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(AppStrings.consentText, style: textTheme.bodySmall),
        ),
        const SizedBox(height: AppSpace.s),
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
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.mail_outline, size: AppSizes.iconDense),
          ),
        ),
        const SizedBox(height: AppSpace.m),
        Text(AppStrings.passwordLabel, style: textTheme.labelLarge),
        const SizedBox(height: AppSpace.xs),
        TextField(
          controller: passwordController,
          obscureText: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.key_outlined, size: AppSizes.iconDense),
          ),
        ),
        const SizedBox(height: AppSpace.m),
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
