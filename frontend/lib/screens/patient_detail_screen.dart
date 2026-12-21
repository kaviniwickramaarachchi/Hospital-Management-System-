import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/download.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'admissions_screen.dart';
import 'appointments_screen.dart';
import 'patients_screen.dart';

class PatientDetailScreen extends StatefulWidget {
  final int id;
  const PatientDetailScreen({super.key, required this.id});

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  int _v = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Loader<dynamic>(
      key: ValueKey(_v),
      load: () => api.get('/patients/${widget.id}/history'),
      builder: (context, h, reload) {
        final p = h['patient'];
        final clinical = h['visits'] != null;
        final tabs = <(String, Widget)>[
          if (clinical) ('Medical history', _History(visits: h['visits'], reports: h['reports'])),
          ('Appointments', _Appointments(list: h['appointments'])),
          if (clinical) ('Lab results', _LabResults(orders: h['labOrders'])),
          ('Admissions', _Admissions(list: h['admissions'])),
          ('Documents', _Documents(patientId: widget.id)),
          if (h['invoices'] != null) ('Billing', _Invoices(list: h['invoices'])),
        ];
        return DefaultTabController(
          length: tabs.length,
          child: PageBody(
            children: [
              PageHeader(
                Fmt.patientName(p),
                subtitle: '${p['mrn']} · ${Fmt.label(p['gender'])} · ${p['age']} years',
                actions: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/patients'),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('All patients'),
                  ),
                  if (s.can('patient:write'))
                    OutlinedButton.icon(
                      onPressed: () async {
                        if (await showPatientForm(context, Map<String, dynamic>.from(p)) != null) setState(() => _v++);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  if (s.can('patient:write'))
                    OutlinedButton.icon(
                      onPressed: () => _portalLogin(context, p),
                      icon: const Icon(Icons.phonelink_lock_outlined, size: 18),
                      label: const Text('Portal login'),
                    ),
                  if (s.can('patient:write'))
                    OutlinedButton.icon(
                      onPressed: () async {
                        if (!await confirm(
                          context,
                          'Delete patient',
                          'Delete ${Fmt.patientName(p)} (${p['mrn']})? They are removed from the patient list and their portal login is deleted. '
                              'Medical records and bills are kept, as the law requires.',
                          ok: 'Delete patient',
                          danger: true,
                        )) {
                          return;
                        }
                        if (!context.mounted) return;
                        final r = await runAction(context, () => api.delete('/patients/${p['id']}'), success: 'Patient deleted');
                        if (r != null && context.mounted) context.go('/patients');
                      },
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      icon: const Icon(Icons.person_remove_outlined, size: 18),
                      label: const Text('Delete'),
                    ),
                  if (s.can('appointment:write'))
                    FilledButton.icon(
                      onPressed: () async {
                        if (await showBookingDialog(context, patient: Map<String, dynamic>.from(p)) != null) setState(() => _v++);
                      },
                      icon: const Icon(Icons.event_available, size: 18),
                      label: const Text('Book appointment'),
                    ),
                  if (s.can('emr:write'))
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final e = await runAction(context, () => api.post('/encounters', {'patientId': p['id'], 'type': 'OPD'}));
                        if (e != null && context.mounted) context.go('/encounters/${e['id']}');
                      },
                      icon: const Icon(Icons.medical_services_outlined, size: 18),
                      label: const Text('Start visit'),
                    ),
                  if (s.can('admission:write'))
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        if (await showAdmitDialog(context, patient: Map<String, dynamic>.from(p)) != null) setState(() => _v++);
                      },
                      icon: const Icon(Icons.bed_outlined, size: 18),
                      label: const Text('Admit'),
                    ),
                ],
              ),
              LayoutBuilder(
                builder: (context, c) {
                  final info = AppCard(
                    title: 'Patient details',
                    child: Column(
                      children: [
                        KeyValue('MRN', p['mrn']),
                        KeyValue('Date of birth', '${Fmt.date(p['dob'])} (${p['age']} yrs)'),
                        KeyValue('NIC', p['nic']),
                        KeyValue('Phone', p['phone']),
                        KeyValue('Email', p['email']),
                        KeyValue('Address', p['address']),
                        KeyValue('Blood group', p['bloodGroup']),
                        KeyValue(
                          'Allergies',
                          null,
                          child: p['allergies'] == null || p['allergies'].toString().isEmpty
                              ? const Text('None recorded')
                              : Text(
                                  p['allergies'],
                                  style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                                ),
                        ),
                        KeyValue('Emergency contact', [p['emergencyContactName'], p['emergencyContactPhone']].where((x) => x != null).join(' · ')),
                        KeyValue('Registered', Fmt.dateTime(p['createdAt'])),
                      ],
                    ),
                  );
                  final tabCard = Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          tabs: [for (final t in tabs) Tab(text: t.$1)],
                        ),
                        const Divider(height: 1),
                        SizedBox(
                          height: 560,
                          child: TabBarView(
                            children: [for (final t in tabs) SingleChildScrollView(padding: const EdgeInsets.all(16), child: t.$2)],
                          ),
                        ),
                      ],
                    ),
                  );
                  if (c.maxWidth < 1000) return Column(children: [info, const SizedBox(height: 16), tabCard]);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 380, child: info),
                      const SizedBox(width: 16),
                      Expanded(child: tabCard),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Shows the patient's portal login, or creates one with a temporary password the patient must change.
