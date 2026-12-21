import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key});

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  int _v = 0;

  Future<void> _form([Map? d]) async {
    final depts = await api.get('/departments') as List;
    if (!mounted) return;
    final e = d?['employee'];
    final c = {
      'firstName': TextEditingController(text: e?['firstName'] ?? ''),
      'lastName': TextEditingController(text: e?['lastName'] ?? ''),
      'nic': TextEditingController(text: e?['nic'] ?? ''),
      'phone': TextEditingController(text: e?['phone'] ?? ''),
      'email': TextEditingController(text: e?['email'] ?? ''),
      'specialization': TextEditingController(text: d?['specialization'] ?? ''),
      'licenseNo': TextEditingController(text: d?['licenseNo'] ?? ''),
      'consultationFee': TextEditingController(text: d?['consultationFee']?.toString() ?? ''),
      'username': TextEditingController(),
      'password': TextEditingController(),
    };
    int? dept = d?['department']?['id'];
    bool active = d?['active'] ?? true;
    final r = await showFormDialog(
      context,
      title: d == null ? 'Add doctor' : 'Edit ${d['name']}',
      width: 640,
      body: (ctx, setState) => Column(
        children: [
          Row(
            children: [
              Expanded(child: Field(c['firstName']!, 'First name', required: true)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['lastName']!, 'Last name', required: true)),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Dropdown<int>(
                  label: 'Department',
                  required: true,
                  value: dept,
                  items: [for (final x in depts) (x['id'] as int, x['name'] as String)],
                  onChanged: (v) => setState(() => dept = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Field(c['specialization']!, 'Specialization', required: true)),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['licenseNo']!, 'SLMC registration no.', required: true)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['consultationFee']!, 'Consultation fee', required: true, keyboard: TextInputType.number)),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['phone']!, 'Phone')),
              const SizedBox(width: 12),
              Expanded(child: Field(c['email']!, 'Email')),
            ],
          ),
          Field(c['nic']!, 'NIC'),
          if (d == null) ...[
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('Login account (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
            Row(
              children: [
                Expanded(child: Field(c['username']!, 'Username')),
                const SizedBox(width: 12),
                Expanded(child: Field(c['password']!, 'Temporary password', obscure: true)),
              ],
            ),
          ] else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Accepting appointments'),
              value: active,
              onChanged: (v) => setState(() => active = v),
            ),
        ],
      ),
      onSave: () {
        final body = {
          for (final k in ['firstName', 'lastName', 'nic', 'phone', 'email', 'specialization', 'licenseNo', 'username', 'password']) k: c[k]!.text.trim(),
          'consultationFee': num.parse(c['consultationFee']!.text),
          'departmentId': dept,
          'active': active,
        };
        return d == null ? api.post('/doctors', body) : api.put('/doctors/${d['id']}', body);
      },
    );
    if (r != null) setState(() => _v++);
  }

  Future<void> _schedule(Map d) async {
    final current = await api.get('/doctors/${d['id']}/schedule') as List;
    if (!mounted) return;
    final rows = [
      for (final s in current)
        {
          'day': s['dayOfWeek'] as int,
          'start': TextEditingController(text: s['startTime'].toString().substring(0, 5)),
          'end': TextEditingController(text: s['endTime'].toString().substring(0, 5)),
          'slot': TextEditingController(text: '${s['slotMinutes']}'),
        },
    ];
    final r = await showFormDialog(
      context,
      title: 'Weekly schedule — ${d['name']}',
      width: 640,
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Add one row per clinic session. Times in 24-hour format (e.g. 08:00).', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 12),
          for (final r in rows)
            Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Dropdown<int>(
                    label: 'Day',
                    value: r['day'] as int,
                    items: [for (var i = 0; i < 7; i++) (i + 1, weekdays[i])],
                    onChanged: (v) => setState(() => r['day'] = v!),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Field(r['start'] as TextEditingController, 'Start', required: true, validator: _time)),
                const SizedBox(width: 8),
                Expanded(child: Field(r['end'] as TextEditingController, 'End', required: true, validator: _time)),
                const SizedBox(width: 8),
                SizedBox(width: 90, child: Field(r['slot'] as TextEditingController, 'Slot min', required: true, keyboard: TextInputType.number)),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: IconButton(tooltip: 'Remove', icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => rows.remove(r))),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(
                () => rows.add({
                  'day': 1,
                  'start': TextEditingController(text: '08:00'),
                  'end': TextEditingController(text: '12:00'),
                  'slot': TextEditingController(text: '15'),
                }),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add session'),
            ),
          ),
        ],
      ),
      onSave: () => api.put('/doctors/${d['id']}/schedule', [
        for (final r in rows)
          {
            'dayOfWeek': r['day'],
            'startTime': (r['start'] as TextEditingController).text.trim(),
            'endTime': (r['end'] as TextEditingController).text.trim(),
            'slotMinutes': int.parse((r['slot'] as TextEditingController).text),
          },
      ]),
    );
    if (r != null && mounted) showSnack(context, 'Schedule saved');
  }

  static String? _time(String? v) => RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(v ?? '') ? null : 'HH:mm';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final cur = s.currency;
    return PageBody(
      children: [
        PageHeader(
          'Doctors',
          subtitle: 'Doctor profiles, departments and clinic schedules',
          actions: [if (s.can('doctor:manage')) FilledButton.icon(onPressed: () => _form(), icon: const Icon(Icons.add), label: const Text('Add doctor'))],
        ),
        Loader<dynamic>(
          key: ValueKey(_v),
          load: () => api.get('/doctors', query: {'includeInactive': true}),
          builder: (context, list, _) => ResponsiveGrid(
            minTileWidth: 320,
            children: [
              for (final d in list)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                              child: Text(
                                d['employee']['firstName'][0],
                                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 18),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(d['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                  Text(d['specialization'], style: const TextStyle(color: AppColors.muted)),
                                ],
                              ),
                            ),
                            if (d['active'] != true) const StatusChip('INACTIVE'),
                          ],
                        ),
                        const Divider(height: 24),
                        KeyValue('Department', d['department']['name']),
                        KeyValue('Registration', d['licenseNo']),
                        KeyValue('Fee', Fmt.money(d['consultationFee'], cur)),
                        if (d['employee']['phone'] != null) KeyValue('Phone', d['employee']['phone']),
                        const SizedBox(height: 8),
                        Loader<dynamic>(
                          load: () => api.get('/doctors/${d['id']}/schedule'),
                          builder: (context, sch, _) => Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if ((sch as List).isEmpty) const Text('No clinic schedule', style: TextStyle(color: AppColors.muted)),
                              for (final x in sch)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    '${weekdays[x['dayOfWeek'] - 1]} ${x['startTime'].toString().substring(0, 5)}-${x['endTime'].toString().substring(0, 5)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (s.can('doctor:manage')) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              TextButton.icon(onPressed: () => _form(d), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')),
                              TextButton.icon(
                                onPressed: () => _schedule(d).then((_) => setState(() => _v++)),
                                icon: const Icon(Icons.schedule, size: 18),
                                label: const Text('Schedule'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
