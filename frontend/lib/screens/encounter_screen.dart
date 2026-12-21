import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/download.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// One visit: vitals, notes, diagnoses, prescriptions, lab orders, medical reports.
class EncounterScreen extends StatefulWidget {
  final int id;
  const EncounterScreen({super.key, required this.id});

  @override
  State<EncounterScreen> createState() => _EncounterScreenState();
}

class _EncounterScreenState extends State<EncounterScreen> {
  int _v = 0;
  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Loader<dynamic>(
      key: ValueKey(_v),
      load: () => api.get('/encounters/${widget.id}'),
      builder: (context, d, _) {
        final e = d['encounter'];
        final p = e['patient'];
        final open = e['status'] == 'OPEN';
        final doctor = s.can('emr:write') && open;
        return PageBody(
          children: [
            PageHeader(
              '${Fmt.patientName(p)} — ${e['type']} visit',
              subtitle: '${p['mrn']} · ${p['age']} yrs · ${Fmt.label(p['gender'])} · ${Fmt.doctorName(e['doctor'])} · started ${Fmt.dateTime(e['startedAt'])}',
              actions: [
                OutlinedButton.icon(
                  onPressed: () => context.go('/consultations'),
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: const Text('Consultations'),
                ),
                if (s.can('patient:read'))
                  OutlinedButton.icon(
                    onPressed: () => context.go('/patients/${p['id']}'),
                    icon: const Icon(Icons.folder_shared_outlined, size: 18),
                    label: const Text('Patient record'),
                  ),
                StatusChip(e['status']),
                if (doctor)
                  FilledButton.icon(
                    onPressed: () async {
                      if (!await confirm(
                        context,
                        'Close this visit?',
                        'The visit record becomes read-only and the appointment is marked completed.',
                        ok: 'Close visit',
                      )) {
                        return;
                      }
                      if (!context.mounted) return;
                      if (await runAction(context, () => api.post('/encounters/${e['id']}/close'), success: 'Visit closed') != null) _refresh();
                    },
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Close visit'),
                  ),
              ],
            ),
            if (p['allergies'] != null && p['allergies'].toString().isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
                    const SizedBox(width: 10),
                    Text(
                      'Allergies: ${p['allergies']}',
                      style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            LayoutBuilder(
              builder: (context, c) {
                final left = Column(
                  children: [
                    _Vitals(e: e, editable: open && s.canAny(['vitals:write', 'emr:write']), onSaved: _refresh),
                    const SizedBox(height: 16),
                    _Notes(e: e, editable: doctor, onSaved: _refresh),
                  ],
                );
                final right = Column(
                  children: [
                    _Diagnoses(e: e, list: d['diagnoses'], editable: doctor, onChanged: _refresh),
                    const SizedBox(height: 16),
                    _Prescriptions(e: e, list: d['prescriptions'], editable: doctor, onChanged: _refresh),
                    const SizedBox(height: 16),
                    _LabOrders(e: e, list: d['labOrders'], canOrder: open && s.can('lab:order'), onChanged: _refresh),
                    const SizedBox(height: 16),
                    if (s.can('emr:write') || (d['reports'] as List? ?? []).isNotEmpty)
                      AppCard(
                        title: 'Medical reports',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final r in (d['reports'] as List? ?? []))
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.description_outlined, color: AppColors.primary),
                                title: Text(r['title'] ?? ''),
                                subtitle: Text(r['content'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                              ),
                            if (s.can('emr:write'))
                              Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  onPressed: () => _report(context, e),
                                  icon: const Icon(Icons.description_outlined),
                                  label: const Text('Write certificate / referral / summary'),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                );
                if (c.maxWidth < 1000) return Column(children: [left, const SizedBox(height: 16), right]);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: left),
                    const SizedBox(width: 16),
                    Expanded(child: right),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _report(BuildContext context, Map e) async {
    String type = 'MEDICAL_CERTIFICATE';
    final title = TextEditingController(text: 'Medical certificate');
    final content = TextEditingController();
    final r = await showFormDialog(
      context,
      title: 'Medical report',
      width: 640,
      body: (ctx, setState) => Column(
        children: [
          Dropdown<String>(
            label: 'Type',
            value: type,
            items: const [
              ('MEDICAL_CERTIFICATE', 'Medical certificate'),
              ('REFERRAL', 'Referral letter'),
              ('DISCHARGE_SUMMARY', 'Discharge summary'),
              ('OTHER', 'Other report'),
            ],
            onChanged: (v) => setState(() {
              type = v!;
              title.text = Fmt.label(v);
            }),
          ),
          Field(title, 'Title', required: true),
          Field(content, 'Content', required: true, maxLines: 10),
        ],
      ),
      onSave: () =>
          api.post('/medical-reports', {'patientId': e['patient']['id'], 'encounterId': e['id'], 'type': type, 'title': title.text, 'content': content.text}),
    );
    if (r != null && context.mounted) {
      showSnack(context, 'Report saved to the patient record');
      _refresh();
    }
  }
}

class _Vitals extends StatelessWidget {
  final Map e;
  final bool editable;
  final VoidCallback onSaved;
  const _Vitals({required this.e, required this.editable, required this.onSaved});

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, dynamic v, String unit, IconData icon) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFF4F8F9), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                Text(v == null ? '—' : '$v $unit', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
    return AppCard(
      title: 'Vitals',
      actions: [if (editable) TextButton.icon(onPressed: () => _edit(context), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Record'))],
      child: ResponsiveGrid(
        minTileWidth: 140,
        spacing: 10,
        children: [
          tile('Blood pressure', e['bloodPressure'], 'mmHg', Icons.favorite_border),
          tile('Pulse', e['pulse'], 'bpm', Icons.monitor_heart_outlined),
          tile('Temperature', e['temperature'], '°C', Icons.thermostat),
          tile('SpO2', e['spo2'], '%', Icons.air),
          tile('Weight', e['weight'], 'kg', Icons.monitor_weight_outlined),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final c = {
      for (final k in ['bloodPressure', 'pulse', 'temperature', 'weight', 'spo2']) k: TextEditingController(text: e[k]?.toString() ?? ''),
    };
    num? n(String k) => c[k]!.text.isEmpty ? null : num.tryParse(c[k]!.text);
    final r = await showFormDialog(
      context,
      title: 'Record vitals',
      body: (ctx, setState) => Column(
        children: [
          Field(
            c['bloodPressure']!,
            'Blood pressure',
            hint: '120/80',
            validator: (v) => v!.isEmpty || RegExp(r'^\d{2,3}/\d{2,3}$').hasMatch(v) ? null : 'Format 120/80',
          ),
          Row(
            children: [
              Expanded(child: Field(c['pulse']!, 'Pulse (bpm)', keyboard: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['temperature']!, 'Temperature (°C)', keyboard: TextInputType.number)),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['spo2']!, 'SpO2 (%)', keyboard: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['weight']!, 'Weight (kg)', keyboard: TextInputType.number)),
            ],
          ),
        ],
      ),
      onSave: () => api.patch('/encounters/${e['id']}/vitals', {
        'bloodPressure': c['bloodPressure']!.text.isEmpty ? null : c['bloodPressure']!.text,
        'pulse': n('pulse')?.toInt(),
        'temperature': n('temperature'),
        'weight': n('weight'),
        'spo2': n('spo2')?.toInt(),
      }),
    );
    if (r != null) onSaved();
  }
}

class _Notes extends StatefulWidget {
  final Map e;
  final bool editable;
  final VoidCallback onSaved;
  const _Notes({required this.e, required this.editable, required this.onSaved});

  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  late final complaint = TextEditingController(text: widget.e['chiefComplaint'] ?? '');
  late final notes = TextEditingController(text: widget.e['notes'] ?? '');
  late final plan = TextEditingController(text: widget.e['treatmentPlan'] ?? '');

  @override
  Widget build(BuildContext context) {
    if (!widget.editable) {
      return AppCard(
        title: 'Clinical notes',
        child: Column(
          children: [
            KeyValue('Complaint', widget.e['chiefComplaint']),
            KeyValue('Examination notes', widget.e['notes']),
            KeyValue('Treatment plan', widget.e['treatmentPlan']),
          ],
        ),
      );
    }
    return AppCard(
      title: 'Clinical notes',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Field(complaint, 'Presenting complaint', maxLines: 2),
          Field(notes, 'History & examination', maxLines: 6),
          Field(plan, 'Treatment plan / advice', maxLines: 4),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () async {
                final e = widget.e;
                final r = await runAction(
                  context,
                  () => api.put('/encounters/${e['id']}', {
                    'chiefComplaint': complaint.text,
                    'notes': notes.text,
                    'treatmentPlan': plan.text,
                    'bloodPressure': e['bloodPressure'],
                    'pulse': e['pulse'],
                    'temperature': e['temperature'],
                    'weight': e['weight'],
                    'spo2': e['spo2'],
                  }),
                  success: 'Notes saved',
                );
                if (r != null) widget.onSaved();
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save notes'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Diagnoses extends StatelessWidget {
  final Map e;
  final List list;
  final bool editable;
  final VoidCallback onChanged;
  const _Diagnoses({required this.e, required this.list, required this.editable, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: 'Diagnosis',
      actions: [if (editable) TextButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.add, size: 18), label: const Text('Add'))],
      child: list.isEmpty
          ? const EmptyState('No diagnosis yet. Add one before closing the visit.', icon: Icons.assignment_outlined)
          : Column(
              children: [
                for (final d in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(d['primary'] == true ? Icons.star : Icons.circle_outlined, color: AppColors.primary, size: 20),
                    title: Text(d['description']),
                    subtitle: Text([if (d['icd10Code'] != null) 'ICD-10 ${d['icd10Code']}', if (d['primary'] == true) 'Primary'].join(' · ')),
                    trailing: editable
                        ? IconButton(
                            tooltip: 'Remove diagnosis',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (await runAction(context, () => api.delete('/diagnoses/${d['id']}').then((_) => true)) != null) onChanged();
                            },
                          )
                        : null,
                  ),
              ],
            ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final code = TextEditingController();
    final desc = TextEditingController();
    bool primary = list.isEmpty;
    final r = await showFormDialog(
      context,
      title: 'Add diagnosis',
      body: (ctx, setState) => Column(
        children: [
          Field(code, 'ICD-10 code', hint: 'e.g. J02.9'),
          Field(desc, 'Diagnosis', required: true),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Primary diagnosis'),
            value: primary,
            onChanged: (v) => setState(() => primary = v!),
          ),
        ],
      ),
      onSave: () => api.post('/encounters/${e['id']}/diagnoses', {
        'icd10Code': code.text.trim().isEmpty ? null : code.text.trim(),
        'description': desc.text.trim(),
        'primary': primary,
      }),
    );
    if (r != null) onChanged();
  }
}

class _Prescriptions extends StatelessWidget {
  final Map e;
  final List list;
  final bool editable;
  final VoidCallback onChanged;
  const _Prescriptions({required this.e, required this.list, required this.editable, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: 'Prescriptions',
      actions: [if (editable) TextButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.add, size: 18), label: const Text('Prescribe'))],
      child: list.isEmpty
          ? const EmptyState('No medicines prescribed', icon: Icons.medication_outlined)
          : Column(
              children: [
                for (final rx in list)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE3EAEC)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(rx['prescriptionNo'], style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(width: 8),
                            StatusChip(rx['status']),
                            const Spacer(),
                            if (editable && rx['status'] == 'PENDING')
                              TextButton(
                                onPressed: () async {
                                  if (await runAction(context, () => api.post('/prescriptions/${rx['id']}/cancel'), success: 'Prescription cancelled') != null) {
                                    onChanged();
                                  }
                                },
                                child: const Text('Cancel'),
                              ),
                          ],
                        ),
                        for (final i in rx['items'])
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '• ${i['medicine']['displayName']} — ${i['dose']}, ${i['frequency']}, ${i['durationDays']} days (qty ${i['quantity']})${i['instructions'] != null && i['instructions'] != '' ? ' — ${i['instructions']}' : ''}',
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final meds = await api.get('/pharmacy/medicines') as List;
    if (!context.mounted) return;
    final items = <Map<String, dynamic>>[];
    Map<String, dynamic> newItem() => {
      'medicineId': null,
      'dose': TextEditingController(text: '1 tablet'),
      'frequency': TextEditingController(text: '1-0-1'),
      'days': TextEditingController(text: '5'),
      'qty': TextEditingController(text: '10'),
      'instructions': TextEditingController(text: 'After meals'),
    };
    items.add(newItem());
    final r = await showFormDialog(
      context,
      title: 'New prescription',
      width: 760,
      saveLabel: 'Prescribe',
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final it in items)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 14, 4, 0),
              decoration: BoxDecoration(color: const Color(0xFFF8FAFB), borderRadius: BorderRadius.circular(10)),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Dropdown<int>(
                          label: 'Medicine',
                          required: true,
                          value: it['medicineId'],
                          items: [
                            for (final m in meds)
                              if (m['active'] == true) (m['id'] as int, '${m['displayName']} · stock ${m['stockOnHand']}'),
                          ],
                          onChanged: (v) => setState(() => it['medicineId'] = v),
                        ),
                      ),
                      IconButton(tooltip: 'Remove', onPressed: items.length > 1 ? () => setState(() => items.remove(it)) : null, icon: const Icon(Icons.close)),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(child: Field(it['dose'], 'Dose', required: true)),
                      const SizedBox(width: 8),
                      Expanded(child: Field(it['frequency'], 'Frequency', required: true, hint: '1-0-1')),
                      const SizedBox(width: 8),
                      SizedBox(width: 80, child: Field(it['days'], 'Days', required: true, keyboard: TextInputType.number)),
                      const SizedBox(width: 8),
                      SizedBox(width: 80, child: Field(it['qty'], 'Qty', required: true, keyboard: TextInputType.number)),
                      const SizedBox(width: 8),
                    ],
                  ),
                  Padding(padding: const EdgeInsets.only(right: 8), child: Field(it['instructions'], 'Instructions')),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: () => setState(() => items.add(newItem())), icon: const Icon(Icons.add), label: const Text('Add medicine')),
          ),
        ],
      ),
      onSave: () => api.post('/encounters/${e['id']}/prescriptions', {
        'items': [
          for (final it in items)
            {
              'medicineId': it['medicineId'],
              'dose': it['dose'].text,
              'frequency': it['frequency'].text,
              'durationDays': int.parse(it['days'].text),
              'quantity': int.parse(it['qty'].text),
              'instructions': it['instructions'].text,
            },
        ],
      }),
    );
    if (r != null) onChanged();
  }
}