Future<void> _portalLogin(BuildContext context, dynamic p) async {
  final acc = await runAction(context, () => api.get('/patients/${p['id']}/portal-account'));
  if (acc == null || !context.mounted) return;
  if (acc['exists'] == true) {
    final active = acc['active'] == true;
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.phonelink_lock_outlined, size: 34),
        title: const Text('Patient portal login'),
        content: Text('${Fmt.patientName(p)}\n\nUsername: ${acc['username']}\nStatus: ${active ? 'Active' : 'Switched off'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'delete'), style: TextButton.styleFrom(foregroundColor: AppColors.danger), child: const Text('Delete login')),
          TextButton(onPressed: () => Navigator.pop(c, 'toggle'), child: Text(active ? 'Switch off' : 'Switch on')),
          TextButton(onPressed: () => Navigator.pop(c, 'edit'), child: const Text('Edit / reset password')),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
        ],
      ),
    );
    if (!context.mounted || choice == null) return;
    final url = '/patients/${p['id']}/portal-account';
    if (choice == 'toggle') {
      await runAction(context, () => api.put(url, {'active': !active}), success: active ? 'Portal login switched off' : 'Portal login switched on');
    } else if (choice == 'delete') {
      if (await confirm(context, 'Delete portal login', 'Delete the portal login "${acc['username']}"? The patient record stays.', ok: 'Delete', danger: true) &&
          context.mounted) {
        await runAction(context, () => api.delete(url), success: 'Portal login deleted');
      }
    } else if (choice == 'edit') {
      final user = TextEditingController(text: '${acc['username']}');
      final pass = TextEditingController();
      final r = await showFormDialog(
        context,
        title: 'Edit portal login',
        saveLabel: 'Update',
        body: (_, _) => Column(
          children: [
            Field(user, 'Username', required: true),
            Field(
              pass,
              'New temporary password (leave empty to keep)',
              validator: (v) => v!.isNotEmpty && (v.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v))
                  ? 'At least 8 characters with letters and numbers'
                  : null,
            ),
          ],
        ),
        onSave: () => api.put(url, {'username': user.text.trim(), if (pass.text.isNotEmpty) 'password': pass.text}),
      );
      if (r != null && context.mounted) showSnack(context, 'Portal login updated');
    }
    return;
  }
  final user = TextEditingController(text: '${p['mrn']}'.toLowerCase());
  final pass = TextEditingController();
  final r = await showFormDialog(
    context,
    title: 'Create portal login for ${Fmt.patientName(p)}',
    saveLabel: 'Create login',
    body: (_, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text(
            'The patient can then sign in on the same Login page to see their own appointments, lab reports, prescriptions and bills, and pay online. '
            'Give them this temporary password; they must change it when they first sign in.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
        Field(user, 'Username', required: true),
        Field(
          pass,
          'Temporary password',
          required: true,
          hint: '8+ characters, letters and numbers',
          validator: (v) => (v!.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) ? 'At least 8 characters with letters and numbers' : null,
        ),
      ],
    ),
    onSave: () => api.post('/patients/${p['id']}/portal-account', {'username': user.text.trim(), 'password': pass.text}),
  );
  if (r != null && context.mounted) showSnack(context, 'Portal login "${r['username']}" created');
}

