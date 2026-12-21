import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/dashboard_search.dart';
import '../widgets/requests_bell.dart';
import '../widgets/site_chrome.dart';

class NavItem {
  final String path;
  final String label;
  final IconData icon;
  final List<String> perms; // any of these grants access; empty = everyone
  const NavItem(this.path, this.label, this.icon, [this.perms = const []]);
}

const navItems = [
  NavItem('/', 'Dashboard', Icons.space_dashboard_outlined),
  NavItem('/patients', 'Patients', Icons.people_alt_outlined, ['patient:read']),
  NavItem('/appointments', 'Appointments', Icons.event_note_outlined, ['appointment:read']),
  NavItem('/consultations', 'Consultations', Icons.medical_services_outlined, ['emr:read']),
  NavItem('/doctors', 'Doctors', Icons.badge_outlined, ['doctor:manage', 'appointment:write']),
  NavItem('/admissions', 'Inpatients', Icons.bed_outlined, ['admission:read']),
  NavItem('/lab', 'Laboratory', Icons.biotech_outlined, ['lab:read', 'lab:process']),
  NavItem('/pharmacy', 'Pharmacy', Icons.medication_outlined, ['pharmacy:read']),
  NavItem('/billing', 'Billing', Icons.receipt_long_outlined, ['billing:read']),
  NavItem('/staff', 'Staff', Icons.groups_outlined, ['staff:read']),
  NavItem('/recruitment', 'Recruitment', Icons.work_outline_rounded, ['recruit:manage']),
  NavItem('/reports', 'Reports', Icons.insights_outlined, [
    'report:patient',
    'report:appointment',
    'report:revenue',
    'report:pharmacy',
    'report:lab',
    'report:staff',
  ]),
  NavItem('/admin', 'Administration', Icons.admin_panel_settings_outlined, ['user:manage', 'department:manage', 'audit:read']),
];

String roleLabel(String r) =>
    {
      'ADMIN': 'Super Administrator',
      'IT_ADMIN': 'Administrator (IT Section)',
      'MEDICAL_ADMIN': 'Administrator (Medical and Hospital Staff)',
      'ACCOUNTS_ADMIN': 'Administrator (Accounting Section)',
      'AUDIT_ACCOUNTANT': 'Audit Accountant',
      'PATIENT_MANAGER': 'Patient Manager',
      'PATIENT': 'Patient (portal)',
      'DOCTOR': 'Doctor',
      'NURSE': 'Nurse',
      'RECEPTIONIST': 'Receptionist',
      'LAB_TECHNICIAN': 'Laboratory',
      'PHARMACIST': 'Pharmacist',
      'ACCOUNTANT': 'Accountant',
    }[r] ??
    r;

/// The menu for this user: the Admin dashboard menu or the Staff dashboard menu, filtered by permission.
List<NavItem> navFor(Session s) => [
  NavItem(s.isAdmin ? '/' : '/home', 'Dashboard', Icons.space_dashboard_outlined),
  for (final n in navItems.skip(1)) ...[
    n,
    if (n.path == '/patients' && s.role == 'RECEPTIONIST') ...[
      const NavItem('/slot-requests', 'Slot requests', Icons.event_note_outlined),
    ],
    if (n.path == '/patients' && s.isPatientManager) ...[
      const NavItem('/patient-requests', 'Login requests', Icons.how_to_reg_outlined),
      const NavItem('/slot-requests', 'Slot requests', Icons.event_note_outlined),
    ],
  ],
].where((n) => n.perms.isEmpty || s.canAny(n.perms)).toList();



/// Where a signed-in user must be sent instead of [loc], or null when they may open it.
/// Typing another role's address in the browser lands here too.
String? roleGuard(Session s, String loc) {
  bool under(String p) => loc == p || loc.startsWith('$p/');
  final home = roleHome(s.role);
  if (loc == '/change-password' || under('/account')) return null;
  if (s.isPatient) return under('/portal') ? null : '/portal';
  if (under('/portal')) return home;
  if (s.isAdmin) return under('/home') ? home : null; // the Staff dashboard is for staff only
  // Staff
  if (loc == '/') return home;
  if (under('/admin') && !s.isSectionAdmin) return home; // section administrators: their own section's users
  if (under('/slot-requests') && s.role != 'RECEPTIONIST' && !s.isPatientManager) return home;
  if (under('/patient-requests') && !s.isPatientManager) return home; // login requests: Super Administrator and patient manager
  if (under('/staff') && !s.can('staff:read')) return home; // staff members: administrators only (own section)
  for (final n in navItems.skip(1)) {
    if (under(n.path) && n.perms.isNotEmpty && !s.canAny(n.perms)) return home;
  }
  return null;
}

