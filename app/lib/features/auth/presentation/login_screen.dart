import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/floating_elements.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/inline_error.dart';
import '../../../data/firebase/auth_service.dart';

/// Compact, strictly aligned clay + glass sign-in screen with glowing red
/// neon boundaries and high-contrast obsidian dark mode support.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  UserRole _selectedRole = UserRole.customer;
  bool _otpSent = false;
  bool _consentAccepted = true;
  bool _isBusy = false;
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
    final isLive = ref.read(trustTagAuthServiceProvider).isFirebaseReady;
    setState(() {
      _selectedRole = role;
      _otpSent = false;
      _errorMessage = null;
      if (isLive) {
        if (role == UserRole.customer) {
          _emailController.clear();
          _passwordController.clear();
        }
        return;
      }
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

  Future<void> _submitBusiness() async {
    final email = _emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _errorMessage = AppStrings.invalidEmail);
      return;
    }

    final authService = ref.read(trustTagAuthServiceProvider);
    if (!authService.isFirebaseReady) {
      // Headless widget tests without Firebase.initializeApp keep stub navigation.
      _enterRole(_selectedRole);
      return;
    }

    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _errorMessage = AppStrings.missingPassword);
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final session = await authService.signInWithEmail(
        email: email,
        password: password,
      );
      if (!mounted) return;
      ref.read(activeAuthSessionProvider.notifier).setSession(session);
      // Route strictly by the server-issued custom claim role, never client tab choice.
      _enterRole(session.role);
    } on AuthFailure catch (err) {
      if (!mounted) return;
      setState(() => _errorMessage = err.message);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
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
          const Positioned.fill(child: FloatingAmbientBackdrop()),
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
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CompactBrandBar(
                        palette: palette,
                        isDark: isDark,
                        onToggleTheme: () =>
                            ref.read(themeModeProvider.notifier).toggle(),
                        onOpenPreview: () =>
                            context.go(AppRoutes.themePreview),
                      ),
                      const SizedBox(height: AppSpace.l),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.signInTitle,
                                  style:
                                      AppTypography.title(palette.textPrimary),
                                ),
                                const SizedBox(height: AppSpace.xs),
                                Text(
                                  AppStrings.signInSubtitle,
                                  style: AppTypography.bodySmall(
                                    palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.m),
                          ClayAssetThumb(
                            assetPath: AppAssets.shield,
                            size: AppSizes.heroShieldSize,
                            fallbackIcon: Icons.verified_user_rounded,
                            fallbackColor: palette.primary,
                            fallbackBg: palette.primarySoft,
                            borderRadius: AppRadius.card,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.l),
                      _RoleGrid(
                        selectedRole: _selectedRole,
                        onSelected: _selectRole,
                      ),
                      const SizedBox(height: AppSpace.l),
                      Container(
                        width: double.infinity,
                        decoration: AppDecorations.neonShell(palette),
                        child: GlassSurface(
                          useSurfaceTint: true,
                          useNeonBorder: true,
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
                                    isBusy: _isBusy,
                                    onSubmit: _submitBusiness,
                                  ),
                                const SizedBox(height: AppSpace.m),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpace.xs / 2,
                                      ),
                                      child: Icon(
                                        Icons.lock_outline,
                                        size: AppSizes.iconDense,
                                        color: palette.textTertiary,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.s),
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
                      const SizedBox(height: AppSpace.l),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.m,
                          vertical: AppSpace.s,
                        ),
                        decoration: AppDecorations.neonPill(
                          palette,
                          color: palette.infoSoft,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: AppSizes.iconDense,
                              color: palette.info,
                            ),
                            const SizedBox(width: AppSpace.s),
                            Flexible(
                              child: Text(
                                ref
                                        .read(trustTagAuthServiceProvider)
                                        .isFirebaseReady
                                    ? AppStrings.liveFirebaseNotice
                                    : AppStrings.mockBannerNotice,
                                style: AppTypography.chipLabel(palette.info),
                                textAlign: TextAlign.center,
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
            border: Border.all(
              color: palette.neonBorder,
              width: AppSizes.borderWidth,
            ),
            boxShadow: AppDecorations.neonGlowShadow(palette),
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
              color: isDark ? palette.primaryBright : palette.textSecondary,
              size: AppSizes.iconDense,
            ),
          ),
        ),
      ],
    );
  }
}

