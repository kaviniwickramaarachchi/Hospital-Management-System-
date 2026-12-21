import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Sections of the hospital (each has its own section administrator).
const sectionLabels = {
  'IT': 'Section 1 - IT Department',
  'MEDICAL': 'Section 2 - Medical and Hospital Staff',
  'ACCOUNTING': 'Section 3 - Accounting Department',
};

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  int _v = 0;
  String _q = '';
  DateTime _date = DateTime.now();
  final Map<int, Map<String, dynamic>> _edits = {};
  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final manage = s.can('staff:manage');
    final tabs = <(String, Widget)>[('Employees', _employees(manage)), if (manage) ('Attendance', _attendance()), ('Leave', _leave(manage))];
    return DefaultTabController(
      length: tabs.length,
      child: PageBody(
        children: [
          PageHeader(
            'Staff',
            subtitle: 'Employees, departments, attendance and leave',
            actions: [
              if (manage) FilledButton.icon(onPressed: () => _employeeForm(), icon: const Icon(Icons.person_add_alt), label: const Text('Register employee')),
              FilledButton.tonalIcon(
                onPressed: () => _applyLeave(manage),
                icon: const Icon(Icons.beach_access_outlined),
                label: Text(manage ? 'Record leave' : 'Apply for leave'),
              ),
            ],
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 1000,
            child: TabBarView(children: [for (final t in tabs) SingleChildScrollView(child: t.$2)]),
          ),
        ],
      ),
    );
  }

  Widget _employees(bool manage) => AppCard(
    title: 'Employees',
    actions: [SearchBox(hint: 'Name, number or designation', onChanged: (v) => setState(() => _q = v))],
    child: Loader<dynamic>(
      key: ValueKey('e$_v$_q'),
      load: () => api.get('/employees', query: {'q': _q}),
      builder: (context, list, _) => TableCard(
        columns: ['No.', 'Name', 'Designation', 'Department', 'Section', 'Phone', 'Joined', 'Status', if (manage) ''],
        rows: [
          for (final e in list)
            DataRow(
              cells: [
                DataCell(Text(e['employeeNo'])),
                DataCell(Text(e['fullName'])),
                DataCell(Text(e['designation'])),
                DataCell(Text(e['department']?['name'] ?? '-')),
                DataCell(Text(sectionLabels[e['section']] ?? '-')),
                DataCell(Text(e['phone'] ?? '')),
                DataCell(Text(Fmt.date(e['joinDate']))),
                DataCell(StatusChip(e['status'])),
                if (manage) DataCell(IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _employeeForm(e))),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _attendance() => AppCard(
    title: 'Attendance — ${Fmt.day(_date)}',
    actions: [
      IconButton(
        tooltip: 'Previous day',
        onPressed: () => setState(() {
          _date = _date.subtract(const Duration(days: 1));
          _edits.clear();
        }),
        icon: const Icon(Icons.chevron_left),
      ),
      IconButton(
        tooltip: 'Next day',
        onPressed: DateUtils.isSameDay(_date, DateTime.now())
            ? null
            : () => setState(() {
                _date = _date.add(const Duration(days: 1));
                _edits.clear();
              }),
        icon: const Icon(Icons.chevron_right),
      ),
      const SizedBox(width: 8),
      FilledButton.icon(onPressed: _saveAttendance, icon: const Icon(Icons.save_outlined, size: 18), label: const Text('Save attendance')),
    ],
    child: Loader<dynamic>(
      key: ValueKey('a$_v${Fmt.iso(_date)}'),
      load: () => api.get('/attendance', query: {'date': Fmt.iso(_date)}),
      builder: (context, rows, _) {
        for (final r in rows) {
          _edits.putIfAbsent(
            r['employee']['id'],
            () => {
              'status': r['status'] ?? 'PRESENT',
              'checkIn': (r['checkIn'] ?? '08:00').toString().substring(0, 5),
              'checkOut': r['checkOut']?.toString().substring(0, 5) ?? '',
              'marked': r['status'] != null,
            },
          );
        }
        return StatefulBuilder(
          builder: (context, setLocal) => TableCard(
            columns: const ['Employee', 'Designation', 'Status', 'Check in', 'Check out', ''],
            rows: [
              for (final r in rows)
                () {
                  final e = _edits[r['employee']['id']]!;
                  return DataRow(
                    cells: [
                      DataCell(Text('${r['employee']['fullName']}\n${r['employee']['employeeNo']}')),
                      DataCell(Text(r['employee']['designation'])),
                      DataCell(
                        DropdownButton<String>(
                          value: e['status'],
                          underline: const SizedBox(),
                          items: [
                            for (final st in ['PRESENT', 'HALF_DAY', 'ABSENT', 'LEAVE']) DropdownMenuItem(value: st, child: StatusChip(st)),
                          ],
                          onChanged: (v) => setLocal(() => e['status'] = v),
                        ),
                      ),
                      DataCell(
                        SizedBox(
                          width: 100,
                          child: TextFormField(
                            initialValue: e['checkIn'],
                            decoration: const InputDecoration(hintText: '08:00'),
                            onChanged: (v) => e['checkIn'] = v,
                          ),
                        ),
                      ),
                      DataCell(
                        SizedBox(
                          width: 100,
                          child: TextFormField(
                            initialValue: e['checkOut'],
                            decoration: const InputDecoration(hintText: '17:00'),
                            onChanged: (v) => e['checkOut'] = v,
                          ),
                        ),
                      ),
                      DataCell(
                        e['marked'] == true
                            ? const Icon(Icons.check, color: AppColors.success, size: 18)
                            : (r['onApprovedLeave'] == true
                                  ? const Text('On leave', style: TextStyle(fontSize: 12))
                                  : const Text('Not marked', style: TextStyle(fontSize: 12, color: AppColors.muted))),
                      ),
                    ],
                  );
                }(),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _saveAttendance() async {
    String? t(String? v) => v == null || v.trim().isEmpty ? null : (v.trim().length == 5 ? '${v.trim()}:00' : v.trim());
    final timeOk = RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$');
    for (final e in _edits.values) {
      for (final v in [e['checkIn'], e['checkOut']]) {
        if (v != null && v.toString().trim().isNotEmpty && !timeOk.hasMatch(v.toString().trim())) {
          showSnack(context, 'Times must look like 08:30 or 17:00 (24-hour). "$v" is not valid.', error: true);
          return;
        }
      }
    }
    final entries = [
      for (final e in _edits.entries)
        {
          'employeeId': e.key,
          'status': e.value['status'],
          'checkIn': e.value['status'] == 'PRESENT' || e.value['status'] == 'HALF_DAY' ? t(e.value['checkIn']) : null,
          'checkOut': e.value['status'] == 'PRESENT' || e.value['status'] == 'HALF_DAY' ? t(e.value['checkOut']) : null,
        },
    ];
    final r = await runAction(
      context,
      () => api.post('/attendance', {'date': Fmt.iso(_date), 'entries': entries}),
      success: 'Attendance saved for ${entries.length} employees',
    );
    if (r != null) {
      _edits.clear();
      _refresh();
    }
  }

  Widget _leave(bool manage) => AppCard(
    title: manage ? 'Leave requests' : 'My leave requests',
    child: Loader<dynamic>(
      key: ValueKey('l$_v'),
      load: () => api.get('/leave-requests'),
      builder: (context, list, _) => TableCard(
        columns: ['Employee', 'Type', 'From', 'To', 'Days', 'Reason', 'Status', if (manage) ''],
        empty: 'No leave requests',
        rows: [
          for (final l in list)
            DataRow(
              cells: [
                DataCell(Text(l['employee']['fullName'])),
                DataCell(Text(Fmt.label(l['type']))),
                DataCell(Text(Fmt.date(l['fromDate']))),
                DataCell(Text(Fmt.date(l['toDate']))),
                DataCell(Text('${DateTime.parse(l['toDate']).difference(DateTime.parse(l['fromDate'])).inDays + 1}')),
                DataCell(SizedBox(width: 180, child: Text(l['reason'] ?? '', overflow: TextOverflow.ellipsis))),
                DataCell(StatusChip(l['status'])),
                if (manage)
                  DataCell(
                    l['status'] != 'PENDING'
                        ? Text(l['decidedBy'] ?? '', style: const TextStyle(fontSize: 12))
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(onPressed: () => _decide(l, 'APPROVED'), child: const Text('Approve')),
                              TextButton(
                                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                                onPressed: () => _decide(l, 'REJECTED'),
                                child: const Text('Reject'),
                              ),
                            ],
                          ),
                  ),
              ],
            ),
        ],
      ),
    ),
  );

  Future<void> _decide(Map l, String status) async {
    if (await runAction(
          context,
          () => api.patch('/leave-requests/${l['id']}/decision', {'status': status}),
          success: 'Leave ${Fmt.label(status).toLowerCase()}',
        ) !=
        null) {
      _refresh();
    }
  }

  Future<void> _applyLeave(bool manage) async {
    final employees = manage ? await api.get('/employees') as List : const [];
    if (!mounted) return;
    int? emp;
    String type = 'ANNUAL';
    DateTime? from, to;
    final reason = TextEditingController();
    final r = await showFormDialog(
      context,
      title: manage ? 'Record leave' : 'Apply for leave',
      body: (ctx, setState) => Column(
        children: [
          if (manage)
            Dropdown<int>(
              label: 'Employee',
              required: true,
              value: emp,
              items: [for (final e in employees) (e['id'] as int, '${e['fullName']} (${e['employeeNo']})')],
              onChanged: (v) => setState(() => emp = v),
            ),
          Dropdown<String>(
            label: 'Leave type',
            value: type,
            items: const [('ANNUAL', 'Annual'), ('CASUAL', 'Casual'), ('SICK', 'Sick'), ('MATERNITY', 'Maternity'), ('NO_PAY', 'No pay')],
            onChanged: (v) => setState(() => type = v!),
          ),
          Row(
            children: [
              Expanded(
                child: DateField(label: 'From', required: true, value: from, onChanged: (d) => setState(() => from = d)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DateField(label: 'To', required: true, value: to, first: from, onChanged: (d) => setState(() => to = d)),
              ),
            ],
          ),
          Field(reason, 'Reason', maxLines: 2),
        ],
      ),
      onSave: () => api.post('/leave-requests', {'employeeId': emp, 'type': type, 'fromDate': Fmt.iso(from!), 'toDate': Fmt.iso(to!), 'reason': reason.text}),
    );
    if (r != null && mounted) {
      showSnack(context, 'Leave request submitted');
      _refresh();
    }
  }

  Future<void> _employeeForm([Map? e]) async {
    final depts = await api.get('/departments') as List;
    if (!mounted) return;
    final c = {
      for (final k in ['firstName', 'lastName', 'nic', 'phone', 'email', 'designation', 'salary']) k: TextEditingController(text: e?[k]?.toString() ?? ''),
    };
    int? dept = e?['department']?['id'];
    DateTime? join = Fmt.parse(e?['joinDate']) ?? DateTime.now();
    String status = e?['status'] ?? 'ACTIVE';
    String? section = e?['section'];
    final superAdmin = context.read<Session>().isAdmin;
    final r = await showFormDialog(
      context,
      title: e == null ? 'Register employee' : 'Edit ${e['fullName']}',
      width: 620,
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
              Expanded(child: Field(c['designation']!, 'Designation', required: true)),
              const SizedBox(width: 12),
              Expanded(
                child: Dropdown<int>(
                  label: 'Department',
                  value: dept,
                  items: [for (final d in depts) (d['id'] as int, d['name'] as String)],
                  onChanged: (v) => setState(() => dept = v),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['nic']!, 'NIC')),
              const SizedBox(width: 12),
              Expanded(child: Field(c['phone']!, 'Phone')),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['email']!, 'Email')),
              const SizedBox(width: 12),
              Expanded(child: Field(c['salary']!, 'Basic salary', keyboard: TextInputType.number)),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: DateField(label: 'Join date', value: join, onChanged: (d) => setState(() => join = d)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Dropdown<String>(
                  label: 'Status',
                  value: status,
                  items: const [('ACTIVE', 'Active'), ('ON_LEAVE', 'On leave'), ('RESIGNED', 'Resigned')],
                  onChanged: (v) => setState(() => status = v!),
                ),
              ),
            ],
          ),
          // Only the Super Administrator places people in a section; a section administrator adds to their own section
          if (superAdmin)
            Dropdown<String>(
              label: 'Section',
              value: section,
              items: [for (final s in sectionLabels.entries) (s.key, s.value)],
              onChanged: (v) => setState(() => section = v),
            ),
        ],
      ),
      onSave: () {
        final body = {
          for (final k in ['firstName', 'lastName', 'nic', 'phone', 'email', 'designation']) k: c[k]!.text.trim().isEmpty ? null : c[k]!.text.trim(),
          'salary': num.tryParse(c['salary']!.text),
          'departmentId': dept,
          'joinDate': join == null ? null : Fmt.iso(join!),
          'status': status,
          'section': section,
        };
        return e == null ? api.post('/employees', body) : api.put('/employees/${e['id']}', body);
      },
    );
    if (r != null) _refresh();
  }
}
