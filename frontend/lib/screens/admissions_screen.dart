import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

Future<dynamic> showAdmitDialog(BuildContext context, {Map<String, dynamic>? patient, int? bedId}) async {
  final doctors = await api.get('/doctors') as List;
  final beds = (await api.get('/beds') as List).where((b) => b['status'] == 'AVAILABLE').toList();
  if (!context.mounted) return null;
  Map<String, dynamic>? p = patient;
  int? doctor;
  int? bed = bedId;
  final reason = TextEditingController();
  return showFormDialog(
    context,
    title: 'Admit patient',
    saveLabel: 'Admit',
    body: (ctx, setState) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (patient == null) PatientPicker(onSelected: (v) => p = v) else KeyValue('Patient', '${Fmt.patientName(patient)} (${patient['mrn']})'),
        Dropdown<int>(
          label: 'Admitting doctor',
          required: true,
          value: doctor,
          items: [for (final d in doctors) (d['id'] as int, '${d['name']} — ${d['specialization']}')],
          onChanged: (v) => setState(() => doctor = v),
        ),
        Dropdown<int>(
          label: 'Bed',
          required: true,
          value: bed,
          items: [for (final b in beds) (b['id'] as int, '${b['ward']['name']} · ${b['bedNo']} (${Fmt.money(b['ward']['dailyRate'])}/day)')],
          onChanged: (v) => setState(() => bed = v),
        ),
        Field(reason, 'Reason for admission', required: true, maxLines: 2),
      ],
    ),
    onSave: () {
      if (p == null) throw ApiError(400, 'Select a patient');
      return api.post('/admissions', {'patientId': p!['id'], 'doctorId': doctor, 'bedId': bed, 'reason': reason.text});
    },
  ).then((r) {
    if (r != null && context.mounted) showSnack(context, 'Admitted as ${r['admissionNo']} to bed ${r['bed']['bedNo']}');
    return r;
  });
}

class AdmissionsScreen extends StatefulWidget {
  const AdmissionsScreen({super.key});

  @override
  State<AdmissionsScreen> createState() => _AdmissionsScreenState();
}