/// Strictly aligned 2x2 grid of equal-width compact role pills matching the
/// left and right boundaries of the sign-in card.
class _RoleGrid extends StatelessWidget {
  const _RoleGrid({
    required this.selectedRole,
    required this.onSelected,
  });

  final UserRole selectedRole;
  final ValueChanged<UserRole> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _RolePillTile(
                label: AppStrings.roleCustomer,
                icon: Icons.account_balance_wallet_outlined,
                selected: selectedRole == UserRole.customer,
                palette: palette,
                onTap: () => onSelected(UserRole.customer),
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: _RolePillTile(
                label: AppStrings.roleRetailer,
                icon: Icons.storefront_outlined,
                selected: selectedRole == UserRole.retailer,
                palette: palette,
                onTap: () => onSelected(UserRole.retailer),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s),
        Row(
          children: [
            Expanded(
              child: _RolePillTile(
                label: AppStrings.roleManufacturer,
                icon: Icons.factory_outlined,
                selected: selectedRole == UserRole.manufacturer,
                palette: palette,
                onTap: () => onSelected(UserRole.manufacturer),
              ),
            ),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: _RolePillTile(
                label: AppStrings.roleAdmin,
                icon: Icons.admin_panel_settings_outlined,
                selected: selectedRole == UserRole.admin,
                palette: palette,
                onTap: () => onSelected(UserRole.admin),
              ),
            ),
          ],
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
      height: AppSizes.rolePillHeight,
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
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: AppSizes.iconDense, color: fg),
                const SizedBox(width: AppSpace.s),
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.chipLabel(fg),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _NeonPrimaryButton extends StatelessWidget {
  const _NeonPrimaryButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      height: AppSizes.buttonMobileHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppDecorations.neonGlowShadow(palette),
      ),
      child: FilledButton(
        onPressed: onPressed,
        child: Text(label),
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
        const SizedBox(height: AppSpace.s),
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
          Row(
            children: [
              Expanded(
                child: Text(AppStrings.otpLabel, style: textTheme.labelLarge),
              ),
              TextButton(
                onPressed: () {
                  otpController.text = '123456';
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(AppStrings.otpResentMessage)),
                  );
                },
                child: const Text(AppStrings.resendOtpAction),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          TextField(
            controller: otpController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.pin_outlined, size: AppSizes.iconDense),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.m),
        InkWell(
          onTap: () => onConsentChanged(!consentAccepted),
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpace.s),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: AppSizes.checkboxSize,
                height: AppSizes.checkboxSize,
                child: Checkbox(
                  value: consentAccepted,
                  onChanged: onConsentChanged,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: Text(
                  AppStrings.consentText,
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.l),
        _NeonPrimaryButton(
          label: otpSent ? AppStrings.verifyAndContinue : AppStrings.sendOtp,
          onPressed: onSubmit,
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
    required this.isBusy,
    required this.onSubmit,
  });

  final UserRole role;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool isBusy;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.emailLabel, style: textTheme.labelLarge),
        const SizedBox(height: AppSpace.s),
        TextField(
          controller: emailController,
          enabled: !isBusy,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.mail_outline, size: AppSizes.iconDense),
          ),
        ),
        const SizedBox(height: AppSpace.m),
        Text(AppStrings.passwordLabel, style: textTheme.labelLarge),
        const SizedBox(height: AppSpace.s),
        TextField(
          controller: passwordController,
          enabled: !isBusy,
          obscureText: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.key_outlined, size: AppSizes.iconDense),
          ),
        ),
        const SizedBox(height: AppSpace.l),
        _NeonPrimaryButton(
          label: isBusy
              ? AppStrings.signingIn
              : '${AppStrings.signInAction} (${role.name})',
          onPressed: isBusy ? () {} : onSubmit,
        ),
      ],
    );
  }
}
