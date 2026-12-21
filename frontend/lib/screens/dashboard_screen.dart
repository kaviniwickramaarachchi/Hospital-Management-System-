import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/requests_bell.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return Loader<dynamic>(
      load: () => api.get('/dashboard'),
      builder: (context, d, reload) {
        final alerts = d['pharmacyAlerts'] as Map;
        final alertCount = (alerts['expired'] as int) + (alerts['expiringSoon'] as int) + (alerts['lowStock'] as int);
        final hasRevenue = d['revenueToday'] != null;
        return PageBody(
          children: [
            _DashBanner(
              admin: s.role == 'ADMIN',
              title: '$greet, ${s.name.split(' ').take(2).join(' ')}',
              subtitle: '${s.role == 'ADMIN' ? 'Administrator dashboard: the whole hospital at a glance' : 'Staff dashboard'}  ·  ${Fmt.day(DateTime.now())}',
              actions: [
                if (s.role == 'ADMIN') ...[
                  _bannerButton(Icons.manage_accounts_rounded, 'Users & roles', () => context.go('/admin'), primary: true),
                  _bannerButton(Icons.insights_rounded, 'Reports', () => context.go('/reports')),
                  _bannerButton(Icons.groups_rounded, 'Staff', () => context.go('/staff')),
                ],
                _bannerButton(Icons.refresh_rounded, 'Refresh', reload),
              ],
            ),
            if (s.role == 'RECEPTIONIST' || s.isPatientManager) const _SlotRequestsPanel(),
            if (s.isAdmin || s.role == 'RECEPTIONIST' || s.isPatientManager) ...[
              if (s.isAdmin) const _RequestsAlert(url: '/slot-requests/count', path: '/slot-requests', one: '1 appointment slot request is waiting', many: 'appointment slot requests are waiting', icon: Icons.event_note_rounded),
              if (s.handlesPatientRequests) const _RequestsAlert(url: '/patient-requests/count', path: '/patient-requests', one: '1 patient is waiting for login approval', many: 'patients are waiting for login approval', icon: Icons.how_to_reg_rounded),
            ],
            ResponsiveGrid(
              children: [
                StatCard(
                  icon: Icons.people_alt_outlined,
                  label: 'Total patients',
                  value: '${d['totalPatients']}',
                  hint: '+${d['newPatientsToday']} today',
                  onTap: s.can('patient:read') ? () => context.go('/patients') : null,
                ),
                StatCard(
                  icon: Icons.event_available_outlined,
                  label: "Today's appointments",
                  value: '${d['todaysAppointments']}',
                  color: AppColors.info,
                  onTap: s.can('appointment:read') ? () => context.go('/appointments') : null,
                ),
                if (hasRevenue)
                  StatCard(
                    icon: Icons.payments_outlined,
                    label: 'Revenue today',
                    value: Fmt.money(d['revenueToday'], s.currency),
                    hint: 'Month: ${Fmt.money(d['revenueThisMonth'], s.currency)}',
                    color: AppColors.success,
                    onTap: s.can('billing:read') ? () => context.go('/billing') : null,
                  ),
                StatCard(
                  icon: Icons.biotech_outlined,
                  label: 'Laboratory requests',
                  value: '${d['pendingLabRequests']}',
                  hint: 'pending',
                  color: const Color(0xFF6A1B9A),
                  onTap: s.can('lab:read') ? () => context.go('/lab') : null,
                ),
                StatCard(
                  icon: Icons.warning_amber_rounded,
                  label: 'Pharmacy alerts',
                  value: '$alertCount',
                  hint: '${alerts['lowStock']} low · ${alerts['expiringSoon']} expiring · ${alerts['expired']} expired',
                  color: AppColors.warning,
                  onTap: s.can('pharmacy:read') ? () => context.go('/pharmacy') : null,
                ),
                StatCard(
                  icon: Icons.bed_outlined,
                  label: 'Inpatients',
                  value: '${d['currentAdmissions']}',
                  hint: '${d['availableBeds']} beds free',
                  color: const Color(0xFF00838F),
                  onTap: s.can('admission:read') ? () => context.go('/admissions') : null,
                ),
              ],
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, c) {
                final left = hasRevenue
                    ? AppCard(
                        title: 'Revenue, last 7 days',
                        child: BarChart(
                          data: [for (final r in d['revenueTrend']) (Fmt.day(DateTime.parse(r['date'])).split(',').first, (r['amount'] as num).toDouble())],
                          valueLabel: (v) => Fmt.money(v, s.currency),
                        ),
                      )
                    : AppCard(title: "Today's appointments by status", child: _statusBreakdown(d['appointmentsByStatus'] as Map));
                final right = AppCard(
                  title: 'Next in the queue',
                  actions: [if (s.can('appointment:read')) TextButton(onPressed: () => context.go('/appointments'), child: const Text('View all'))],
                  child: (d['upcomingAppointments'] as List).isEmpty
                      ? const EmptyState('No more appointments waiting today', icon: Icons.event_available_outlined)
                      : Column(
                          children: [
                            for (final a in d['upcomingAppointments'])
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                  child: Text(
                                    '${a['token']}',
                                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                title: Text(a['patient']),
                                subtitle: Text('${Fmt.time(a['time'])} · ${a['doctor']}'),
                                trailing: StatusChip(a['status']),
                              ),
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
            if (hasRevenue) ...[
              const SizedBox(height: 16),
              AppCard(title: "Today's appointments by status", child: _statusBreakdown(d['appointmentsByStatus'] as Map)),
            ],
          ],
        );
      },
    );
  }

  Widget _bannerButton(IconData icon, String label, VoidCallback onTap, {bool primary = false}) => primary
      ? FilledButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label),
          style: FilledButton.styleFrom(backgroundColor: AppColors.yellow, foregroundColor: const Color(0xFF0D2340)),
        )
      : OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white60)),
        );

  Widget _statusBreakdown(Map m) {
    if (m.isEmpty) return const EmptyState('No appointments today');
    final total = m.values.fold<int>(0, (a, b) => a + (b as int));
    return Column(
      children: [
        for (final e in m.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(width: 140, child: Text(Fmt.label(e.key))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (e.value as int) / total,
                      minHeight: 10,
                      backgroundColor: const Color(0xFFEFF3F4),
                      color: StatusChip.colorFor(e.key),
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${e.value}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Top banner: deep navy with yellow for the Admin console, bright blue for staff.
class _DashBanner extends StatelessWidget {
  final bool admin;
  final String title, subtitle;
  final List<Widget> actions;
  const _DashBanner({required this.admin, required this.title, required this.subtitle, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: admin ? const [Color(0xFF0A2350), Color(0xFF0B3570), Color(0xFF1565C0)] : const [Color(0xFF1565C0), Color(0xFF4F8EDB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: admin ? Border.all(color: AppColors.yellow.withValues(alpha: 0.6), width: 1.5) : null,
        boxShadow: const [BoxShadow(color: Color(0x331565C0), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 14,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(16)),
                child: Icon(admin ? Icons.admin_panel_settings_rounded : Icons.space_dashboard_rounded, color: const Color(0xFF0D2340), size: 28),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: Color(0xFFDCE9FB))),
                ],
              ),
            ],
          ),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

/// "N requests waiting" banner on the Admin dashboard (slot requests and patient login requests).
class _RequestsAlert extends StatelessWidget {
  final String url, path, one, many;
  final IconData icon;
  const _RequestsAlert({required this.url, required this.path, required this.one, required this.many, required this.icon});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: api.get(url),
      builder: (context, snap) {
        final n = snap.hasData ? (snap.data['pending'] as num).toInt() : 0;
        if (n == 0) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.yellowSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.yellow),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF8A5E00)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  n == 1 ? one : '$n $many',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF5C3F00)),
                ),
              ),
              FilledButton.icon(
                onPressed: () => context.go(path),
                style: FilledButton.styleFrom(backgroundColor: AppColors.yellow, foregroundColor: const Color(0xFF0D2340)),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Review'),
              ),
            ],
          ),
        );
      },
    );
  }
}
/// Reception dashboard: appointment slot requests sent from the website's "Request a slot" form.
class _SlotRequestsPanel extends StatefulWidget {
  const _SlotRequestsPanel();
  @override
  State<_SlotRequestsPanel> createState() => _SlotRequestsPanelState();
}

