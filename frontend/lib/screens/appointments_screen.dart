import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Picks a free slot for a doctor on a date.
class SlotPicker extends StatelessWidget {
  final int? doctorId;
  final DateTime date;
  final String? selected;
  final ValueChanged<String> onSelected;
  const SlotPicker({super.key, required this.doctorId, required this.date, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    if (doctorId == null) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('Choose a doctor to see free times', style: TextStyle(color: AppColors.muted)),
      );
    }
    return Loader<dynamic>(
      key: ValueKey('$doctorId-${Fmt.iso(date)}'),
      load: () => api.get('/doctors/$doctorId/slots', query: {'date': Fmt.iso(date)}),
      builder: (context, slots, _) {
        if ((slots as List).isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Text('The doctor has no clinic on this day', style: TextStyle(color: AppColors.muted)),
          );
        }
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final sl in slots)
              ChoiceChip(
                label: Text(Fmt.time(sl['start'])),
                selected: selected == sl['start'],
                onSelected: sl['available'] ? (_) => onSelected(sl['start']) : null,
                showCheckmark: false,
              ),
          ],
        );
      },
    );
  }
}

Future<dynamic> showBookingDialog(BuildContext context, {Map<String, dynamic>? patient, DateTime? date}) async {
  final doctors = await api.get('/doctors') as List;
  if (!context.mounted) return null;
  Map<String, dynamic>? p = patient;
  int? doctorId;
  DateTime d = date ?? DateTime.now();
  String? slot;
  final reason = TextEditingController();
  return showFormDialog(
    context,
    title: 'Book appointment',
    width: 620,
    saveLabel: 'Book',
    body: (ctx, setState) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (patient == null) PatientPicker(onSelected: (v) => p = v) else KeyValue('Patient', '${Fmt.patientName(patient)} (${patient['mrn']})'),
        Dropdown<int>(
          label: 'Doctor',
          required: true,
          value: doctorId,
          items: [for (final doc in doctors) (doc['id'] as int, '${doc['name']} — ${doc['specialization']} (${doc['department']['name']})')],
          onChanged: (v) => setState(() {
            doctorId = v;
            slot = null;
          }),
        ),
        DateField(
          label: 'Date',
          value: d,
          first: DateTime.now().subtract(const Duration(days: 1)),
          onChanged: (v) => setState(() {
            d = v;
            slot = null;
          }),
        ),
        const Text('Available times', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SlotPicker(doctorId: doctorId, date: d, selected: slot, onSelected: (v) => setState(() => slot = v)),
        const SizedBox(height: 14),
        Field(reason, 'Reason for visit'),
      ],
    ),
    onSave: () async {
      if (p == null) throw ApiError(400, 'Select a patient');
      if (slot == null) throw ApiError(400, 'Select a time slot');
      return api.post('/appointments', {'patientId': p!['id'], 'doctorId': doctorId, 'startAt': slot, 'reason': reason.text});
    },
  ).then((r) {
    if (r != null && context.mounted) showSnack(context, 'Appointment booked. Token no. ${r['tokenNo']}');
    return r;
  });
}

Future<dynamic> showRescheduleDialog(BuildContext context, Map a) async {
  DateTime d = DateTime.parse(a['startAt']);
  String? slot;
  return showFormDialog(
    context,
    title: 'Reschedule appointment',
    width: 600,
    saveLabel: 'Reschedule',
    body: (ctx, setState) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyValue('Patient', Fmt.patientName(a['patient'])),
        KeyValue('Current time', '${Fmt.dateTime(a['startAt'])} with ${Fmt.doctorName(a['doctor'])}'),
        DateField(
          label: 'New date',
          value: d,
          first: DateTime.now().subtract(const Duration(days: 1)),
          onChanged: (v) => setState(() {
            d = v;
            slot = null;
          }),
        ),
        SlotPicker(doctorId: a['doctor']['id'], date: d, selected: slot, onSelected: (v) => setState(() => slot = v)),
      ],
    ),
    onSave: () async {
      if (slot == null) throw ApiError(400, 'Select a new time');
      return api.patch('/appointments/${a['id']}/reschedule', {'startAt': slot});
    },
  );
}