class AppShell extends StatelessWidget {
  final String location;
  final Widget child;
  const AppShell({super.key, required this.location, required this.child});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final items = navFor(s);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final selected = items.indexWhere((n) => n.path == '/' ? location == '/' : (location == n.path || location.startsWith('${n.path}/')));

    return Scaffold(
      drawer: wide
          ? null
          : Drawer(
              width: 270,
              child: _DrawerMenu(items: items, selected: selected),
            ),
      body: Column(
        children: [
          const InfoBar(),
          _NavBar(items: items, selected: selected, showMenu: !wide),
          DashboardSearchBar(pages: [
            for (final n in items) (n.label, n.icon, n.path),
            if (s.isAdmin) ('Login requests', Icons.how_to_reg_outlined, '/patient-requests'),
            if (s.isAdmin) ('Slot requests (appointment requests)', Icons.event_note_outlined, '/slot-requests'),
          ]),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// White navigation bar: logo card on the left, menu on the right, the current page highlighted in orange.
class _NavBar extends StatelessWidget {
  final List<NavItem> items;
  final int selected;
  final bool showMenu;
  const _NavBar({required this.items, required this.selected, required this.showMenu});

  static double _itemWidth(NavItem n) => n.label.length * 8.6 + 34;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE6ECEE))),
        boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      padding: EdgeInsets.symmetric(horizontal: showMenu ? 8 : 24, vertical: 10),
      child: Row(
        children: [
          if (showMenu) IconButton(tooltip: 'Menu', icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(context).openDrawer()),
          if (showMenu)
            const Expanded(
              child: Align(alignment: Alignment.centerLeft, child: LogoCard(small: true)),
            )
          else ...[
            const LogoCard(),
            const SizedBox(width: 10),
            const _RoleBadge(),
            const SizedBox(width: 12),
          ],
          if (!showMenu)
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  // Show as many menu entries as fit; the rest go under "More".
                  const moreWidth = 96.0;
                  var used = 0.0;
                  final visible = <int>[];
                  for (var i = 0; i < items.length; i++) {
                    final w = _itemWidth(items[i]) + (i == selected ? 30 : 0);
                    final reserve = i == items.length - 1 ? 0 : moreWidth;
                    if (used + w + reserve > c.maxWidth) break;
                    used += w;
                    visible.add(i);
                  }
                  final hidden = [
                    for (var i = 0; i < items.length; i++)
                      if (!visible.contains(i)) i,
                  ];
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (final i in visible)
                        i == selected
                            ? Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: OrangePill(label: items[i].label, icon: items[i].icon, onTap: () => context.go(items[i].path)),
                              )
                            : _MenuLink(item: items[i]),
                      if (hidden.isNotEmpty)
                        PopupMenuButton<int>(
                          tooltip: 'More',
                          offset: const Offset(0, 44),
                          onSelected: (i) => context.go(items[i].path),
                          itemBuilder: (_) => [
                            for (final i in hidden)
                              PopupMenuItem(
                                value: i,
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(items[i].icon, color: i == selected ? Brand.teal : null),
                                  title: Text(items[i].label, style: TextStyle(fontWeight: i == selected ? FontWeight.w700 : FontWeight.w400)),
                                ),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'More',
                                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: hidden.contains(selected) ? Brand.teal : Brand.ink),
                                ),
                                Icon(Icons.expand_more, size: 18, color: hidden.contains(selected) ? Brand.teal : Brand.ink),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          const SizedBox(width: 12),
          if (context.watch<Session>().isAdmin || context.watch<Session>().role == 'RECEPTIONIST' || context.watch<Session>().isPatientManager) ...[
            const RequestsBell(),
            const SizedBox(width: 6),
          ],
          const _AccountMenu(),
          const SizedBox(width: 8),
          const _LogoutButton(),
        ],
      ),
    );
  }
}

