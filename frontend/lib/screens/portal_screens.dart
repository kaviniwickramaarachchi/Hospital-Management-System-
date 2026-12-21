import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/open_link.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/dashboard_search.dart';
import '../widgets/site_chrome.dart';

// ═════════════════════════ Patient portal ═════════════════════════
// Everything here uses /api/portal, which only ever returns the signed-in patient's own records.

class _PortalNav {
  final String path, label;
  final IconData icon;
  const _PortalNav(this.path, this.label, this.icon);
}

const _portalNav = [
  _PortalNav('/portal', 'Home', Icons.home_rounded),
  _PortalNav('/portal/appointments', 'Appointments', Icons.event_available_rounded),
  _PortalNav('/portal/lab', 'Lab reports', Icons.biotech_rounded),
  _PortalNav('/portal/prescriptions', 'Prescriptions', Icons.medication_rounded),
  _PortalNav('/portal/bills', 'Bills & payments', Icons.account_balance_wallet_rounded),
  _PortalNav('/portal/profile', 'My profile', Icons.person_rounded),
];

class PortalShell extends StatelessWidget {
  final String location;
  final Widget child;
  const PortalShell({super.key, required this.location, required this.child});

  int get _selected {
    for (var i = _portalNav.length - 1; i >= 0; i--) {
      final p = _portalNav[i].path;
      if (p == '/portal' ? location == '/portal' : location.startsWith(p)) return i;
    }
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1100;
    final full = width >= 1480; // room for every label; otherwise icons with tooltips
    final sel = _selected;
    return Scaffold(
      drawer: wide ? null : Drawer(width: 270, child: _PortalDrawer(selected: sel)),
      body: Column(
        children: [
          const InfoBar(),
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE3EAF4))),
              boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
            ),
            padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 8, vertical: 10),
            child: Row(
              children: [
                if (!wide)
                  Builder(
                    builder: (c) => IconButton(tooltip: 'Menu', icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(c).openDrawer()),
                  ),
                LogoCard(small: !wide),
                if (wide) ...[
                  if (full) ...[const SizedBox(width: 10), const _PortalBadge()],
                  const Spacer(),
                  for (var i = 0; i < _portalNav.length; i++)
                    i == sel
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: OrangePill(label: _portalNav[i].label, icon: _portalNav[i].icon, onTap: () => context.go(_portalNav[i].path)),
                          )
                        : !full
                        ? IconButton(
                            tooltip: _portalNav[i].label,
                            onPressed: () => context.go(_portalNav[i].path),
                            icon: Icon(_portalNav[i].icon, color: Brand.ink),
                          )
                        : TextButton.icon(
                            onPressed: () => context.go(_portalNav[i].path),
                            icon: Icon(_portalNav[i].icon, size: 18),
                            label: Text(_portalNav[i].label),
                            style: TextButton.styleFrom(
                              foregroundColor: Brand.ink,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
                            ),
                          ),
                  const SizedBox(width: 10),
                ] else
                  const Spacer(),
                const _PortalLogout(),
              ],
            ),
          ),
          DashboardSearchBar(pages: [for (final n in _portalNav) (n.label, n.icon, n.path)]),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _PortalBadge extends StatelessWidget {
  const _PortalBadge();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(color: AppColors.yellowSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.yellow)),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.favorite_rounded, size: 15, color: Color(0xFFB07A00)),
        SizedBox(width: 6),
        Text('Patient Portal', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B4A00), fontSize: 12.5)),
      ],
    ),
  );
}