Future<dynamic> showCancelDialog(BuildContext context, Map a) {
  final reason = TextEditingController();
  return showFormDialog(
    context,
    title: 'Cancel appointment',
    saveLabel: 'Cancel appointment',
    body: (ctx, setState) => Column(
      children: [KeyValue('Patient', Fmt.patientName(a['patient'])), KeyValue('Time', Fmt.dateTime(a['startAt'])), Field(reason, 'Reason', required: true)],
    ),
    onSave: () => api.patch('/appointments/${a['id']}/cancel', {'reason': reason.text}),
  );
}

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  DateTime _date = DateTime.now();
  int? _doctorId;
  bool _calendar = false;
  bool? _mine;
  int _v = 0;

  DateTime get _weekStart => DateTime(_date.year, _date.month, _date.day).subtract(Duration(days: _date.weekday - 1));

  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    _mine ??= s.role == 'DOCTOR';
    final from = _calendar ? _weekStart : _date;
    final to = _calendar ? _weekStart.add(const Duration(days: 6)) : _date;
    return PageBody(
      children: [
        PageHeader(
          'Appointments',
          subtitle: _calendar ? 'Week of ${Fmt.date(_weekStart.toIso8601String())}' : Fmt.day(_date),
          actions: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.view_list_outlined), label: Text('Day list')),
                ButtonSegment(value: true, icon: Icon(Icons.calendar_view_week_outlined), label: Text('Calendar')),
              ],
              selected: {_calendar},
              onSelectionChanged: (v) => setState(() => _calendar = v.first),
            ),
            if (s.can('appointment:write'))
              FilledButton.icon(
                onPressed: () async {
                  if (await showBookingDialog(context, date: _date) != null) _refresh();
                },
                icon: const Icon(Icons.add),
                label: const Text('Book appointment'),
              ),
          ],
        ),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton.outlined(
                tooltip: 'Previous',
                onPressed: () => setState(() => _date = _date.subtract(Duration(days: _calendar ? 7 : 1))),
                icon: const Icon(Icons.chevron_left),
              ),
              OutlinedButton(onPressed: () => setState(() => _date = DateTime.now()), child: const Text('Today')),
              IconButton.outlined(
                tooltip: 'Next',
                onPressed: () => setState(() => _date = _date.add(Duration(days: _calendar ? 7 : 1))),
                icon: const Icon(Icons.chevron_right),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (d != null) setState(() => _date = d);
                },
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(Fmt.date(_date.toIso8601String())),
              ),
              if (s.role == 'DOCTOR')
                FilterChip(label: const Text('Only my patients'), selected: _mine!, onSelected: (v) => setState(() => _mine = v))
              else
                SizedBox(
                  width: 300,
                  child: Loader<dynamic>(
                    load: () => api.get('/doctors'),
                    builder: (context, docs, _) => DropdownButtonFormField<int?>(
                      initialValue: _doctorId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Doctor'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('All doctors')),
                        for (final d in docs) DropdownMenuItem(value: d['id'] as int, child: Text(d['name'])),
                      ],
                      onChanged: (v) => setState(() => _doctorId = v),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Loader<dynamic>(
          key: ValueKey('$_v-${Fmt.iso(from)}-${Fmt.iso(to)}-$_doctorId-$_mine'),
          load: () => api.get('/appointments', query: {'from': Fmt.iso(from), 'to': Fmt.iso(to), 'doctorId': _doctorId, 'mine': _mine}),
          builder: (context, list, _) => _calendar ? _week(context, list as List) : _day(context, list as List, s),
        ),
      ],
    );
  }

  Widget _day(BuildContext context, List list, Session s) {
    return AppCard(
      title: '${list.length} appointment${list.length == 1 ? '' : 's'}',
      child: TableCard(
        columns: const ['Time', 'Token', 'Patient', 'Doctor', 'Reason', 'Status', 'Actions'],
        empty: 'No appointments on this day',
        rows: [
          for (final a in list)
            DataRow(
              cells: [
                DataCell(Text(Fmt.time(a['startAt']), style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Text('${a['tokenNo'] ?? '-'}')),
                DataCell(
                  InkWell(
                    onTap: s.can('patient:read') ? () => context.go('/patients/${a['patient']['id']}') : null,
                    child: Text('${Fmt.patientName(a['patient'])}\n${a['patient']['mrn']}', style: const TextStyle(height: 1.3)),
                  ),
                ),
                DataCell(Text(Fmt.doctorName(a['doctor']))),
                DataCell(SizedBox(width: 200, child: Text(a['reason'] ?? '', overflow: TextOverflow.ellipsis))),
                DataCell(StatusChip(a['status'])),
                DataCell(_actions(context, a, s)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _actions(BuildContext context, Map a, Session s) {
    final st = a['status'];
    final open = st == 'BOOKED' || st == 'CHECKED_IN';
    Future<void> status(String to) async {
      if (await runAction(context, () => api.patch('/appointments/${a['id']}/status', {'status': to}), success: 'Marked ${Fmt.label(to).toLowerCase()}') !=
          null) {
        _refresh();
      }
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (st == 'BOOKED' && s.can('appointment:write')) TextButton(onPressed: () => status('CHECKED_IN'), child: const Text('Check in')),
        if ((st == 'CHECKED_IN' || st == 'IN_CONSULTATION') && s.can('emr:write'))
          FilledButton.tonal(
            onPressed: () async {
              final e = await runAction(context, () => api.post('/encounters', {'appointmentId': a['id']}));
              if (e != null && context.mounted) context.go('/encounters/${e['id']}');
            },
            child: Text(st == 'IN_CONSULTATION' ? 'Open visit' : 'Start consultation'),
          ),
        if (open && s.can('appointment:write'))
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (v) async {
              dynamic r;
              if (v == 'reschedule') {
                r = await showRescheduleDialog(context, a);
              } else if (v == 'cancel') {
                r = await showCancelDialog(context, a);
              } else {
                final ok = await confirm(context, 'Mark as no-show?', '${Fmt.patientName(a['patient'])} did not attend.');
                if (!ok || !context.mounted) return;
                r = await runAction(context, () => api.patch('/appointments/${a['id']}/status', {'status': 'NO_SHOW'}));
              }
              if (r != null) {
                if (context.mounted) {
                  showSnack(context, switch (v) {
                    'reschedule' => 'Appointment rescheduled',
                    'cancel' => 'Appointment cancelled',
                    _ => 'Marked as no-show',
                  });
                }
                _refresh();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
              PopupMenuItem(value: 'noshow', child: Text('Mark no-show')),
              PopupMenuItem(value: 'cancel', child: Text('Cancel appointment')),
            ],
          ),
      ],
    );
  }

  Widget _week(BuildContext context, List list) {
    final days = [for (var i = 0; i < 7; i++) _weekStart.add(Duration(days: i))];
    final today = DateTime.now();
    return LayoutBuilder(
      builder: (context, c) {
        final colW = (c.maxWidth / 7).clamp(150.0, 400.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final d in days)
                SizedBox(
                  width: colW,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Card(
                      color: DateUtils.isSameDay(d, today) ? const Color(0xFFE8F1FD) : Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              onTap: () => setState(() {
                                _date = d;
                                _calendar = false;
                              }),
                              child: Text(Fmt.day(d), style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(height: 8),
                            ...() {
                              final items = list.where((a) => DateUtils.isSameDay(DateTime.parse(a['startAt']), d)).toList();
                              if (items.isEmpty) return [const Text('—', style: TextStyle(color: AppColors.muted))];
                              return [
                                for (final a in items)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: StatusChip.colorFor(a['status']).withValues(alpha: 0.08),
                                      border: Border(left: BorderSide(color: StatusChip.colorFor(a['status']), width: 3)),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(Fmt.time(a['startAt']), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                        Text(Fmt.patientName(a['patient']), style: const TextStyle(fontSize: 13)),
                                        Text(Fmt.doctorName(a['doctor']), style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                                      ],
                                    ),
                                  ),
                              ];
                            }(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