class _AdmissionsScreenState extends State<AdmissionsScreen> {
  int _v = 0;
  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return DefaultTabController(
      length: 3,
      child: PageBody(
        children: [
          PageHeader(
            'Inpatients',
            subtitle: 'Bed occupancy, admissions, transfers and discharges',
            actions: [
              if (s.can('admission:write'))
                FilledButton.icon(
                  onPressed: () async {
                    if (await showAdmitDialog(context) != null) _refresh();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Admit patient'),
                ),
            ],
          ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Current inpatients'),
              Tab(text: 'Bed board'),
              Tab(text: 'All admissions'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 900,
            child: TabBarView(
              children: [
                SingleChildScrollView(child: _current(s)),
                SingleChildScrollView(child: _bedBoard(s)),
                SingleChildScrollView(child: _all()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _current(Session s) => AppCard(
    child: Loader<dynamic>(
      key: ValueKey('c$_v'),
      load: () => api.get('/admissions', query: {'status': 'ADMITTED'}),
      builder: (context, list, _) => TableCard(
        columns: const ['Admission', 'Patient', 'Ward / bed', 'Doctor', 'Admitted', 'Days', 'Reason', 'Actions'],
        empty: 'No patients are admitted',
        rows: [
          for (final a in list)
            DataRow(
              cells: [
                DataCell(Text(a['admissionNo'], style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(
                  InkWell(onTap: () => context.go('/patients/${a['patient']['id']}'), child: Text('${Fmt.patientName(a['patient'])}\n${a['patient']['mrn']}')),
                ),
                DataCell(Text('${a['bed']['ward']['name']}\n${a['bed']['bedNo']}')),
                DataCell(Text(Fmt.doctorName(a['doctor']))),
                DataCell(Text(Fmt.dateTime(a['admittedAt']))),
                DataCell(Text('${DateTime.now().difference(DateTime.parse(a['admittedAt'])).inDays + 1}')),
                DataCell(SizedBox(width: 200, child: Text(a['reason'] ?? '', overflow: TextOverflow.ellipsis))),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (s.can('emr:write'))
                        TextButton(
                          onPressed: () async {
                            final e = await runAction(
                              context,
                              () => api.post('/encounters', {'patientId': a['patient']['id'], 'admissionId': a['id'], 'doctorId': a['doctor']['id']}),
                            );
                            if (e != null && context.mounted) context.go('/encounters/${e['id']}');
                          },
                          child: const Text('Ward round'),
                        ),
                      if (s.can('admission:write')) ...[
                        TextButton(onPressed: () => _transfer(a), child: const Text('Transfer')),
                        FilledButton.tonal(onPressed: () => _discharge(a), child: const Text('Discharge')),
                      ],
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _bedBoard(Session s) => Loader<dynamic>(
    key: ValueKey('b$_v'),
    load: () async => [
      await api.get('/wards'),
      await api.get('/beds'),
      await api.get('/admissions', query: {'status': 'ADMITTED'}),
    ],
    builder: (context, d, _) {
      final wards = d[0] as List, beds = d[1] as List, adms = d[2] as List;
      return Column(
        children: [
          for (final w in wards)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: AppCard(
                title: '${w['name']}  ·  ${w['availableBeds']} of ${w['totalBeds']} free',
                actions: [Text('${Fmt.label(w['type'])} · ${Fmt.money(w['dailyRate'], s.currency)}/day', style: const TextStyle(color: AppColors.muted))],
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final b in beds.where((b) => b['ward']['id'] == w['id']))
                      () {
                        final adm = adms.where((a) => a['bed']['id'] == b['id']).firstOrNull;
                        final c = StatusChip.colorFor(b['status']);
                        return Tooltip(
                          message: adm == null ? Fmt.label(b['status']) : '${Fmt.patientName(adm['patient'])} · ${adm['admissionNo']}',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              if (adm != null) {
                                context.go('/patients/${adm['patient']['id']}');
                              } else if (b['status'] == 'AVAILABLE' && s.can('admission:write')) {
                                if (await showAdmitDialog(context, bedId: b['id']) != null) _refresh();
                              }
                            },
                            onLongPress: adm == null && s.can('admission:write') ? () => _toggleMaintenance(b) : null,
                            child: Container(
                              width: 120,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.withValues(alpha: 0.08),
                                border: Border.all(color: c.withValues(alpha: 0.5)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.bed, color: c, size: 18),
                                      const SizedBox(width: 6),
                                      Text(b['bedNo'], style: const TextStyle(fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    adm == null ? Fmt.label(b['status']) : Fmt.patientName(adm['patient']),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: c),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }(),
                  ],
                ),
              ),
            ),
          const Text('Tap a free bed to admit. Long-press a free bed to toggle maintenance.', style: TextStyle(color: AppColors.muted)),
        ],
      );
    },
  );

  Widget _all() => AppCard(
    child: Loader<dynamic>(
      key: ValueKey('a$_v'),
      load: () => api.get('/admissions'),
      builder: (context, list, _) => TableCard(
        columns: const ['Admission', 'Patient', 'Ward / bed', 'Admitted', 'Discharged', 'Status'],
        empty: 'No admissions yet',
        rows: [
          for (final a in list)
            DataRow(
              cells: [
                DataCell(Text(a['admissionNo'])),
                DataCell(Text(Fmt.patientName(a['patient']))),
                DataCell(Text('${a['bed']['ward']['name']} / ${a['bed']['bedNo']}')),
                DataCell(Text(Fmt.dateTime(a['admittedAt']))),
                DataCell(Text(Fmt.dateTime(a['dischargedAt']))),
                DataCell(StatusChip(a['status'])),
              ],
            ),
        ],
      ),
    ),
  );

  Future<void> _toggleMaintenance(Map b) async {
    final to = b['status'] == 'MAINTENANCE' ? 'AVAILABLE' : 'MAINTENANCE';
    if (await runAction(
          context,
          () => api.patch('/beds/${b['id']}/status', {'status': to}),
          success: 'Bed ${b['bedNo']} set to ${Fmt.label(to).toLowerCase()}',
        ) !=
        null) {
      _refresh();
    }
  }

  Future<void> _transfer(Map a) async {
    final beds = (await api.get('/beds') as List).where((b) => b['status'] == 'AVAILABLE').toList();
    if (!mounted) return;
    int? bed;
    final r = await showFormDialog(
      context,
      title: 'Transfer ${Fmt.patientName(a['patient'])}',
      saveLabel: 'Transfer',
      body: (ctx, setState) => Column(
        children: [
          KeyValue('Current bed', '${a['bed']['ward']['name']} · ${a['bed']['bedNo']}'),
          Dropdown<int>(
            label: 'New bed',
            required: true,
            value: bed,
            items: [for (final b in beds) (b['id'] as int, '${b['ward']['name']} · ${b['bedNo']}')],
            onChanged: (v) => setState(() => bed = v),
          ),
          const Text('Charges for the current bed are added to the bill up to now.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
      onSave: () => api.patch('/admissions/${a['id']}/transfer', {'bedId': bed}),
    );
    if (r != null) _refresh();
  }

  Future<void> _discharge(Map a) async {
    final summary = TextEditingController();
    final r = await showFormDialog(
      context,
      title: 'Discharge ${Fmt.patientName(a['patient'])}',
      saveLabel: 'Discharge',
      width: 620,
      body: (ctx, setState) => Column(
        children: [
          KeyValue('Admitted', Fmt.dateTime(a['admittedAt'])),
          Field(summary, 'Discharge summary', required: true, maxLines: 6, hint: 'Diagnosis, treatment given, condition at discharge, follow-up'),
          const Text('Bed charges are added to the admission bill. Settle it in Billing.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
      onSave: () => api.patch('/admissions/${a['id']}/discharge', {'summary': summary.text}),
    );
    if (r != null && mounted) {
      showSnack(context, 'Patient discharged');
      _refresh();
    }
  }
}
