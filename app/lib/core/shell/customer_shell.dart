import 'package:flutter/material.dart';

import '../../features/assistant/presentation/assistant_screen.dart';
import '../../features/claims/presentation/claims_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/wallet/presentation/wallet_home_screen.dart';
import '../strings.dart';
import 'business_shell.dart';

/// Customer shell with bottom navigation on mobile (Wallet, Assistant, Claims, Profile).
class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleAdaptiveShell(
      title: AppStrings.appName,
      accountLabel: 'Customer • +91 ******0001',
      destinations: [
        ShellDestination(
          label: AppStrings.navWallet,
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet,
          body: WalletHomeScreen(),
        ),
        ShellDestination(
          label: AppStrings.navAssistant,
          icon: Icons.support_agent_outlined,
          selectedIcon: Icons.support_agent,
          body: AssistantScreen(),
        ),
        ShellDestination(
          label: AppStrings.navClaims,
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment,
          body: ClaimsScreen(),
        ),
        ShellDestination(
          label: AppStrings.navProfile,
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          body: ProfileScreen(),
        ),
      ],
    );
  }
}
