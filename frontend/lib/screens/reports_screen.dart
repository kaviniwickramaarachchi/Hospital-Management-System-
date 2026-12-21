import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/download.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

const reportTypes = [
  ('patients', 'Patient report', Icons.people_alt_outlined, 'report:patient'),
  ('appointments', 'Appointment report', Icons.event_note_outlined, 'report:appointment'),
  ('revenue', 'Revenue report', Icons.payments_outlined, 'report:revenue'),
  ('pharmacy', 'Pharmacy report', Icons.medication_outlined, 'report:pharmacy'),
  ('laboratory', 'Laboratory report', Icons.biotech_outlined, 'report:lab'),
  ('staff', 'Staff report', Icons.groups_outlined, 'report:staff'),
];

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String? _type;
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final allowed = reportTypes.where((r) => s.can(r.$4)).toList();
    _type ??= allowed.isEmpty ? null : allowed.first.$1;
    return PageBody(
      children: [
        PageHeader(
          'Reports',
          subtitle: 'Choose a report and a date range. Export to CSV for Excel.',
          actions: [
            if (_type != null)
              OutlinedButton.icon(
                onPressed: () => runAction(context, () async {
                  final b = await api.bytes('/reports/$_type', query: {'from': Fmt.iso(_from), 'to': Fmt.iso(_to), 'format': 'csv'});
                  await saveFile(b, '$_type-report-${Fmt.iso(_from)}-to-${Fmt.iso(_to)}.csv', 'text/csv');
                }),
                icon: const Icon(Icons.download, size: 18),
                label: const Text('Export CSV'),
              ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final r in allowed)
              ChoiceChip(avatar: Icon(r.$3, size: 18), label: Text(r.$2), selected: _type == r.$1, onSelected: (_) => setState(() => _type = r.$1)),
          ],
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 200,
                child: DateField(label: 'From', value: _from, onChanged: (d) => setState(() => _from = d)),
              ),
              SizedBox(
                width: 200,
                child: DateField(label: 'To', value: _to, onChanged: (d) => setState(() => _to = d)),
              ),
              for (final p in [
                ('This month', DateTime(DateTime.now().year, DateTime.now().month, 1)),
                ('Last 7 days', DateTime.now().subtract(const Duration(days: 6))),
                ('This year', DateTime(DateTime.now().year, 1, 1)),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextButton(
                    onPressed: () => setState(() {
                      _from = p.$2;
                      _to = DateTime.now();
                    }),
                    child: Text(p.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_type == null)
          const AppCard(child: EmptyState('You do not have access to any reports', icon: Icons.lock_outline))
        else
          Loader<dynamic>(
            key: ValueKey('$_type${Fmt.iso(_from)}${Fmt.iso(_to)}'),
            load: () => api.get('/reports/$_type', query: {'from': Fmt.iso(_from), 'to': Fmt.iso(_to)}),
            builder: (context, r, _) {
              final summary = r['summary'] as Map;
              final cols = List<String>.from(r['columns']);
              String show(dynamic v, String col) {
                if (v is num && (col.contains('Amount') || col.contains('value') || col.contains('Revenue'))) return Fmt.money(v, s.currency);
                return v is String
                    ? Fmt.label(v) == v.replaceAll('_', ' ')
                          ? v
                          : (RegExp(r'^[A-Z_]+$').hasMatch(v) ? Fmt.label(v) : v)
                    : '$v';
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(r['title'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('${Fmt.date(_from.toIso8601String())} – ${Fmt.date(_to.toIso8601String())}', style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 12),
                  ResponsiveGrid(
                    minTileWidth: 200,
                    spacing: 12,
                    children: [
                      for (final e in summary.entries)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.key, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                const SizedBox(height: 4),
                                Text(
                                  e.value is num &&
                                          (e.key.contains('Total collected') ||
                                              e.key.contains('Collected') ||
                                              e.key.contains('Billed') ||
                                              e.key.contains('Outstanding') ||
                                              e.key.contains('value'))
                                      ? Fmt.money(e.value, s.currency)
                                      : '${e.value}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    title: '${(r['rows'] as List).length} rows',
                    child: TableCard(
                      columns: cols,
                      empty: 'No data in this period',
                      rows: [
                        for (final row in r['rows']) DataRow(cells: [for (final c in cols) DataCell(Text(show(row[c], c)))]),
                      ],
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
