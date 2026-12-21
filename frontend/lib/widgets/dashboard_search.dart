import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';

/// One search result: what it is, a short detail line, and where it opens.
class _Hit {
  final IconData icon;
  final String title, subtitle, path;
  const _Hit(this.icon, this.title, this.subtitle, this.path);
}

/// Search bar shown at the top of the Admin, Staff and Patient dashboards.
/// It only searches what the signed-in user is allowed to see: menu pages, plus patients for
/// staff and admin, or the patient's own appointments, bills, lab tests and medicines.
class DashboardSearchBar extends StatefulWidget {
  final List<(String, IconData, String)> pages;
  const DashboardSearchBar({super.key, required this.pages});

  @override
  State<DashboardSearchBar> createState() => _DashboardSearchBarState();
}

class _DashboardSearchBarState extends State<DashboardSearchBar> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<List<_Hit>> _search(Session s, String q) async {
    final lq = q.toLowerCase();
    bool has(dynamic v) => v != null && '$v'.toLowerCase().contains(lq);
    final hits = <_Hit>[
      for (final p in widget.pages)
        if (p.$1.toLowerCase().contains(lq)) _Hit(p.$2, p.$1, 'Open page', p.$3),
    ];
    if (s.isPatient) {
      final res = await Future.wait([
        api.get('/portal/appointments'),
        api.get('/portal/invoices'),
        api.get('/portal/lab-results'),
        api.get('/portal/prescriptions'),
      ]);
      for (final a in res[0]) {
        if (has(a['doctor']) || has(a['specialization']) || has(a['department']) || has(a['reason'])) {
          hits.add(_Hit(Icons.event_available_rounded, '${a['doctor']}', 'Appointment · ${Fmt.dateTime(a['startAt'])} · ${Fmt.label(a['status'])}', '/portal/appointments'));
        }
      }
      for (final b in res[1]) {
        if (has(b['invoiceNo']) || (b['items'] as List).any((i) => has(i['description']))) {
          hits.add(_Hit(Icons.receipt_long_rounded, 'Bill ${b['invoiceNo']}', '${Fmt.label(b['status'])} · balance ${Fmt.money(b['balance'], s.currency)}', '/portal/bills'));
        }
      }
      for (final o in res[2]) {
        for (final t in o['items']) {
          if (has(t['test']) || has(o['orderNo'])) {
            hits.add(_Hit(Icons.biotech_rounded, '${t['test']}', 'Lab test · ${Fmt.date(o['date'])} · ${t['ready'] == true ? 'Result ready' : 'Awaiting result'}', '/portal/lab'));
          }
        }
      }
      for (final x in res[3]) {
        for (final i in x['items']) {
          if (has(i['medicine']) || has(x['prescriptionNo'])) {
            hits.add(_Hit(Icons.medication_rounded, '${i['medicine']}', 'Prescription ${x['prescriptionNo']} · ${Fmt.date(x['date'])}', '/portal/prescriptions'));
          }
        }
      }
    } else if (s.can('patient:read')) {
      final page = await api.get('/patients', query: {'q': q, 'size': 10});
      for (final p in page['content']) {
        hits.add(_Hit(Icons.person_rounded, Fmt.patientName(p), '${p['mrn']} · ${p['phone'] ?? ''}', '/patients/${p['id']}'));
      }
    }
    return hits;
  }

  void _open(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    final s = context.read<Session>();
    final future = _search(s, q);
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.search_rounded, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(child: Text('Results for "$q"', overflow: TextOverflow.ellipsis)),
          ],
        ),
        content: SizedBox(
          width: 520,
          height: 380,
          child: FutureBuilder<List<_Hit>>(
            future: future,
            builder: (c, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}', style: const TextStyle(color: AppColors.danger)));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final hits = snap.data!;
              if (hits.isEmpty) {
                return const Center(child: Text('Nothing found. Try a different word.', style: TextStyle(color: AppColors.muted)));
              }
              return ListView.separated(
                itemCount: hits.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) => ListTile(
                  leading: CircleAvatar(backgroundColor: AppColors.blueSoft, foregroundColor: AppColors.primary, child: Icon(hits[i].icon, size: 20)),
                  title: Text(hits[i].title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(hits[i].subtitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(c);
                    context.go(hits[i].path);
                  },
                ),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final hint = s.isPatient
        ? 'Search my appointments, bills, lab tests and medicines'
        : (s.can('patient:read') ? 'Search patients by name, patient number, NIC or phone, or a page' : 'Search pages');
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 24, 8, narrow ? 12 : 24, 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: _open,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
              suffixIcon: Padding(
                padding: const EdgeInsets.all(5),
                child: FilledButton(
                  onPressed: () => _open(_q.text),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.yellow,
                    foregroundColor: const Color(0xFF0D2340),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text('Search'),
                ),
              ),
              filled: true,
              fillColor: AppColors.blueSoft,
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
            ),
          ),
        ),
      ),
    );
  }
}