class _SlotRequestsPanelState extends State<_SlotRequestsPanel> {
  late Future<dynamic> _list = api.get('/slot-requests');

  void _reload() {
    if (mounted) setState(() => _list = api.get('/slot-requests'));
  }

  @override
  void initState() {
    super.initState();
    requestsTick.addListener(_reload);
  }

  @override
  void dispose() {
    requestsTick.removeListener(_reload);
    super.dispose();
  }

  Future<void> _decide(dynamic r, bool accept) async {
    final note = TextEditingController();
    final res = await showFormDialog(
      context,
      title: accept ? 'Accept request' : 'Reject request',
      saveLabel: accept ? 'Accept' : 'Reject',
      body: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            accept
                ? 'Call ${r['fullName']} on ${r['phone']} to confirm a time, then book it in Appointments.'
                : 'Reject the request from ${r['fullName']}.',
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 12),
          Field(note, accept ? 'Note (e.g. booked with Dr. Perera, 14 Dec 10 AM)' : 'Reason (optional)'),
        ],
      ),
      onSave: () => api.post('/slot-requests/${r['id']}/${accept ? 'accept' : 'reject'}', {'note': note.text.trim()}),
    );
    if (res != null && mounted) {
      showSnack(context, accept ? 'Request accepted' : 'Request rejected');
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: _list,
      builder: (context, snap) {
        final list = snap.hasData ? snap.data as List : const [];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: list.isEmpty ? const Color(0xFFE1EAEB) : AppColors.yellow, width: list.isEmpty ? 1 : 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.event_note_rounded, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      list.isEmpty ? 'Appointment slot requests from the website' : 'Appointment slot requests from the website (${list.length} waiting)',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                  ),
                  TextButton(onPressed: () => context.go('/slot-requests'), child: const Text('View all')),
                  IconButton(tooltip: 'Refresh', onPressed: _reload, icon: const Icon(Icons.refresh, size: 20)),
                ],
              ),
              if (!snap.hasData && !snap.hasError)
                const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator())
              else if (snap.hasError)
                Padding(padding: const EdgeInsets.all(8), child: Text('${snap.error}', style: const TextStyle(color: AppColors.danger)))
              else if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(34, 0, 0, 10),
                  child: Text('No slot requests are waiting.', style: TextStyle(color: AppColors.muted)),
                )
              else
                for (final r in list)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEF2F6)))),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${r['fullName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                '${r['service'] ?? 'Appointment'} · ${r['phone']}${r['email'] == null ? '' : ' · ${r['email']}'} · '
                                '${r['preferredDate'] == null ? 'any day' : Fmt.date(r['preferredDate'])} · sent ${Fmt.dateTime(r['createdAt'])}',
                                style: const TextStyle(color: AppColors.muted, fontSize: 13),
                              ),
                              if ((r['message'] ?? '').toString().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text('"${r['message']}"', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                                ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _decide(r, false),
                              style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: const Text('Reject'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () => _decide(r, true),
                              style: FilledButton.styleFrom(backgroundColor: AppColors.yellow, foregroundColor: const Color(0xFF0D2340)),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text('Accept'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}