class _LabOrders extends StatelessWidget {
  final Map e;
  final List list;
  final bool canOrder;
  final VoidCallback onChanged;
  const _LabOrders({required this.e, required this.list, required this.canOrder, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: 'Laboratory',
      actions: [if (canOrder) TextButton.icon(onPressed: () => _order(context), icon: const Icon(Icons.add, size: 18), label: const Text('Order tests'))],
      child: list.isEmpty
          ? const EmptyState('No tests ordered', icon: Icons.biotech_outlined)
          : Column(
              children: [
                for (final o in list)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE3EAEC)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(o['orderNo'], style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(width: 8),
                            StatusChip(o['status']),
                            if (o['priority'] == 'URGENT') ...[const SizedBox(width: 6), const StatusChip('URGENT')],
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => runAction(
                                context,
                                () async =>
                                    saveFile(await api.bytes('/lab/orders/${o['id']}/report.pdf'), '${o['orderNo']}.pdf', 'application/pdf', open: true),
                              ),
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                              label: const Text('Report'),
                            ),
                          ],
                        ),
                        for (final i in o['items'])
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Expanded(child: Text(i['test']['name'])),
                                Text(
                                  i['resultValue'] ?? Fmt.label(i['status']),
                                  style: TextStyle(fontWeight: i['resultValue'] != null ? FontWeight.w600 : FontWeight.normal),
                                ),
                                if (i['flag'] != null) ...[const SizedBox(width: 8), StatusChip(i['flag'])],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _order(BuildContext context) async {
    final tests = await api.get('/lab/tests') as List;
    if (!context.mounted) return;
    final selected = <int>{};
    String priority = 'ROUTINE';
    final notes = TextEditingController();
    final cur = context.read<Session>().currency;
    final r = await showFormDialog(
      context,
      title: 'Order laboratory tests',
      width: 620,
      saveLabel: 'Send to lab',
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'ROUTINE', label: Text('Routine')),
              ButtonSegment(value: 'URGENT', label: Text('Urgent')),
            ],
            selected: {priority},
            onSelectionChanged: (v) => setState(() => priority = v.first),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 320,
            child: ListView(
              children: [
                for (final t in tests)
                  CheckboxListTile(
                    dense: true,
                    value: selected.contains(t['id']),
                    onChanged: (v) => setState(() => v! ? selected.add(t['id']) : selected.remove(t['id'])),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(t['name']),
                    subtitle: Text('${t['code']} · ${t['sampleType']} · ${Fmt.money(t['price'], cur)}'),
                  ),
              ],
            ),
          ),
          Field(notes, 'Clinical notes for the lab'),
        ],
      ),
      onSave: () {
        if (selected.isEmpty) throw ApiError(400, 'Choose at least one test');
        return api.post('/lab/orders', {
          'patientId': e['patient']['id'],
          'encounterId': e['id'],
          'testIds': selected.toList(),
          'priority': priority,
          'notes': notes.text,
        });
      },
    );
    if (r != null) onChanged();
  }
}
