import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'shell.dart' show roleLabel;

const permissionLabels = {
  'user:manage': 'Manage users and roles',
  'audit:read': 'View audit log',
  'department:manage': 'Manage departments, wards and beds',
  'patient:read': 'View patients',
  'patient:write': 'Register and edit patients',
  'doctor:manage': 'Manage doctors and schedules',
  'appointment:read': 'View appointments',
  'appointment:write': 'Book, reschedule and cancel appointments',
  'admission:read': 'View inpatients and beds',
  'admission:write': 'Admit, transfer and discharge',
  'emr:read': 'View medical records',
  'emr:write': 'Write diagnoses, prescriptions and notes',
  'vitals:write': 'Record vitals',
  'lab:order': 'Request lab tests',
  'lab:read': 'View lab orders and results',
  'lab:process': 'Collect samples, enter and verify results',
  'lab:manage': 'Manage lab test catalogue',
  'pharmacy:read': 'View pharmacy',
  'pharmacy:manage': 'Dispense and manage stock',
  'billing:read': 'View invoices',
  'billing:write': 'Create bills and record payments',
  'staff:read': 'View staff, apply for leave',
  'staff:manage': 'Manage employees, attendance and leave',
  'report:patient': 'Patient reports',
  'report:appointment': 'Appointment reports',
  'report:revenue': 'Revenue reports',
  'report:pharmacy': 'Pharmacy reports',
  'report:lab': 'Laboratory reports',
  'report:staff': 'Staff reports',
  'recruit:manage': 'Recruitment: vacancies, CVs, interviews, hiring',
};

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _v = 0;
  String _auditUser = '';
  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final tabs = <(String, Widget)>[
      if (s.can('user:manage')) ('Users', _users(s)),
      if (s.isAdmin) ('Roles & permissions', _roles()),
      if (s.can('department:manage')) ('Departments', _departments()),
      if (s.can('department:manage')) ('Wards & beds', _wards(s)),
      if (s.can('audit:read')) ('Audit log', _audit()),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: PageBody(
        children: [
          PageHeader(
            s.isAdmin ? 'Administration' : roleLabel(s.role),
            subtitle: s.isAdmin
                ? 'Super Administrator: user accounts by department, access control, hospital setup and audit trail'
                : 'User accounts of your section. Staff and recruitment are in the menu.',
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 1100,
            child: TabBarView(children: [for (final t in tabs) SingleChildScrollView(child: t.$2)]),
          ),
        ],
      ),
    );
  }

  // ───── Users, shown in separate sections per department ─────
  static const _adminRoles = ['ADMIN', 'IT_ADMIN', 'MEDICAL_ADMIN', 'ACCOUNTS_ADMIN'];

  Widget _users(Session s) => Loader<dynamic>(
    key: ValueKey('u$_v'),
    load: () async => [await api.get('/users'), await api.get('/sections')],
    builder: (context, data, _) {
      final users = List<Map>.from(data[0]);
      final info = Map<String, dynamic>.from(data[1]);
      final superAdmin = info['superAdmin'] == true;
      final shown = <int>{};
      List<Map> take(bool Function(String role) test) {
        final l = users.where((u) => !shown.contains(u['id']) && test(u['role']['name'])).toList();
        shown.addAll(l.map((u) => u['id'] as int));
        return l;
      }

      final cards = <Widget>[];
      if (superAdmin) {
        cards.add(_userGroup(
          title: 'Main Administrator (Super Admin)',
          subtitle: 'Full access to the entire system. Manages every department and all section administrators.',
          icon: Icons.shield_outlined,
          users: take((r) => r == 'ADMIN'),
          roles: const ['ADMIN'],
          canManage: true,
        ));
      }
      for (final sec in info['sections']) {
        final roles = List<String>.from(sec['roles']);
        final adminRole = sec['adminRole'] as String?;
        final list = take((r) => roles.contains(r) || r == adminRole);
        list.sort((a, b) => (a['role']['name'] == adminRole ? 0 : 1).compareTo(b['role']['name'] == adminRole ? 0 : 1));
        cards.add(_userGroup(
          title: sec['title'],
          subtitle: 'Section administrator: ${roleLabel(adminRole ?? '')}. Members: ${roles.map(roleLabel).join(', ')}.',
          icon: switch (sec['key']) { 'IT' => Icons.computer_rounded, 'MEDICAL' => Icons.local_hospital_outlined, _ => Icons.account_balance_outlined },
          users: list,
          roles: [if (superAdmin && adminRole != null && !roles.contains(adminRole)) adminRole, ...roles],
          canManage: true,
          adminRole: adminRole,
        ));
      }
      if (superAdmin) {
        cards.add(_userGroup(
          title: 'Patient Management',
          subtitle: 'One dedicated person handles patient records, patient login requests and appointment slot requests.',
          icon: Icons.personal_injury_outlined,
          users: take((r) => r == 'PATIENT_MANAGER'),
          roles: const ['PATIENT_MANAGER'],
          canManage: true,
        ));
        final patients = take((r) => r == 'PATIENT');
        final other = take((_) => true);
        if (other.isNotEmpty) {
          cards.add(_userGroup(title: 'Other accounts', subtitle: 'Accounts whose role is not in a section.', icon: Icons.person_outline, users: other, roles: const [], canManage: true));
        }
        cards.add(_userGroup(
          title: 'Patient portal logins',
          subtitle: 'Created from a patient record or an approved login request.',
          icon: Icons.badge_outlined,
          users: patients,
          roles: const [],
          canManage: true,
        ));
      }
      return Column(children: [for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: 16), child: c)]);
    },
  );

  Widget _userGroup({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Map> users,
    required List<String> roles,
    required bool canManage,
    String? adminRole,
  }) {
    final s = context.read<Session>();
    bool manageable(Map u) => s.isAdmin || !_adminRoles.contains(u['role']['name']);
    return AppCard(
      title: '$title  (${users.length})',
      actions: [
        if (roles.isNotEmpty && roles.any((r) => s.isAdmin || !_adminRoles.contains(r)))
          FilledButton.tonalIcon(
            onPressed: () => _userForm(null, roles.where((r) => s.isAdmin || !_adminRoles.contains(r)).toList()),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Add user'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(subtitle, style: const TextStyle(color: AppColors.muted))),
            ],
          ),
          const SizedBox(height: 10),
          if (users.isEmpty)
            const Padding(padding: EdgeInsets.all(12), child: Text('No users yet', style: TextStyle(color: AppColors.muted)))
          else
            TableCard(
              columns: const ['Username', 'Name', 'Role', 'Employee', 'Contact', 'Last login', 'Status', ''],
              rows: [
                for (final u in users)
                  DataRow(
                    cells: [
                      DataCell(Text(u['username'], style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text(u['fullName'] ?? '')),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(roleLabel(u['role']['name'])),
                          if (u['role']['name'] == adminRole) ...[const SizedBox(width: 6), const StatusChip('SECTION ADMIN')],
                        ],
                      )),
                      DataCell(Text(u['employee'] == null
                          ? '-'
                          : '${u['employee']['employeeNo']} · ${u['employee']['designation']}${u['employee']['department'] != null ? ' · ${u['employee']['department']['name']}' : ''}')),
                      DataCell(Text(u['employee'] == null
                          ? '-'
                          : [u['employee']['phone'], u['employee']['email']].where((x) => x != null && '$x'.isNotEmpty).join('\n'))),
                      DataCell(Text(Fmt.dateTime(u['lastLoginAt']))),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StatusChip(u['active'] == true ? 'ACTIVE' : 'INACTIVE'),
                            if (u['lockedUntil'] != null && DateTime.parse(u['lockedUntil']).isAfter(DateTime.now())) ...[
                              const SizedBox(width: 6),
                              const StatusChip('LOCKED'),
                            ],
                          ],
                        ),
                      ),
                      DataCell(
                        !canManage || !manageable(u)
                            ? const Tooltip(message: 'Managed by the Super Administrator', child: Icon(Icons.lock_outline, size: 18, color: AppColors.muted))
                            : PopupMenuButton<String>(
                                onSelected: (v) async {
                                  if (v == 'edit') return _userForm(u, roles.isEmpty ? [u['role']['name']] : roles.where((r) => s.isAdmin || !_adminRoles.contains(r)).toList());
                                  if (v == 'reset') return _resetPassword(u);
                                  if (await runAction(context, () => api.post('/users/${u['id']}/unlock'), success: 'Account unlocked') != null) _refresh();
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Edit / change role')),
                                  PopupMenuItem(value: 'reset', child: Text('Reset password')),
                                  PopupMenuItem(value: 'unlock', child: Text('Unlock account')),
                                ],
                              ),
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
  Future<void> _userForm(Map? u, [List<String>? allowedRoles]) async {
    final roles = (await api.get('/roles') as List).where((r) => allowedRoles == null || allowedRoles.contains(r['name']) || r['id'] == u?['role']?['id']).toList();
    final employees = await api.get('/employees') as List;
    if (!mounted) return;
    final username = TextEditingController(text: u?['username'] ?? '');
    final name = TextEditingController(text: u?['fullName'] ?? '');
    final password = TextEditingController();
    int? role = u?['role']?['id'] ?? (roles.length == 1 ? roles.first['id'] : null);
    int? emp = u?['employee']?['id'];
    bool active = u?['active'] ?? true;
    final r = await showFormDialog(
      context,
      title: u == null ? 'Add user' : 'Edit ${u['username']}',
      body: (ctx, setState) => Column(
        children: [
          Dropdown<int>(
            label: 'Linked employee (optional)',
            value: emp,
            items: [for (final e in employees) (e['id'] as int, '${e['fullName']} · ${e['designation']}')],
            onChanged: (v) => setState(() {
              emp = v;
              final e = employees.firstWhere((x) => x['id'] == v);
              if (name.text.isEmpty) name.text = e['fullName'];
            }),
          ),
          Field(name, 'Full name', required: true),
          Field(username, 'Username', required: true),
          Dropdown<int>(
            label: 'Role',
            required: true,
            value: role,
            items: [for (final r in roles) (r['id'] as int, roleLabel(r['name']))],
            onChanged: (v) => setState(() => role = v),
          ),
          if (u == null) Field(password, 'Temporary password', required: true, obscure: true, hint: 'User must change it at first login'),
          if (u != null)
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Account active'), value: active, onChanged: (v) => setState(() => active = v)),
        ],
      ),
      onSave: () {
        final body = {
          'username': username.text.trim(),
          'fullName': name.text.trim(),
          'roleId': role,
          'employeeId': emp,
          'password': password.text,
          'active': active,
        };
        return u == null ? api.post('/users', body) : api.put('/users/${u['id']}', body);
      },
    );
    if (r != null) _refresh();
  }

  Future<void> _resetPassword(Map u) async {
    final pw = TextEditingController();
    final r = await showFormDialog(
      context,
      title: 'Reset password for ${u['username']}',
      saveLabel: 'Reset',
      body: (ctx, setState) => Column(
        children: [
          Field(pw, 'New temporary password', required: true, obscure: true),
          const Text(
            'The user must choose a new password at next login. Their open sessions are signed out.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
      onSave: () => api.post('/users/${u['id']}/reset-password', {'newPassword': pw.text}).then((_) => true),
    );
    if (r != null && mounted) showSnack(context, 'Password reset');
  }

  // ───── Roles ─────
  Widget _roles() => Loader<dynamic>(
    key: ValueKey('r$_v'),
    load: () => api.get('/roles'),
    builder: (context, roles, _) => Column(
      children: [
        for (final r in roles)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              title: roleLabel(r['name']),
              actions: [
                if (r['name'] != 'ADMIN')
                  TextButton.icon(onPressed: () => _editRole(r), icon: const Icon(Icons.tune, size: 18), label: const Text('Edit permissions')),
              ],
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in (List<String>.from(r['permissions'])..sort()))
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(permissionLabels[p] ?? p, style: const TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Future<void> _editRole(Map r) async {
    final selected = Set<String>.from(r['permissions']);
    final res = await showFormDialog(
      context,
      title: 'Permissions — ${roleLabel(r['name'])}',
      width: 620,
      body: (ctx, setState) => Column(
        children: [
          for (final e in permissionLabels.entries)
            CheckboxListTile(
              dense: true,
              value: selected.contains(e.key),
              title: Text(e.value),
              subtitle: Text(e.key),
              onChanged: (v) => setState(() => v! ? selected.add(e.key) : selected.remove(e.key)),
            ),
        ],
      ),
      onSave: () => api.put('/roles/${r['id']}/permissions', {'permissions': selected.toList()}),
    );
    if (res != null && mounted) {
      showSnack(context, 'Saved. Users get the new permissions at their next sign-in.');
      _refresh();
    }
  }

  // ───── Departments ─────
  Widget _departments() => AppCard(
    title: 'Departments',
    actions: [FilledButton.tonalIcon(onPressed: () => _deptForm(), icon: const Icon(Icons.add), label: const Text('Add department'))],
    child: Loader<dynamic>(
      key: ValueKey('d$_v'),
      load: () => api.get('/departments'),
      builder: (context, list, _) => TableCard(
        columns: const ['Code', 'Name', 'Description', ''],
        rows: [
          for (final d in list)
            DataRow(
              cells: [
                DataCell(Text(d['code'], style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Text(d['name'])),
                DataCell(Text(d['description'] ?? '')),
                DataCell(IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _deptForm(d))),
              ],
            ),
        ],
      ),
    ),
  );

  Future<void> _deptForm([Map? d]) async {
    final code = TextEditingController(text: d?['code'] ?? '');
    final name = TextEditingController(text: d?['name'] ?? '');
    final desc = TextEditingController(text: d?['description'] ?? '');
    final r = await showFormDialog(
      context,
      title: d == null ? 'Add department' : 'Edit ${d['name']}',
      body: (ctx, setState) => Column(children: [Field(code, 'Code', required: true), Field(name, 'Name', required: true), Field(desc, 'Description')]),
      onSave: () {
        final body = {'code': code.text, 'name': name.text, 'description': desc.text};
        return d == null ? api.post('/departments', body) : api.put('/departments/${d['id']}', body);
      },
    );
    if (r != null) _refresh();
  }

  // ───── Wards ─────
  Widget _wards(Session s) => AppCard(
    title: 'Wards',
    actions: [FilledButton.tonalIcon(onPressed: () => _wardForm(), icon: const Icon(Icons.add), label: const Text('Add ward'))],
    child: Loader<dynamic>(
      key: ValueKey('w$_v'),
      load: () => api.get('/wards'),
      builder: (context, list, _) => TableCard(
        columns: const ['Ward', 'Type', 'Department', 'Daily rate', 'Beds', 'Free', ''],
        rows: [
          for (final w in list)
            DataRow(
              cells: [
                DataCell(Text(w['name'], style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Text(Fmt.label(w['type']))),
                DataCell(Text(w['department']?['name'] ?? '-')),
                DataCell(Text(Fmt.money(w['dailyRate'], s.currency))),
                DataCell(Text('${w['totalBeds']}')),
                DataCell(Text('${w['availableBeds']}')),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _wardForm(w)),
                      IconButton(tooltip: 'Add bed', icon: const Icon(Icons.add_circle_outline), onPressed: () => _addBed(w)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  Future<void> _wardForm([Map? w]) async {
    final depts = await api.get('/departments') as List;
    if (!mounted) return;
    final name = TextEditingController(text: w?['name'] ?? '');
    final rate = TextEditingController(text: w?['dailyRate']?.toString() ?? '');
    final beds = TextEditingController(text: '0');
    String type = w?['type'] ?? 'GENERAL';
    int? dept = w?['department']?['id'];
    final r = await showFormDialog(
      context,
      title: w == null ? 'Add ward' : 'Edit ${w['name']}',
      body: (ctx, setState) => Column(
        children: [
          Field(name, 'Ward name', required: true),
          Dropdown<String>(
            label: 'Type',
            value: type,
            items: const [('GENERAL', 'General'), ('ICU', 'ICU'), ('PRIVATE', 'Private'), ('PAEDIATRIC', 'Paediatric'), ('MATERNITY', 'Maternity')],
            onChanged: (v) => setState(() => type = v!),
          ),
          Dropdown<int>(
            label: 'Department',
            value: dept,
            items: [for (final d in depts) (d['id'] as int, d['name'] as String)],
            onChanged: (v) => setState(() => dept = v),
          ),
          Field(rate, 'Daily bed rate', required: true, keyboard: TextInputType.number),
          if (w == null) Field(beds, 'Number of beds to create', keyboard: TextInputType.number),
        ],
      ),
      onSave: () {
        final body = {'name': name.text, 'type': type, 'departmentId': dept, 'dailyRate': num.parse(rate.text), 'bedCount': int.tryParse(beds.text) ?? 0};
        return w == null ? api.post('/wards', body) : api.put('/wards/${w['id']}', body);
      },
    );
    if (r != null) _refresh();
  }

  Future<void> _addBed(Map w) async {
    final no = TextEditingController();
    final r = await showFormDialog(
      context,
      title: 'Add bed to ${w['name']}',
      body: (ctx, setState) => Field(no, 'Bed number', required: true),
      onSave: () => api.post('/wards/${w['id']}/beds', {'bedNo': no.text}),
    );
    if (r != null) _refresh();
  }

  // ───── Audit ─────
  Widget _audit() => AppCard(
    title: 'Audit trail (last 30 days)',
    actions: [SearchBox(hint: 'Filter by username', width: 240, onChanged: (v) => setState(() => _auditUser = v))],
    child: Loader<dynamic>(
      key: ValueKey('a$_v$_auditUser'),
      load: () => api.get('/audit-logs', query: {'username': _auditUser, 'size': 200}),
      builder: (context, d, _) => TableCard(
        columns: const ['Time', 'User', 'Action', 'Record', 'Details', 'IP address'],
        rows: [
          for (final a in d['content'])
            DataRow(
              cells: [
                DataCell(Text(Fmt.dateTime(a['at']))),
                DataCell(Text(a['username'] ?? '-')),
                DataCell(
                  Text(
                    a['action'],
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: a['action'].toString().contains('FAIL') || a['action'] == 'ACCOUNT_LOCKED' ? AppColors.danger : null,
                    ),
                  ),
                ),
                DataCell(Text('${a['entity']}${a['entityId'] != null ? ' #${a['entityId']}' : ''}')),
                DataCell(SizedBox(width: 280, child: Text(a['details'] ?? '', overflow: TextOverflow.ellipsis))),
                DataCell(Text(a['ip'] ?? '')),
              ],
            ),
        ],
      ),
    ),
  );
}
