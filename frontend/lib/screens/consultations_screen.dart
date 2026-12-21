import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// Doctor workspace: today's queue and recent visits.
class ConsultationsScreen extends StatefulWidget {
  const ConsultationsScreen({super.key});

  @override
  State<ConsultationsScreen> createState() => _ConsultationsScreenState();
}

class _ConsultationsScreenState extends State<ConsultationsScreen> {
  int _v = 0;
  bool? _mine;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    _mine ??= s.role == 'DOCTOR';
    final today = Fmt.iso(DateTime.now());
    return PageBody(
      children: [
        PageHeader(
          'Consultations',
          subtitle: 'Patient queue, visits and medical records',
          actions: [
            FilterChip(label: const Text('Only my patients'), selected: _mine!, onSelected: (v) => setState(() => _mine = v)),
            OutlinedButton.icon(onPressed: () => setState(() => _v++), icon: const Icon(Icons.refresh, size: 18), label: const Text('Refresh')),
          ],
        ),
        AppCard(
          title: "Today's queue",
          child: Loader<dynamic>(
            key: ValueKey('q$_v$_mine'),
            load: () => api.get('/appointments', query: {'from': today, 'to': today, 'mine': _mine}),
            builder: (context, list, _) {
              final waiting = (list as List).where((a) => ['BOOKED', 'CHECKED_IN', 'IN_CONSULTATION'].contains(a['status'])).toList();
              return TableCard(
                columns: const ['Token', 'Time', 'Patient', 'Doctor', 'Reason', 'Status', ''],
                empty: 'Nobody is waiting',
                rows: [
                  for (final a in waiting)
                    DataRow(
                      cells: [
                        DataCell(Text('${a['tokenNo'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        DataCell(Text(Fmt.time(a['startAt']))),
                        DataCell(Text('${Fmt.patientName(a['patient'])} (${a['patient']['age']} yrs)')),
                        DataCell(Text(Fmt.doctorName(a['doctor']))),
                        DataCell(SizedBox(width: 220, child: Text(a['reason'] ?? '', overflow: TextOverflow.ellipsis))),
                        DataCell(StatusChip(a['status'])),
                        DataCell(
                          s.can('emr:write') && a['status'] != 'BOOKED'
                              ? FilledButton.tonal(
                                  onPressed: () async {
                                    final e = await runAction(context, () => api.post('/encounters', {'appointmentId': a['id']}));
                                    if (e != null && context.mounted) context.go('/encounters/${e['id']}');
                                  },
                                  child: Text(a['status'] == 'IN_CONSULTATION' ? 'Continue' : 'Start'),
                                )
                              : Text(a['status'] == 'BOOKED' ? 'Not checked in' : '', style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          title: 'Visits in the last 30 days',
          child: Loader<dynamic>(
            key: ValueKey('e$_v$_mine'),
            load: () => api.get('/encounters', query: {'mine': _mine, 'days': 30}),
            builder: (context, list, _) => TableCard(
              columns: const ['Started', 'Patient', 'Type', 'Doctor', 'Complaint', 'Status'],
              empty: 'No visits yet',
              rows: [
                for (final e in list)
                  DataRow(
                    onSelectChanged: (_) => context.go('/encounters/${e['id']}'),
                    cells: [
                      DataCell(Text(Fmt.dateTime(e['startedAt']))),
                      DataCell(Text('${Fmt.patientName(e['patient'])}\n${e['patient']['mrn']}')),
                      DataCell(Text(e['type'])),
                      DataCell(Text(Fmt.doctorName(e['doctor']))),
                      DataCell(SizedBox(width: 220, child: Text(e['chiefComplaint'] ?? '', overflow: TextOverflow.ellipsis))),
                      DataCell(StatusChip(e['status'])),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
