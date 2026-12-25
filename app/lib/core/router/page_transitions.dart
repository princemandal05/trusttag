import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Shared transition curve and duration aligned with `docs/05-DESIGN_THEME.md`.
const Duration kTrustTagTransitionDuration = Duration(milliseconds: 220);
const Duration kTrustTagReverseTransitionDuration = Duration(milliseconds: 180);
const Duration kTrustTagTabDuration = Duration(milliseconds: 180);

Widget _fadeSlideTransition(
  BuildContext context,
  Animation<double> animation,
  Widget child,
) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
    return child;
  }
  final curved = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.03),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    ),
  );
}

/// Smooth fade + gentle slide page for `go_router` top-level routes.
CustomTransitionPage<T> buildTrustTagPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: kTrustTagTransitionDuration,
    reverseTransitionDuration: kTrustTagReverseTransitionDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _fadeSlideTransition(context, animation, child),
  );
}

/// Smooth fade + gentle slide route for imperative `Navigator.push` calls.
class TrustTagPageRoute<T> extends PageRouteBuilder<T> {
  TrustTagPageRoute({required WidgetBuilder builder})
      : super(
          transitionDuration: kTrustTagTransitionDuration,
          reverseTransitionDuration: kTrustTagReverseTransitionDuration,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder:
              (context, animation, secondaryAnimation, child) =>
                  _fadeSlideTransition(context, animation, child),
        );
}