class _History extends StatelessWidget {
  final List visits;
  final List reports;
  const _History({required this.visits, required this.reports});

  @override
  Widget build(BuildContext context) {
    if (visits.isEmpty && reports.isEmpty) return const EmptyState('No visits recorded yet', icon: Icons.history);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final v in visits)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ExpansionTile(
              shape: const Border(),
              leading: Icon(v['encounter']['type'] == 'IPD' ? Icons.bed_outlined : Icons.medical_services_outlined, color: AppColors.primary),
              title: Text(
                (v['diagnoses'] as List).isEmpty
                    ? (v['encounter']['chiefComplaint'] ?? 'Visit')
                    : (v['diagnoses'] as List).map((d) => d['description']).join(', '),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('${Fmt.dateTime(v['encounter']['startedAt'])} · ${Fmt.doctorName(v['encounter']['doctor'])} · ${v['encounter']['type']}'),
              trailing: StatusChip(v['encounter']['status']),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton(onPressed: () => context.go('/encounters/${v['encounter']['id']}'), child: const Text('Open visit')),
                KeyValue('Complaint', v['encounter']['chiefComplaint']),
                KeyValue(
                  'Vitals',
                  'BP ${v['encounter']['bloodPressure'] ?? '-'} · Pulse ${v['encounter']['pulse'] ?? '-'} · Temp ${v['encounter']['temperature'] ?? '-'}°C · SpO2 ${v['encounter']['spo2'] ?? '-'}% · Wt ${v['encounter']['weight'] ?? '-'} kg',
                ),
                KeyValue('Diagnosis', (v['diagnoses'] as List).map((d) => '${d['icd10Code'] ?? ''} ${d['description']}'.trim()).join('\n')),
                KeyValue('Notes', v['encounter']['notes']),
                KeyValue('Treatment', v['encounter']['treatmentPlan']),
                for (final rx in v['prescriptions'])
                  KeyValue(
                    'Prescription ${rx['prescriptionNo']}',
                    (rx['items'] as List).map((i) => '${i['medicine']['displayName']} — ${i['dose']}, ${i['frequency']}, ${i['durationDays']} days').join('\n'),
                  ),
                for (final lo in v['labOrders'])
                  KeyValue(
                    'Lab ${lo['orderNo']}',
                    (lo['items'] as List).map((i) => '${i['test']['name']}: ${i['resultValue'] ?? Fmt.label(i['status'])}').join('\n'),
                  ),
              ],
            ),
          ),
        if (reports.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Medical reports', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          for (final r in reports)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(r['title']),
                subtitle: Text('${Fmt.label(r['type'])} · ${Fmt.dateTime(r['createdAt'])} · ${r['createdBy']}'),
                onTap: () => showDialog(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(r['title']),
                    content: SizedBox(width: 520, child: SelectableText(r['content'] ?? '')),
                    actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _Appointments extends StatelessWidget {
  final List list;
  const _Appointments({required this.list});

  @override
  Widget build(BuildContext context) => TableCard(
    columns: const ['Date & time', 'Doctor', 'Token', 'Reason', 'Status'],
    empty: 'No appointments',
    rows: [
      for (final a in list)
        DataRow(
          cells: [
            DataCell(Text(Fmt.dateTime(a['startAt']))),
            DataCell(Text(Fmt.doctorName(a['doctor']))),
            DataCell(Text('${a['tokenNo'] ?? '-'}')),
            DataCell(Text(a['reason'] ?? '')),
            DataCell(StatusChip(a['status'])),
          ],
        ),
    ],
  );
}

class _LabResults extends StatelessWidget {
  final List orders;
  const _LabResults({required this.orders});

  @override
  Widget build(BuildContext context) => TableCard(
    columns: const ['Order', 'Date', 'Test', 'Result', 'Flag', 'Status'],
    empty: 'No lab tests',
    rows: [
      for (final o in orders)
        for (final i in o['items'])
          DataRow(
            cells: [
              DataCell(Text(o['orderNo'])),
              DataCell(Text(Fmt.date(o['createdAt']))),
              DataCell(Text(i['test']['name'])),
              DataCell(Text(i['resultValue'] ?? '-')),
              DataCell(i['flag'] == null ? const Text('-') : StatusChip(i['flag'])),
              DataCell(StatusChip(i['status'])),
            ],
          ),
    ],
  );
}

class _Admissions extends StatelessWidget {
  final List list;
  const _Admissions({required this.list});

  @override
  Widget build(BuildContext context) => TableCard(
    columns: const ['Admission', 'Admitted', 'Ward / bed', 'Doctor', 'Discharged', 'Status'],
    empty: 'No admissions',
    rows: [
      for (final a in list)
        DataRow(
          cells: [
            DataCell(Text(a['admissionNo'])),
            DataCell(Text(Fmt.dateTime(a['admittedAt']))),
            DataCell(Text('${a['bed']['ward']['name']} / ${a['bed']['bedNo']}')),
            DataCell(Text(Fmt.doctorName(a['doctor']))),
            DataCell(Text(Fmt.dateTime(a['dischargedAt']))),
            DataCell(StatusChip(a['status'])),
          ],
        ),
    ],
  );
}

class _Invoices extends StatelessWidget {
  final List list;
  const _Invoices({required this.list});

  @override
  Widget build(BuildContext context) {
    final cur = context.read<Session>().currency;
    return TableCard(
      columns: const ['Invoice', 'Date', 'Total', 'Paid', 'Balance', 'Status'],
      empty: 'No invoices',
      rows: [
        for (final i in list)
          DataRow(
            onSelectChanged: (_) => context.go('/billing/${i['id']}'),
            cells: [
              DataCell(Text(i['invoiceNo'])),
              DataCell(Text(Fmt.date(i['createdAt']))),
              DataCell(Text(Fmt.money(i['total'], cur))),
              DataCell(Text(Fmt.money(i['paidAmount'], cur))),
              DataCell(Text(Fmt.money(i['balance'], cur))),
              DataCell(StatusChip(i['status'])),
            ],
          ),
      ],
    );
  }
}

class _Documents extends StatefulWidget {
  final int patientId;
  const _Documents({required this.patientId});

  @override
  State<_Documents> createState() => _DocumentsState();
}

class _DocumentsState extends State<_Documents> {
  int _v = 0;
  String _category = 'REPORT';

  Future<void> _upload() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
    if (f == null || !mounted) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    final ok = await runAction(
      context,
      () => api.upload('/patients/${widget.patientId}/documents', bytes, f.name, query: {'category': _category}),
      success: 'Uploaded ${f.name}',
    );
    if (ok != null) setState(() => _v++);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.canAny(['patient:write', 'vitals:write', 'lab:process']))
          Row(
            children: [
              SizedBox(
                width: 220,
                child: Dropdown<String>(
                  label: 'Category',
                  value: _category,
                  items: const [
                    ('REPORT', 'Medical report'),
                    ('SCAN', 'Scan / X-ray'),
                    ('REFERRAL', 'Referral letter'),
                    ('ID', 'ID document'),
                    ('OTHER', 'Other'),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? 'OTHER'),
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: FilledButton.icon(onPressed: _upload, icon: const Icon(Icons.upload_file), label: const Text('Upload PDF / image')),
              ),
            ],
          ),
        Loader<dynamic>(
          key: ValueKey(_v),
          load: () => api.get('/patients/${widget.patientId}/documents'),
          builder: (context, docs, _) => (docs as List).isEmpty
              ? const EmptyState('No documents uploaded', icon: Icons.folder_open)
              : Column(
                  children: [
                    for (final d in docs)
                      ListTile(
                        leading: Icon(d['contentType'] == 'application/pdf' ? Icons.picture_as_pdf_outlined : Icons.image_outlined, color: AppColors.primary),
                        title: Text(d['fileName']),
                        subtitle: Text(
                          '${Fmt.label(d['category'])} · ${(d['size'] / 1024).toStringAsFixed(0)} KB · ${d['uploadedBy']} · ${Fmt.dateTime(d['createdAt'])}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Download',
                          icon: const Icon(Icons.download),
                          onPressed: () => runAction(context, () async {
                            final b = await api.bytes('/patients/${widget.patientId}/documents/${d['id']}');
                            await saveFile(b, d['fileName'], d['contentType'], open: true);
                          }),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
