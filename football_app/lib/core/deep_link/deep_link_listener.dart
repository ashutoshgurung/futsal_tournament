import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:football_app/bloc/auth/auth_bloc.dart';
import 'package:football_app/bloc/auth/auth_event.dart';
import 'package:football_app/bloc/auth/auth_state.dart';
import 'package:football_app/config/routes/navigation_service/navigation_service.dart';
import 'package:football_app/config/routes/route_names.dart';
import 'package:football_app/repository/auth/auth_repository.dart';

class DeepLinkListener extends StatefulWidget {
  const DeepLinkListener({super.key, required this.child});
  final Widget child;

  @override
  State<DeepLinkListener> createState() => _DeepLinkListenerState();
}

class _DeepLinkListenerState extends State<DeepLinkListener>
    with WidgetsBindingObserver {
  static const String _scheme = 'footballapp';

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  String? _lastToken; // tokens are single-use
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initLinks();
  }

  Future<void> _initLinks() async {
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) _handle(initial);
    } catch (e) {
      debugPrint('initial link failed: $e');
    }
    _sub = _appLinks.uriLinkStream.listen(
      _handle,
      onError: (Object e) => debugPrint('link stream error: $e'),
    );
  }

  Future<void> _handle(Uri uri) async {
    debugPrint('DEEPLINK received: $uri');
    if (uri.scheme != _scheme || uri.host != 'verify-email') return;

    final token = uri.queryParameters['token'];
    if (token == null || token.isEmpty) return;
    if (_verifying || token == _lastToken) return;

    _verifying = true;
    _lastToken = token;

    try {
      // Wait for the first auth check (appStarted) to finish.
      final bloc = context.read<AuthBloc>();
      if (bloc.state.status == AuthStatus.initial ||
          bloc.state.status == AuthStatus.loading) {
        await bloc.stream
            .firstWhere((s) =>
                s.status != AuthStatus.initial &&
                s.status != AuthStatus.loading)
            .timeout(const Duration(seconds: 8), onTimeout: () => bloc.state);
      }

      if (!mounted) return;
      final repo = context.read<AuthRepository>();
      await repo.verifyEmailToken(token); // POST /verify-email, stores the JWT

      if (!mounted) return;

      bool isVerified() => bloc.state.session?.user?['emailVerified'] == true;

      // Reload the session, then wait (max 5s) until it says verified.
      bloc.add(const AuthEvent.sessionRefreshRequested());
      if (!isVerified()) {
        await bloc.stream
            .firstWhere((s) => s.session?.user?['emailVerified'] == true)
            .timeout(const Duration(seconds: 5), onTimeout: () => bloc.state);
      }

      _snack('Email verified');

      // Go to the organizer area. The router redirect corrects it if needed.
      final navContext = navigatorKey.currentContext;
      if (navContext != null && navContext.mounted) {
        GoRouter.of(navContext).go(RouteNames.organizer);
      }
    } catch (e) {
      debugPrint('DEEPLINK error: $e');
      _snack(e.toString().replaceFirst('Exception: ', ''));
      // Don't reset _lastToken: the token is single-use, so retrying
      // the same link can't succeed. The user should log in instead.
    } finally {
      _verifying = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Skip while verifying so the refresh doesn't race the token exchange
    if (state == AppLifecycleState.resumed && mounted && !_verifying) {
      context.read<AuthBloc>().add(const AuthEvent.sessionRefreshRequested());
    }
  }

  void _snack(String message) {
    scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}