/// Shows which dashboard this is: the Admin console or a Staff dashboard.
class _RoleBadge extends StatelessWidget {
  const _RoleBadge();
  @override
  Widget build(BuildContext context) {
    final admin = context.watch<Session>().role == 'ADMIN';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: admin ? Brand.navy : AppColors.blueSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: admin ? AppColors.yellow : const Color(0xFFCFE2FA)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(admin ? Icons.admin_panel_settings_rounded : Icons.badge_rounded, size: 15, color: admin ? AppColors.yellow : Brand.teal),
          const SizedBox(width: 6),
          Text(
            admin
                ? 'Super Admin Console'
                : switch (context.watch<Session>().role) {
                    'IT_ADMIN' => 'IT Section Admin',
                    'MEDICAL_ADMIN' => 'Medical Section Admin',
                    'ACCOUNTS_ADMIN' => 'Accounting Section Admin',
                    'PATIENT_MANAGER' => 'Patient Management',
                    _ => 'Staff Dashboard',
                  },
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: admin ? Colors.white : Brand.teal),
          ),
        ],
      ),
    );
  }
}

class _MenuLink extends StatelessWidget {
  final NavItem item;
  const _MenuLink({required this.item});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => context.go(item.path),
      style: TextButton.styleFrom(
        foregroundColor: Brand.ink,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(item.label),
    );
  }
}

/// Signs out and returns to the public homepage.
class _LogoutButton extends StatelessWidget {
  const _LogoutButton();

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    void out() => context.read<Session>().logout(toHome: true);
    if (narrow) {
      return IconButton.filledTonal(
        tooltip: 'Sign Out',
        onPressed: out,
        icon: const Icon(Icons.logout_rounded),
        style: IconButton.styleFrom(backgroundColor: Brand.mint, foregroundColor: Brand.emergency),
      );
    }
    return Tooltip(
      message: 'Sign out and go to the homepage',
      child: OutlinedButton.icon(
        onPressed: out,
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: const Text('Sign Out'),
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.emergency,
          side: BorderSide(color: Brand.emergency.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _AccountMenu extends StatelessWidget {
  const _AccountMenu();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    // Below 1280px only the avatar shows, leaving room for the menu.
    final narrow = MediaQuery.sizeOf(context).width < 1280;
    return PopupMenuButton<String>(
      tooltip: '${s.name} (${roleLabel(s.role)})',
      offset: const Offset(0, 50),
      onSelected: (v) async {
        if (v == 'account') context.go('/account');
        if (v == 'logout') await s.logout(toHome: true);
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'account',
          child: ListTile(leading: Icon(Icons.lock_reset), title: Text('Change password'), dense: true),
        ),
        PopupMenuItem(
          value: 'logout',
          child: ListTile(leading: Icon(Icons.logout), title: Text('Sign Out'), dense: true),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
        decoration: BoxDecoration(color: Brand.mint, borderRadius: BorderRadius.circular(30)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: Brand.teal,
              child: Text(
                s.name.isEmpty ? '?' : s.name.replaceAll('Dr. ', '')[0],
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
            if (!narrow) ...[
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.ink, fontSize: 13.5),
                  ),
                  Text(roleLabel(s.role), style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
                ],
              ),
            ],
            const Icon(Icons.expand_more, color: Brand.ink),
          ],
        ),
      ),
    );
  }
}

/// Menu used in the drawer on narrow screens.
class _DrawerMenu extends StatelessWidget {
  final List<NavItem> items;
  final int selected;
  const _DrawerMenu({required this.items, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Brand.navy,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(14, 18, 14, 18), child: LogoCard(small: true)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < items.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Container(
                        decoration: BoxDecoration(gradient: i == selected ? Brand.orangeGradient : null, borderRadius: BorderRadius.circular(12)),
                        child: Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            dense: true,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            leading: Icon(items[i].icon, color: i == selected ? Brand.ink : const Color(0xFFA9BCD8), size: 21),
                            title: Text(
                              items[i].label,
                              style: TextStyle(
                                color: i == selected ? Brand.ink : const Color(0xFFCFDCEE),
                                fontWeight: i == selected ? FontWeight.w700 : FontWeight.w400,
                                fontSize: 14,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              context.go(items[i].path);
                            },
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('v1.0', style: TextStyle(color: Color(0xFF7F95B5), fontSize: 11)),
            ),
          ],
        ),
      ),
    );
  }
}
