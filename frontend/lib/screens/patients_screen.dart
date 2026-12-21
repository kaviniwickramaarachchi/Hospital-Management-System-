import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../widgets/common.dart';

/// Register / edit patient dialog. Returns the saved patient.
Future<Map<String, dynamic>?> showPatientForm(BuildContext context, [Map<String, dynamic>? p]) {
  final c = {
    for (final k in ['firstName', 'lastName', 'nic', 'phone', 'email', 'address', 'allergies', 'emergencyContactName', 'emergencyContactPhone'])
      k: TextEditingController(text: p?[k]?.toString() ?? ''),
  };
  DateTime? dob = Fmt.parse(p?['dob']);
  String? gender = p?['gender'];
  String? blood = p?['bloodGroup'];
  return showFormDialog(
    context,
    title: p == null ? 'Register patient' : 'Edit patient ${p['mrn']}',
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
              child: DateField(label: 'Date of birth', value: dob, required: true, last: DateTime.now(), onChanged: (d) => setState(() => dob = d)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Dropdown<String>(
                label: 'Gender',
                required: true,
                value: gender,
                items: const [('MALE', 'Male'), ('FEMALE', 'Female'), ('OTHER', 'Other')],
                onChanged: (v) => setState(() => gender = v),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: Field(c['nic']!, 'NIC number')),
            const SizedBox(width: 12),
            Expanded(
              child: Field(
                c['phone']!,
                'Phone',
                required: true,
                keyboard: TextInputType.phone,
                validator: (v) => RegExp(r'^[+0-9 -]{7,20}$').hasMatch(v ?? '') ? null : 'Enter a valid phone number',
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: Field(c['email']!, 'Email', keyboard: TextInputType.emailAddress)),
            const SizedBox(width: 12),
            Expanded(
              child: Dropdown<String>(
                label: 'Blood group',
                value: blood,
                items: [
                  for (final b in ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']) (b, b),
                ],
                onChanged: (v) => setState(() => blood = v),
              ),
            ),
          ],
        ),
        Field(c['address']!, 'Address'),
        Field(c['allergies']!, 'Allergies', hint: 'e.g. Penicillin'),
        Row(
          children: [
            Expanded(child: Field(c['emergencyContactName']!, 'Emergency contact')),
            const SizedBox(width: 12),
            Expanded(child: Field(c['emergencyContactPhone']!, 'Emergency phone')),
          ],
        ),
      ],
    ),
    onSave: () async {
      final body = {for (final e in c.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim()}
        ..['dob'] = Fmt.iso(dob!)
        ..['gender'] = gender
        ..['bloodGroup'] = blood;
      final r = p == null ? await api.post('/patients', body) : await api.put('/patients/${p['id']}', body);
      return Map<String, dynamic>.from(r);
    },
  ).then((r) => r == null ? null : Map<String, dynamic>.from(r));
}

class PatientsScreen extends StatefulWidget {
  const PatientsScreen({super.key});

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  String _q = '';
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return PageBody(
      children: [
        PageHeader(
          'Patients',
          subtitle: 'Register, search and open patient records',
          actions: [
            if (s.can('patient:write'))
              FilledButton.icon(
                onPressed: () async {
                  final p = await showPatientForm(context);
                  if (p != null && context.mounted) {
                    showSnack(context, 'Registered ${Fmt.patientName(p)} as ${p['mrn']}');
                    context.go('/patients/${p['id']}');
                  }
                },
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Register patient'),
              ),
          ],
        ),
        AppCard(
          actions: [
            SearchBox(
              hint: 'Search by name, MRN, NIC or phone',
              onChanged: (v) => setState(() {
                _q = v;
                _page = 0;
              }),
            ),
          ],
          title: 'Patient register',
          child: Loader<dynamic>(
            key: ValueKey('$_q-$_page'),
            load: () => api.get('/patients', query: {'q': _q, 'page': _page, 'size': 15}),
            builder: (context, d, reload) {
              final rows = d['content'] as List;
              return Column(
                children: [
                  TableCard(
                    columns: const ['MRN', 'Name', 'Gender', 'Age', 'Phone', 'NIC', 'Registered'],
                    empty: _q.isEmpty ? 'No patients registered yet' : 'No patient matches "$_q"',
                    rows: [
                      for (final p in rows)
                        DataRow(
                          onSelectChanged: (_) => context.go('/patients/${p['id']}'),
                          cells: [
                            DataCell(Text(p['mrn'], style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text(Fmt.patientName(p))),
                            DataCell(Text(Fmt.label(p['gender']))),
                            DataCell(Text('${p['age']}')),
                            DataCell(Text(p['phone'] ?? '')),
                            DataCell(Text(p['nic'] ?? '-')),
                            DataCell(Text(Fmt.date(p['createdAt']))),
                          ],
                        ),
                    ],
                  ),
                  Pager(
                    page: _page,
                    totalPages: d['totalPages'] ?? d['page']?['totalPages'] ?? 1,
                    total: d['totalElements'] ?? d['page']?['totalElements'] ?? rows.length,
                    onPage: (p) => setState(() => _page = p),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class Pager extends StatelessWidget {
  final int page, totalPages, total;
  final ValueChanged<int> onPage;
  const Pager({super.key, required this.page, required this.totalPages, required this.total, required this.onPage});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('$total records · page ${page + 1} of ${totalPages == 0 ? 1 : totalPages}'),
        IconButton(tooltip: 'Previous page', onPressed: page > 0 ? () => onPage(page - 1) : null, icon: const Icon(Icons.chevron_left)),
        IconButton(tooltip: 'Next page', onPressed: page + 1 < totalPages ? () => onPage(page + 1) : null, icon: const Icon(Icons.chevron_right)),
      ],
    ),
  );
}