class _PortalLogout extends StatelessWidget {
  const _PortalLogout();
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
    return OutlinedButton.icon(
      onPressed: out,
      icon: const Icon(Icons.logout_rounded, size: 18),
      label: const Text('Sign Out'),
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.emergency,
        side: BorderSide(color: Brand.emergency.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _PortalDrawer extends StatelessWidget {
  final int selected;
  const _PortalDrawer({required this.selected});
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Brand.navy,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(2, 6, 2, 12), child: LogoCard(small: true)),
            const Padding(padding: EdgeInsets.only(bottom: 14), child: Align(alignment: Alignment.centerLeft, child: _PortalBadge())),
            for (var i = 0; i < _portalNav.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Container(
                  decoration: BoxDecoration(gradient: i == selected ? Brand.orangeGradient : null, borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    dense: true,
                    leading: Icon(_portalNav[i].icon, color: i == selected ? Brand.ink : const Color(0xFFA9BCD8)),
                    title: Text(
                      _portalNav[i].label,
                      style: TextStyle(color: i == selected ? Brand.ink : const Color(0xFFCFDCEE), fontWeight: i == selected ? FontWeight.w700 : FontWeight.w400),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      context.go(_portalNav[i].path);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Blue welcome banner with a yellow accent, used at the top of each portal page.
class _Banner extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  final List<Widget> actions;
  const _Banner({required this.title, required this.subtitle, required this.icon, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: EdgeInsets.all(narrow ? 20 : 28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF0B3570), Color(0xFF1565C0), Color(0xFF4F8EDB)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x331565C0), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.yellow.withValues(alpha: 0.18)),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(16)),
                    child: Icon(icon, color: Brand.ink, size: 30),
                  ),
                  const SizedBox(width: 16),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: narrow ? 220 : 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: TextStyle(color: Colors.white, fontSize: narrow ? 21 : 26, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(subtitle, style: const TextStyle(color: Color(0xFFDCE9FB), fontSize: 14.5, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
              if (actions.isNotEmpty) Wrap(spacing: 10, runSpacing: 10, children: actions),
            ],
          ),
        ],
      ),
    );
  }
}

ButtonStyle _yellowButton() => FilledButton.styleFrom(
  backgroundColor: AppColors.yellow,
  foregroundColor: Brand.ink,
  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  textStyle: const TextStyle(fontWeight: FontWeight.w800),
);

ButtonStyle _whiteButton() => OutlinedButton.styleFrom(
  foregroundColor: Colors.white,
  side: const BorderSide(color: Colors.white70),
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);

// ───────────── Home ─────────────
class PortalHomeScreen extends StatelessWidget {
  const PortalHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return Loader<dynamic>(
      load: () => api.get('/portal/summary'),
      builder: (context, d, reload) {
        final p = d['patient'];
        final upcoming = d['upcomingAppointments'] as List;
        final due = num.tryParse('${d['amountDue']}') ?? 0;
        return PageBody(
          children: [
            _Banner(
              icon: Icons.waving_hand_rounded,
              title: '$greet, ${p['firstName']}',
              subtitle: 'Patient number ${p['mrn']}  ·  ${Fmt.day(DateTime.now())}',
              actions: [
                FilledButton.icon(
                  style: _yellowButton(),
                  onPressed: () => context.go('/portal/appointments?book=1'),
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  label: const Text('Book appointment'),
                ),
                if (due > 0)
                  OutlinedButton.icon(
                    style: _whiteButton(),
                    onPressed: () => context.go('/portal/bills'),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Pay my bills'),
                  ),
              ],
            ),
            ResponsiveGrid(
              children: [
                StatCard(
                  icon: Icons.event_available_rounded,
                  label: 'Upcoming appointments',
                  value: '${d['upcomingCount']}',
                  onTap: () => context.go('/portal/appointments'),
                ),
                StatCard(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Amount due',
                  value: Fmt.money(due, s.currency),
                  hint: due > 0 ? 'Tap to pay' : 'All bills paid',
                  color: due > 0 ? const Color(0xFFB07A00) : AppColors.success,
                  onTap: () => context.go('/portal/bills'),
                ),
                StatCard(
                  icon: Icons.biotech_rounded,
                  label: 'Lab reports ready',
                  value: '${d['labReportsReady']}',
                  color: AppColors.info,
                  onTap: () => context.go('/portal/lab'),
                ),
                StatCard(
                  icon: Icons.medication_rounded,
                  label: 'Prescriptions',
                  value: '${d['prescriptions']}',
                  color: const Color(0xFF5E35B1),
                  onTap: () => context.go('/portal/prescriptions'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, c) {
                final left = AppCard(
                  title: 'Your next appointments',
                  actions: [TextButton(onPressed: () => context.go('/portal/appointments'), child: const Text('See all'))],
                  child: upcoming.isEmpty
                      ? const EmptyState('No upcoming appointments. Book one any time.', icon: Icons.event_available_outlined)
                      : Column(children: [for (final a in upcoming) _ApptTile(a)]),
                );
                final right = AppCard(
                  title: 'Quick actions',
                  child: Column(
                    children: [
                      _QuickAction(Icons.add_circle_outline_rounded, 'Book an appointment', 'Choose a doctor and a free time', () => context.go('/portal/appointments?book=1')),
                      _QuickAction(Icons.biotech_outlined, 'See lab reports', 'Results appear once verified', () => context.go('/portal/lab')),
                      _QuickAction(Icons.lock_outline_rounded, 'Pay online securely', 'Card payments through PayHere', () => context.go('/portal/bills')),
                      _QuickAction(Icons.manage_accounts_outlined, 'Update my contact details', 'Phone, email and emergency contact', () => context.go('/portal/profile')),
                    ],
                  ),
                );
                if (c.maxWidth < 900) return Column(children: [left, const SizedBox(height: 16), right]);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: left),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: right),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _QuickAction(this.icon, this.title, this.subtitle, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: AppColors.blueSoft,
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: CircleAvatar(backgroundColor: AppColors.yellow, foregroundColor: Brand.ink, child: Icon(icon, size: 20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
      ),
    ),
  );
}

class _ApptTile extends StatelessWidget {
  final dynamic a;
  final VoidCallback? onCancel;
  final VoidCallback? onPayFee;
  const _ApptTile(this.a, {this.onCancel, this.onPayFee});
  @override
  Widget build(BuildContext context) {
    final start = DateTime.parse(a['startAt']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE3EAF4)), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: AppColors.blueSoft, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                Text(Fmt.day(start).split(',').first.toUpperCase(), style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w700)),
                Text('${start.day}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.ink)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${a['doctor']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text('${a['specialization'] ?? a['department']}  ·  ${Fmt.dateTime(a['startAt'])}', style: const TextStyle(color: AppColors.muted)),
                if (a['token'] != null) Text('Token number ${a['token']}', style: const TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          if (a['feeStatus'] == 'PAID')
            const Padding(padding: EdgeInsets.only(right: 8), child: Chip(label: Text('Fee paid'), visualDensity: VisualDensity.compact)),
          if (onPayFee != null && a['canPayFee'] == true)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                style: _yellowButton(),
                onPressed: onPayFee,
                icon: const Icon(Icons.lock_rounded, size: 16),
                label: Text('Pay fee ${Fmt.money(a['fee'], context.read<Session>().currency)}'),
              ),
            ),
          StatusChip(a['status']),
          if (onCancel != null && a['canCancel'] == true) ...[
            const SizedBox(width: 6),
            IconButton(tooltip: 'Cancel appointment', onPressed: onCancel, icon: const Icon(Icons.event_busy_outlined, color: AppColors.danger)),
          ],
        ],
      ),
    );
  }
}

// ───────────── Appointments ─────────────
class PortalAppointmentsScreen extends StatefulWidget {
  final bool openBooking;
  const PortalAppointmentsScreen({super.key, this.openBooking = false});
  @override
  State<PortalAppointmentsScreen> createState() => _PortalAppointmentsScreenState();
}

class _PortalAppointmentsScreenState extends State<PortalAppointmentsScreen> {
  final _loader = GlobalKey<LoaderState<dynamic>>();

