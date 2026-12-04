import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:football_app/bloc/auth/auth_bloc.dart';
import 'package:football_app/bloc/auth/auth_event.dart';
import 'package:football_app/view/organizer/dashboard/organizer_dashboard_screen.dart';
import 'package:football_app/view/organizer/profile/organizer_profile_screen.dart';
import 'package:football_app/view/organizer/teams/organizer_teams_screen.dart';
import 'package:football_app/view/organizer/tournaments/organizer_tournaments_screen.dart';
import 'package:football_app/view/organizer/widgets/verify_email_banner.dart';
import 'package:google_fonts/google_fonts.dart';

class OrganizerShellScreen extends StatefulWidget {
  const OrganizerShellScreen({super.key});

  @override
  State<OrganizerShellScreen> createState() => _OrganizerShellScreenState();
}

class _OrganizerShellScreenState extends State<OrganizerShellScreen> {
  int _index = 0;

  static const _pages = <Widget>[
    OrganizerDashboardScreen(),
    OrganizerTournamentsScreen(),
    OrganizerTeamsScreen(),
    OrganizerProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    // watch (not select) so the type is inferred from your session model.
    final user = context.watch<AuthBloc>().state.session?.user;
    debugPrint('SHELL user=$user'); // temporary: remove once it works

    if (user == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.green),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => context.read<AuthBloc>().add(
                  const AuthEvent.sessionRefreshRequested(),
                ),
                child: const Text('Retry'),
              ),
              TextButton(
                onPressed: () => context.read<AuthBloc>().add(
                  const AuthEvent.logoutRequested(),
                ),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      );
    }

    // Only an explicit true unlocks the tabs.
    final unverified = user['emailVerified'] != true;

    // ---- Locked: only the banner (X icon, resend, I've verified) ----
    if (unverified) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          automaticallyImplyLeading: false,
          title: Text(
            'Verify your email',
            style: GoogleFonts.poppins(color: Colors.white, fontSize: 17),
          ),
          actions: [
            TextButton(
              onPressed: () => context.read<AuthBloc>().add(
                const AuthEvent.logoutRequested(),
              ),

              child: Text(
                'Sign out',
                style: GoogleFonts.poppins(color: Colors.redAccent),
              ),
            ),
          ],
        ),
        body: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: VerifyEmailBanner(),
          ),
        ),
      );
    }

    // ---- Verified: full organizer area ----
    return Scaffold(
      backgroundColor: Colors.black,
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: const Color(0xFF1C1C1E),
          indicatorColor: Colors.green.withValues(alpha: 0.25),
          labelTextStyle: WidgetStatePropertyAll(
            GoogleFonts.poppins(fontSize: 11, color: Colors.white70),
          ),
          iconTheme: const WidgetStatePropertyAll(
            IconThemeData(color: Colors.white70),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              label: 'Tournaments',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              label: 'Teams',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
