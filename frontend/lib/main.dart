import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/session.dart';
import 'core/theme.dart';
import 'screens/admin_screen.dart';
import 'screens/admissions_screen.dart';
import 'screens/appointments_screen.dart';
import 'screens/billing_screen.dart';
import 'screens/consultations_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/doctors_screen.dart';
import 'screens/encounter_screen.dart';
import 'screens/lab_screen.dart';
import 'screens/login_requests_screen.dart';
import 'screens/login_screen.dart';
import 'screens/slot_requests_screen.dart';
import 'screens/public_home_screen.dart';
import 'screens/public_info_screen.dart';
import 'screens/patient_detail_screen.dart';
import 'screens/patients_screen.dart';
import 'screens/pharmacy_screen.dart';
import 'screens/portal_screens.dart';
import 'screens/reports_screen.dart';
import 'screens/shell.dart';
import 'screens/staff_screen.dart';
import 'screens/recruitment_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = Session();
  await session.tryResume(); // back from the payment page in the same tab
  runApp(
    ChangeNotifierProvider.value(
      value: session,
      child: HmsApp(session: session),
    ),
  );
}

class HmsApp extends StatefulWidget {
  final Session session;
  const HmsApp({super.key, required this.session});

  @override
  State<HmsApp> createState() => _HmsAppState();
}

class _HmsAppState extends State<HmsApp> {
  // Key presses also count as activity (a global handler, so no extra focus node is needed).
  bool _onKey(KeyEvent _) {
    widget.session.touch();
    return false;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  late final GoRouter router = GoRouter(
    initialLocation: '/',
    refreshListenable: widget.session,
    redirect: (context, state) {
      final s = widget.session;
      final loc = state.matchedLocation;
      if (loc == '/staff-login') return staffLoginPath; // old address
      final atLogin = loc == staffLoginPath;
      final atPublic = loc == '/welcome';
      final atInfo = loc.startsWith('/info/');
      if (atInfo) return null; // public menu pages are open to everyone
      if (!s.loggedIn) {
        if (atLogin || atPublic) return null;
        // Staff who were signed out go back to the staff sign-in; everyone else sees the public page.
        return (s.wasSignedIn || s.expiredMessage != null) ? staffLoginPath : '/welcome';
      }
      if (s.mustChangePassword && loc != '/change-password') return '/change-password';
      if (atLogin || atPublic) return roleHome(s.role);
      // Strict role-based pages: Admin, Staff and Patient each only reach their own dashboard.
      return roleGuard(s, loc);
    },
    routes: [
      GoRoute(path: '/staff-login', redirect: (_, _) => staffLoginPath),
      GoRoute(path: '/welcome', builder: (_, _) => const PublicHomeScreen()),
      GoRoute(
        path: '/info/:slug',
        builder: (_, st) => PublicInfoScreen(slug: st.pathParameters['slug']!),
      ),
      GoRoute(path: staffLoginPath, builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/change-password', builder: (_, _) => const ChangePasswordScreen(forced: true)),
      ShellRoute(
        builder: (context, state, child) => PortalShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/portal', builder: (_, _) => const PortalHomeScreen()),
          GoRoute(path: '/portal/appointments', builder: (_, st) => PortalAppointmentsScreen(openBooking: st.uri.queryParameters['book'] == '1')),
          GoRoute(path: '/portal/lab', builder: (_, _) => const PortalLabScreen()),
          GoRoute(path: '/portal/prescriptions', builder: (_, _) => const PortalPrescriptionsScreen()),
          GoRoute(
            path: '/portal/bills',
            builder: (_, st) => PortalBillsScreen(result: st.uri.queryParameters['payment'], orderId: st.uri.queryParameters['order']),
          ),
          GoRoute(path: '/portal/profile', builder: (_, _) => const PortalProfileScreen()),
          GoRoute(path: '/portal/account', builder: (_, _) => const ChangePasswordScreen(forced: false)),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/home', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/patient-requests', builder: (_, _) => const LoginRequestsScreen()),
          GoRoute(path: '/slot-requests', builder: (_, _) => const SlotRequestsScreen()),
          GoRoute(path: '/patients', builder: (_, _) => const PatientsScreen()),
          GoRoute(
            path: '/patients/:id',
            builder: (_, s) => PatientDetailScreen(id: int.parse(s.pathParameters['id']!)),
          ),
          GoRoute(path: '/appointments', builder: (_, _) => const AppointmentsScreen()),
          GoRoute(path: '/doctors', builder: (_, _) => const DoctorsScreen()),
          GoRoute(path: '/consultations', builder: (_, _) => const ConsultationsScreen()),
          GoRoute(
            path: '/encounters/:id',
            builder: (_, s) => EncounterScreen(id: int.parse(s.pathParameters['id']!)),
          ),
          GoRoute(path: '/admissions', builder: (_, _) => const AdmissionsScreen()),
          GoRoute(path: '/lab', builder: (_, _) => const LabScreen()),
          GoRoute(path: '/pharmacy', builder: (_, _) => const PharmacyScreen()),
          GoRoute(path: '/billing', builder: (_, _) => const BillingScreen()),
          GoRoute(
            path: '/billing/:id',
            builder: (_, s) => InvoiceScreen(id: int.parse(s.pathParameters['id']!)),
          ),
          GoRoute(path: '/staff', builder: (_, _) => const StaffScreen()),
          GoRoute(path: '/recruitment', builder: (_, _) => const RecruitmentScreen()),
          GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen()),
          GoRoute(path: '/admin', builder: (_, _) => const AdminScreen()),
          GoRoute(path: '/account', builder: (_, _) => const ChangePasswordScreen(forced: false)),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    // Any pointer or key activity resets the 15-minute idle timer.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => widget.session.touch(),
      onPointerSignal: (_) => widget.session.touch(),
      child: MaterialApp.router(title: 'Hospital Management System', debugShowCheckedModeBanner: false, theme: buildTheme(), routerConfig: router),
    );
  }
}