  @override
  void initState() {
    super.initState();
    // Opened from "Book appointment": show the booking form straight away.
    if (widget.openBooking) WidgetsBinding.instance.addPostFrameCallback((_) => _book());
  }

  Future<void> _book() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => const _BookDialog());
    if (ok == true && mounted) {
      showSnack(context, 'Appointment booked. Please arrive 15 minutes early.');
      _loader.currentState?.reload();
    }
  }

  Future<void> _payFee(dynamic a) => portalCheckout(
    context,
    title: 'Pay consultation fee',
    detail: '${a['doctor']}, ${Fmt.dateTime(a['startAt'])}: ${Fmt.money(a['fee'], context.read<Session>().currency)}',
    path: '/portal/appointments/${a['id']}/pay',
  );

  Future<void> _cancel(dynamic a) async {
    if (!await confirm(context, 'Cancel appointment', 'Cancel your appointment with ${a['doctor']} on ${Fmt.dateTime(a['startAt'])}?', ok: 'Cancel appointment', danger: true)) return;
    if (!mounted) return;
    final r = await runAction(context, () => api.patch('/portal/appointments/${a['id']}/cancel', {}), success: 'Appointment cancelled');
    if (r != null) _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        _Banner(
          icon: Icons.event_available_rounded,
          title: 'My appointments',
          subtitle: 'Book a visit with one of our doctors, or cancel one you cannot attend.',
          actions: [FilledButton.icon(style: _yellowButton(), onPressed: _book, icon: const Icon(Icons.add_circle_outline_rounded), label: const Text('Book appointment'))],
        ),
        Loader<dynamic>(
          key: _loader,
          load: () => api.get('/portal/appointments'),
          builder: (context, list, _) {
            final now = DateTime.now();
            final upcoming = [for (final a in list) if (DateTime.parse(a['endAt']).isAfter(now) && (a['status'] == 'BOOKED' || a['status'] == 'CHECKED_IN')) a].reversed.toList();
            final past = [for (final a in list) if (!upcoming.contains(a)) a];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  title: 'Upcoming',
                  child: upcoming.isEmpty
                      ? const EmptyState('You have no upcoming appointments', icon: Icons.event_available_outlined)
                      : Column(children: [for (final a in upcoming) _ApptTile(a, onCancel: () => _cancel(a), onPayFee: () => _payFee(a))]),
                ),
                const SizedBox(height: 16),
                AppCard(
                  title: 'Past and cancelled',
                  child: past.isEmpty ? const EmptyState('No earlier appointments') : Column(children: [for (final a in past) _ApptTile(a)]),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BookDialog extends StatefulWidget {
  const _BookDialog();
  @override
  State<_BookDialog> createState() => _BookDialogState();
}

class _BookDialogState extends State<_BookDialog> {
  List<dynamic>? _doctors;
  int? _doctorId;
  DateTime _date = DateTime.now();
  List<dynamic>? _slots;
  String? _slot, _error;
  bool _loadingSlots = false, _busy = false;
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    api.get('/portal/doctors').then((d) => setState(() => _doctors = d), onError: (e) => setState(() => _error = '$e'));
  }

  Future<void> _loadSlots() async {
    if (_doctorId == null) return;
    setState(() {
      _loadingSlots = true;
      _slot = null;
      _slots = null;
    });
    try {
      final s = await api.get('/portal/doctors/$_doctorId/slots', query: {'date': Fmt.iso(_date)});
      setState(() => _slots = s);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.post('/portal/appointments', {'doctorId': _doctorId, 'startAt': _slot, 'reason': _reason.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = '$e';
      });
      _loadSlots();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    final doc = _doctors?.firstWhere((d) => d['id'] == _doctorId, orElse: () => null);
    final free = _slots?.where((x) => x['available'] == true).toList() ?? [];
    return AlertDialog(
      title: const Row(children: [Icon(Icons.event_available_rounded, color: AppColors.primary), SizedBox(width: 10), Text('Book an appointment')]),
      content: SizedBox(
        width: 560,
        child: _doctors == null && _error == null
            ? const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
                        child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
                      ),
                    Dropdown<int>(
                      label: 'Doctor',
                      required: true,
                      value: _doctorId,
                      items: [for (final d in _doctors ?? []) (d['id'] as int, '${d['name']}  ·  ${d['specialization'] ?? d['department']}')],
                      onChanged: (v) {
                        setState(() => _doctorId = v);
                        _loadSlots();
                      },
                    ),
                    if (doc != null && doc['fee'] != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text('Consultation fee: ${Fmt.money(doc['fee'], s.currency)} (paid at the hospital or online after your visit)', style: const TextStyle(color: AppColors.muted)),
                      ),
                    DateField(
                      label: 'Date',
                      required: true,
                      value: _date,
                      first: DateTime.now(),
                      last: DateTime.now().add(const Duration(days: 60)),
                      onChanged: (d) {
                        setState(() => _date = d);
                        _loadSlots();
                      },
                    ),
                    if (_doctorId == null)
                      const Text('Choose a doctor to see free times.', style: TextStyle(color: AppColors.muted))
                    else if (_loadingSlots)
                      const LinearProgressIndicator()
                    else if (free.isEmpty)
                      const Text('No free times on this day. Please try another date.', style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600))
                    else ...[
                      const Text('Free times', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final x in free)
                            ChoiceChip(
                              label: Text(Fmt.time(x['start'])),
                              selected: _slot == x['start'],
                              selectedColor: AppColors.yellow,
                              onSelected: (_) => setState(() => _slot = x['start']),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Field(_reason, 'Reason for visit (optional)', maxLines: 2),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Close')),
        FilledButton.icon(
          style: _yellowButton(),
          onPressed: _busy || _slot == null ? null : _save,
          icon: const Icon(Icons.check_rounded),
          label: Text(_busy ? 'Booking…' : 'Confirm booking'),
        ),
      ],
    );
  }
}

// ───────────── Lab reports ─────────────
class PortalLabScreen extends StatelessWidget {
  const PortalLabScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const _Banner(
          icon: Icons.biotech_rounded,
          title: 'My lab reports',
          subtitle: 'Results are shown here after our laboratory has checked and verified them.',
        ),
        Loader<dynamic>(
          load: () => api.get('/portal/lab-results'),
          builder: (context, list, _) {
            if ((list as List).isEmpty) return const AppCard(child: EmptyState('You have no lab tests yet', icon: Icons.biotech_outlined));
            return Column(
              children: [
                for (final o in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: AppCard(
                      title: '${o['orderNo']}  ·  ${Fmt.date(o['date'])}',
                      actions: [StatusChip(o['status'])],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (o['doctor'] != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Requested by ${o['doctor']}', style: const TextStyle(color: AppColors.muted))),
                          TableCard(
                            columns: const ['Test', 'Result', 'Reference range', 'Flag'],
                            rows: [
                              for (final t in o['items'])
                                DataRow(
                                  cells: [
                                    DataCell(Text('${t['test']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                                    DataCell(
                                      t['ready'] == true
                                          ? Text('${t['result'] ?? '-'} ${t['unit'] ?? ''}'.trim())
                                          : const Text('Awaiting results', style: TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
                                    ),
                                    DataCell(Text(t['ready'] == true ? '${t['referenceRange'] ?? '-'}' : '')),
                                    DataCell(t['ready'] == true && t['flag'] != null ? StatusChip(t['flag']) : const Text('')),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ───────────── Prescriptions ─────────────
class PortalPrescriptionsScreen extends StatelessWidget {
  const PortalPrescriptionsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const _Banner(icon: Icons.medication_rounded, title: 'My prescriptions', subtitle: 'Medicines your doctors have prescribed, with how to take them.'),
        Loader<dynamic>(
          load: () => api.get('/portal/prescriptions'),
          builder: (context, list, _) {
            if ((list as List).isEmpty) return const AppCard(child: EmptyState('You have no prescriptions yet', icon: Icons.medication_outlined));
            return Column(
              children: [
                for (final x in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: AppCard(
                      title: '${x['prescriptionNo']}  ·  ${Fmt.date(x['date'])}',
                      actions: [StatusChip(x['status'])],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Prescribed by ${x['doctor']}', style: const TextStyle(color: AppColors.muted))),
                          for (final i in x['items'])
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: AppColors.blueSoft, borderRadius: BorderRadius.circular(12)),
                              child: Row(
                                children: [
                                  const CircleAvatar(backgroundColor: AppColors.yellow, foregroundColor: Brand.ink, child: Icon(Icons.medication_liquid_rounded, size: 20)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${i['medicine']}${i['form'] == null ? '' : ' (${Fmt.label(i['form'])})'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text(
                                          [
                                            if (i['dose'] != null) '${i['dose']}',
                                            if (i['frequency'] != null) '${i['frequency']}',
                                            if (i['days'] != null) 'for ${i['days']} days',
                                          ].join('  ·  '),
                                        ),
                                        if (i['instructions'] != null && '${i['instructions']}'.isNotEmpty)
                                          Text('${i['instructions']}', style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
                                      ],
                                    ),
                                  ),
                                  if (i['quantity'] != null) Text('Qty ${i['quantity']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ───────────── Bills & online payment ─────────────
class PortalBillsScreen extends StatefulWidget {
  final String? result, orderId;
  const PortalBillsScreen({super.key, this.result, this.orderId});
  @override
  State<PortalBillsScreen> createState() => _PortalBillsScreenState();
}

class _PortalBillsScreenState extends State<PortalBillsScreen> {
  final _bills = GlobalKey<LoaderState<dynamic>>();
  final _pays = GlobalKey<LoaderState<dynamic>>();
  Map<String, dynamic>? _returned;
  Timer? _poll;
  int _tries = 0;

  @override
  void initState() {
    super.initState();
    if (widget.orderId != null && widget.result == 'return') _check();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// After PayHere sends the patient back, wait for the hospital server to receive PayHere's signed confirmation.
  Future<void> _check() async {
    try {
      final r = Map<String, dynamic>.from(await api.get('/portal/payments/${widget.orderId}'));
      if (!mounted) return;
      setState(() => _returned = r);
      if (r['status'] == 'PENDING' && _tries++ < 10) {
        _poll = Timer(const Duration(seconds: 3), _check);
      } else {
        _bills.currentState?.reload();
        _pays.currentState?.reload();
      }
    } catch (_) {}
  }

  Future<void> _pay(dynamic inv) => portalCheckout(
    context,
    title: 'Pay ${Fmt.money(inv['balance'] ?? inv['total'], context.read<Session>().currency)}',
    detail: 'Bill ${inv['invoiceNo']}',
    path: '/portal/invoices/${inv['id']}/pay',
  );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return PageBody(
      children: [
        _Banner(
          icon: Icons.account_balance_wallet_rounded,
          title: 'Bills & payments',
          subtitle: s.settings['onlinePayments'] == true
              ? 'Pay your hospital bills online with your card. Payments are confirmed securely by the payment gateway.'
              : 'See your hospital bills and receipts. Bills can be paid at the cashier counter.',
        ),
        if (widget.result == 'cancel') _notice(Icons.info_outline_rounded, AppColors.warning, 'Payment cancelled. Nothing was charged. You can try again any time.'),
        if (widget.result == 'return') _returnedNotice(s),
        Loader<dynamic>(
          key: _bills,
          load: () => api.get('/portal/invoices'),
          builder: (context, list, _) {
            if ((list as List).isEmpty) return const AppCard(child: EmptyState('You have no bills', icon: Icons.receipt_long_outlined));
            return Column(children: [for (final inv in list) _BillCard(inv: inv, currency: s.currency, onPay: () => _pay(inv))]);
          },
        ),
        const SizedBox(height: 4),
        Loader<dynamic>(
          key: _pays,
          load: () => api.get('/portal/payments'),
          builder: (context, d, _) => AppCard(
            title: 'Receipts',
            child: TableCard(
              columns: const ['Date', 'Receipt', 'Bill', 'Method', 'Amount'],
              empty: 'No payments yet',
              rows: [
                for (final p in d['receipts'])
                  DataRow(
                    cells: [
                      DataCell(Text(Fmt.dateTime(p['date']))),
                      DataCell(Text('${p['receiptNo']}')),
                      DataCell(Text('${p['invoiceNo']}')),
                      DataCell(Text(Fmt.label(p['method']))),
                      DataCell(Text(Fmt.money(p['amount'], s.currency), style: const TextStyle(fontWeight: FontWeight.w700))),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _returnedNotice(Session s) {
    final st = _returned?['status'];
    if (st == 'SUCCESS') {
      return _notice(Icons.check_circle_rounded, AppColors.success, 'Thank you! Your payment of ${Fmt.money(_returned!['amount'], s.currency)} was received. Receipt ${_returned!['receiptNo'] ?? ''}');
    }
    if (st == 'FAILED' || st == 'CANCELLED' || st == 'CHARGEDBACK') {
      return _notice(Icons.error_outline_rounded, AppColors.danger, 'The payment did not go through (${Fmt.label(st)}). Nothing was charged. Please try again.');
    }
    return _notice(
      Icons.hourglass_top_rounded,
      AppColors.info,
      _tries > 10
          ? 'We are still waiting for the payment gateway to confirm this payment. It will show here once confirmed.'
          : 'Thank you. We are confirming your payment with the payment gateway…',
    );
  }

  Widget _notice(IconData icon, Color c, String text) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withValues(alpha: 0.35))),
    child: Row(
      children: [
        Icon(icon, color: c),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w600))),
      ],
    ),
  );
}

class _BillCard extends StatelessWidget {
  final dynamic inv;
  final String currency;
  final VoidCallback onPay;
  const _BillCard({required this.inv, required this.currency, required this.onPay});

  @override
  Widget build(BuildContext context) {
    final canPay = inv['canPay'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        title: 'Bill ${inv['invoiceNo']}  ·  ${Fmt.date(inv['date'])}',
        actions: [StatusChip(inv['status'] == 'OPEN' ? 'IN_PROGRESS' : inv['status'])],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final it in inv['items'])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text('${it['description']}${(it['qty'] ?? 1) != 1 ? '  × ${it['qty']}' : ''}')),
                    Text(Fmt.money(it['amount'], currency)),
                  ],
                ),
              ),
            const Divider(height: 22),
            if ((num.tryParse('${inv['discount']}') ?? 0) > 0) _line('Discount', '- ${Fmt.money(inv['discount'], currency)}'),
            _line('Total', Fmt.money(inv['total'], currency), bold: true),
            _line('Paid', Fmt.money(inv['paid'], currency)),
            _line('Balance due', Fmt.money(inv['balance'], currency), bold: true, color: canPay ? const Color(0xFFB07A00) : AppColors.success),
            if (canPay) ...[
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  style: _yellowButton(),
                  onPressed: onPay,
                  icon: const Icon(Icons.lock_rounded, size: 18),
                  label: Text('Pay ${Fmt.money(inv['balance'], currency)} online'),
                ),
              ),
            ] else if (inv['status'] == 'OPEN')
              const Padding(padding: EdgeInsets.only(top: 8), child: Text('This bill is still being prepared. You can pay once it is issued.', style: TextStyle(color: AppColors.muted))),
          ],
        ),
      ),
    );
  }

  Widget _line(String k, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(k, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
        Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: color)),
      ],
    ),
  );
}

// ───────────── Profile ─────────────
class PortalProfileScreen extends StatelessWidget {
  const PortalProfileScreen({super.key});

  Future<void> _edit(BuildContext context, dynamic p, VoidCallback reload) async {
    final phone = TextEditingController(text: p['phone'] ?? '');
    final email = TextEditingController(text: p['email'] ?? '');
    final address = TextEditingController(text: p['address'] ?? '');
    final ecName = TextEditingController(text: p['emergencyContactName'] ?? '');
    final ecPhone = TextEditingController(text: p['emergencyContactPhone'] ?? '');
    final r = await showFormDialog(
      context,
      title: 'Update contact details',
      body: (_, _) => Column(
        children: [
          Field(phone, 'Mobile number', required: true, keyboard: TextInputType.phone),
          Field(email, 'Email', keyboard: TextInputType.emailAddress),
          Field(address, 'Address', maxLines: 2),
          Field(ecName, 'Emergency contact name'),
          Field(ecPhone, 'Emergency contact phone', keyboard: TextInputType.phone),
        ],
      ),
      onSave: () => api.put('/portal/me', {
        'phone': phone.text.trim(),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'address': address.text.trim(),
        'emergencyContactName': ecName.text.trim(),
        'emergencyContactPhone': ecPhone.text.trim(),
      }),
    );
    if (r != null && context.mounted) {
      showSnack(context, 'Contact details saved');
      reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Loader<dynamic>(
      load: () => api.get('/portal/me'),
      builder: (context, p, reload) => PageBody(
        children: [
          _Banner(
            icon: Icons.person_rounded,
            title: '${p['fullName']}',
            subtitle: 'Patient number ${p['mrn']}. Medical details are kept up to date by the hospital.',
            actions: [
              FilledButton.icon(style: _yellowButton(), onPressed: () => _edit(context, p, reload), icon: const Icon(Icons.edit_rounded), label: const Text('Update contact details')),
              OutlinedButton.icon(style: _whiteButton(), onPressed: () => context.go('/portal/account'), icon: const Icon(Icons.lock_reset_rounded), label: const Text('Change password')),
            ],
          ),
          LayoutBuilder(
            builder: (context, c) {
              final a = AppCard(
                title: 'Personal details',
                child: Column(
                  children: [
                    KeyValue('Patient number', p['mrn']),
                    KeyValue('Date of birth', '${Fmt.date(p['dob'])}  (${p['age']} years)'),
                    KeyValue('Gender', Fmt.label(p['gender'])),
                    KeyValue('NIC', p['nic']),
                    KeyValue('Blood group', p['bloodGroup']),
                    KeyValue('Allergies', p['allergies']),
                  ],
                ),
              );
              final b = AppCard(
                title: 'Contact details',
                child: Column(
                  children: [
                    KeyValue('Mobile', p['phone']),
                    KeyValue('Email', p['email']),
                    KeyValue('Address', p['address']),
                    KeyValue('Emergency contact', [p['emergencyContactName'], p['emergencyContactPhone']].where((x) => x != null && '$x'.isNotEmpty).join(', ')),
                  ],
                ),
              );
              if (c.maxWidth < 900) return Column(children: [a, const SizedBox(height: 16), b]);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 16),
                  Expanded(child: b),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Confirms and hands the patient over to the payment page (PayHere, or the built-in test checkout).
/// Used for bills (consultation, pharmacy, lab, admission) and for appointment fees.
Future<void> portalCheckout(BuildContext context, {required String title, required String detail, required String path}) async {
  {
    final s = context.read<Session>();
    if (s.settings['onlinePayments'] != true) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.info_outline_rounded, color: AppColors.info, size: 36),
          title: const Text('Online payment is not available yet'),
          content: const Text('The hospital has not switched on online card payments yet. Please pay this bill at the cashier counter.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      return;
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.verified_user_rounded, color: AppColors.primary, size: 38),
        title: Text(title),
        content: SizedBox(
          width: 440,
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(detail),
            const SizedBox(height: 12),
            Text(
              s.settings['paymentMode'] == 'TEST'
                  ? 'You will go to the hospital\'s payment page to pay by card. No real card is used while the system is in test mode.'
                  : 'You will go to PayHere, a secure Sri Lankan payment page, to pay by card. '
                      'The hospital never sees or stores your card number. You will come back here when you finish.',
              style: const TextStyle(height: 1.45),
            ),
            if (s.settings['paymentSandbox'] != false) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.yellowSoft, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  s.settings['paymentMode'] == 'TEST'
                      ? 'Test mode: no real money is taken.'
                      : 'Test mode: no real money is taken. Use a PayHere sandbox test card.',
                  style: const TextStyle(color: Color(0xFF6B4A00)),
                ),
              ),
            ],
          ],
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton.icon(style: _yellowButton(), onPressed: () => Navigator.pop(c, true), icon: const Icon(Icons.lock_rounded, size: 18), label: const Text('Continue to payment')),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final r = await runAction(context, () => api.post(path));
    if (r == null || !context.mounted) return;
    final fields = {for (final e in (r['fields'] as Map).entries) '${e.key}': '${e.value ?? ''}'};
    s.keepForReturn();
    if (!postForm('${r['action']}', fields)) showSnack(context, 'Online payment works in the web browser version only', error: true);
  }
}
