import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/download.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class LabScreen extends StatefulWidget {
  const LabScreen({super.key});

  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  int _v = 0;
  String? _status = 'OPEN';
  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return DefaultTabController(
      length: 2,
      child: PageBody(
        children: [
          PageHeader(
            'Laboratory',
            subtitle: 'Test requests, sample collection, results and reports',
            actions: [if (s.can('lab:order')) FilledButton.icon(onPressed: _newOrder, icon: const Icon(Icons.add), label: const Text('New test request'))],
          ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Worklist'),
              Tab(text: 'Test catalogue'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 1100,
            child: TabBarView(
              children: [
                SingleChildScrollView(child: _worklist(s)),
                SingleChildScrollView(child: _catalogue(s)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _worklist(Session s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final st in [('OPEN', 'To do'), ('COMPLETED', 'Completed'), ('CANCELLED', 'Cancelled'), (null, 'All')])
              ChoiceChip(label: Text(st.$2), selected: _status == st.$1, onSelected: (_) => setState(() => _status = st.$1)),
          ],
        ),
        const SizedBox(height: 12),
        Loader<dynamic>(
          key: ValueKey('w$_v$_status'),
          load: () async {
            if (_status != 'OPEN') return api.get('/lab/orders', query: {'status': _status});
            final all = await api.get('/lab/orders') as List;
            return all.where((o) => o['status'] == 'REQUESTED' || o['status'] == 'IN_PROGRESS').toList();
          },
          builder: (context, list, _) => (list as List).isEmpty
              ? const AppCard(child: EmptyState('No lab requests here', icon: Icons.biotech_outlined))
              : Column(
                  children: [for (final o in list) Padding(padding: const EdgeInsets.only(bottom: 12), child: _orderCard(o, s))],
                ),
        ),
      ],
    );
  }

  Widget _orderCard(Map o, Session s) {
    final canProcess = s.can('lab:process');
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(o['orderNo'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              StatusChip(o['status']),
              if (o['priority'] == 'URGENT') const StatusChip('URGENT'),
              Text('${Fmt.patientName(o['patient'])} · ${o['patient']['mrn']} · ${o['patient']['age']} yrs · ${Fmt.label(o['patient']['gender'])}'),
              Text(
                'Requested ${Fmt.dateTime(o['createdAt'])} by ${o['doctor'] != null ? Fmt.doctorName(o['doctor']) : o['orderedBy']}',
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ),
          if (o['notes'] != null && o['notes'] != '')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Note: ${o['notes']}', style: const TextStyle(fontStyle: FontStyle.italic)),
            ),
          const SizedBox(height: 8),
          TableCard(
            columns: const ['Test', 'Sample', 'Sample ID', 'Result', 'Flag', 'Status', ''],
            rows: [
              for (final i in o['items'])
                DataRow(
                  cells: [
                    DataCell(Text(i['test']['name'])),
                    DataCell(Text(i['test']['sampleType'])),
                    DataCell(Text(i['sampleId'] ?? '-')),
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: Tooltip(
                          message: i['resultValue'] ?? '',
                          child: Text(
                            i['resultValue'] == null ? '-' : '${i['resultValue']} ${i['test']['unit'] ?? ''}'.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    DataCell(i['flag'] == null ? const Text('-') : StatusChip(i['flag'])),
                    DataCell(StatusChip(i['status'])),
                    DataCell(
                      !canProcess
                          ? const SizedBox()
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (i['status'] == 'REQUESTED')
                                  TextButton(
                                    onPressed: () => _act(api.patch('/lab/items/${i['id']}/collect'), 'Sample collected'),
                                    child: const Text('Collect sample'),
                                  ),
                                if (i['status'] == 'SAMPLE_COLLECTED' || i['status'] == 'RESULTED')
                                  TextButton(onPressed: () => _result(i, o), child: Text(i['status'] == 'RESULTED' ? 'Edit result' : 'Enter result')),
                                if (i['status'] == 'RESULTED')
                                  FilledButton.tonal(
                                    onPressed: () => _act(api.patch('/lab/items/${i['id']}/verify'), 'Result verified'),
                                    child: const Text('Verify'),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (o['status'] == 'REQUESTED' && s.canAny(['lab:order', 'lab:process']))
                TextButton(
                  onPressed: () async {
                    if (await confirm(context, 'Cancel request ${o['orderNo']}?', 'The tests will be cancelled.', danger: true)) {
                      _act(api.post('/lab/orders/${o['id']}/cancel'), 'Request cancelled');
                    }
                  },
                  child: const Text('Cancel request'),
                ),
              OutlinedButton.icon(
                onPressed: () => runAction(
                  context,
                  () async => saveFile(await api.bytes('/lab/orders/${o['id']}/report.pdf'), '${o['orderNo']}.pdf', 'application/pdf', open: true),
                ),
                icon: const Icon(Icons.print_outlined, size: 18),
                label: const Text('Report (PDF)'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _act(Future f, String msg) async {
    if (await runAction(context, () => f, success: msg) != null) _refresh();
  }

  /// Report lines of a test (units, reference ranges). Older tests without them have one line.
  List<Map<String, dynamic>> _params(Map test) {
    final raw = test['parameters'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final d = jsonDecode(raw);
        return [for (final p in d['params']) Map<String, dynamic>.from(p)];
      } catch (_) {}
    }
    return [
      {'name': test['name'], 'unit': test['unit'], 'ref': test['referenceRange']},
    ];
  }

  String _ref(Map p, bool female) {
    if ((p['ref'] ?? '') != '') return p['ref'];
    if (p['normal'] != null) return p['normal'];
    final lo = female && p['lowF'] != null ? p['lowF'] : p['low'];
    final hi = female && p['highF'] != null ? p['highF'] : p['high'];
    String n(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    if (lo != null && hi != null) {
      int dec(num v) {
        final s = v.toString();
        return v == v.roundToDouble() ? 0 : s.length - s.indexOf('.') - 1;
      }
      var dp = dec(lo) > dec(hi) ? dec(lo) : dec(hi);
      if (dp == 0 && hi <= 20) dp = 1;
      return '${(lo as num).toStringAsFixed(dp)} - ${(hi as num).toStringAsFixed(dp)}';
    }
    if (hi != null) return '< ${n(hi)}';
    if (lo != null) return '> ${n(lo)}';
    return '';
  }

  String _flag(Map p, bool female, String v) {
    v = v.trim();
    if (v.isEmpty) return '';
    if (p['normal'] != null) return v.toLowerCase() == '${p['normal']}'.toLowerCase() ? '' : '*';
    final m = RegExp(r'^[<>]?\s*(-?\d+(\.\d+)?)').firstMatch(v.replaceAll(',', ''));
    if (m == null) return '';
    final x = double.parse(m.group(1)!);
    final lo = female && p['lowF'] != null ? p['lowF'] : p['low'];
    final hi = female && p['highF'] != null ? p['highF'] : p['high'];
    if (lo != null && x < lo) return 'L';
    if (hi != null && x > hi) return 'H';
    return '';
  }

  Future<void> _result(Map i, Map order) async {
    final params = _params(i['test']);
    final female = order['patient']?['gender'] == 'FEMALE';
    Map<String, dynamic> old = {};
    if (i['results'] is String && (i['results'] as String).isNotEmpty) {
      try {
        old = Map<String, dynamic>.from(jsonDecode(i['results']));
      } catch (_) {}
    } else if (i['resultValue'] != null && params.length == 1) {
      old = {params.first['name']: i['resultValue']};
    }
    final ctrls = {for (final p in params) p['name'] as String: TextEditingController(text: '${old[p['name']] ?? ''}')};
    final remarks = TextEditingController(text: i['remarks'] ?? '');
    String flag = i['flag'] == 'CRITICAL' ? 'CRITICAL' : 'AUTO';
    final r = await showFormDialog(
      context,
      title: 'Results — ${i['test']['name']}',
      width: 640,
      body: (ctx, setState) {
        String? section;
        final rows = <Widget>[];
        for (final p in params) {
          if (p['section'] != null && p['section'] != section) {
            section = p['section'];
            rows.add(Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Text(section!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1, color: AppColors.muted)),
            ));
          }
          final c = ctrls[p['name']]!;
          final f = _flag(p, female, c.text);
          rows.add(Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(flex: 4, child: Text(p['name'], style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: c,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(isDense: true, hintText: p['normal'] ?? '', border: const OutlineInputBorder()),
                  ),
                ),
                SizedBox(
                  width: 30,
                  child: Text(f, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: f.isEmpty ? null : Colors.red.shade700)),
                ),
                Expanded(flex: 2, child: Text(p['unit'] ?? '', style: const TextStyle(color: AppColors.muted))),
                Expanded(flex: 3, child: Text(_ref(p, female), style: const TextStyle(color: AppColors.muted))),
              ],
            ),
          ));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter each result. Values outside the ${female ? 'female' : 'adult'} reference range are marked H (high) or L (low) automatically.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            ...rows,
            const SizedBox(height: 10),
            const Text('Overall flag', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final f in ['AUTO', 'NORMAL', 'LOW', 'HIGH', 'CRITICAL'])
                  ChoiceChip(
                    label: Text(f == 'AUTO' ? 'Automatic' : Fmt.label(f)),
                    selected: flag == f,
                    onSelected: (_) => setState(() => flag = f),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Field(remarks, 'Comment (printed on the report)', maxLines: 2),
          ],
        );
      },
      onSave: () {
        final values = {for (final e in ctrls.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()};
        if (values.isEmpty) throw ApiError(400, 'Enter at least one result');
        return api.post('/lab/items/${i['id']}/result', {'values': values, 'flag': flag == 'AUTO' ? null : flag, 'remarks': remarks.text});
      },
    );
    if (r != null) _refresh();
  }
  Future<void> _newOrder() async {
    final tests = await api.get('/lab/tests') as List;
    if (!mounted) return;
    Map<String, dynamic>? p;
    final sel = <int>{};
    String priority = 'ROUTINE';
    final cur = context.read<Session>().currency;
    final r = await showFormDialog(
      context,
      title: 'New test request (walk-in)',
      width: 620,
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PatientPicker(onSelected: (v) => p = v),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'ROUTINE', label: Text('Routine')),
              ButtonSegment(value: 'URGENT', label: Text('Urgent')),
            ],
            selected: {priority},
            onSelectionChanged: (v) => setState(() => priority = v.first),
          ),
          SizedBox(
            height: 300,
            child: ListView(
              children: [
                for (final t in tests)
                  CheckboxListTile(
                    dense: true,
                    value: sel.contains(t['id']),
                    onChanged: (v) => setState(() => v! ? sel.add(t['id']) : sel.remove(t['id'])),
                    title: Text(t['name']),
                    secondary: Text(Fmt.money(t['price'], cur)),
                  ),
              ],
            ),
          ),
        ],
      ),
      onSave: () {
        if (p == null) throw ApiError(400, 'Select a patient');
        if (sel.isEmpty) throw ApiError(400, 'Choose at least one test');
        return api.post('/lab/orders', {'patientId': p!['id'], 'testIds': sel.toList(), 'priority': priority});
      },
    );
    if (r != null && mounted) {
      showSnack(context, 'Request ${r['orderNo']} created and billed');
      setState(() {
        _status = 'OPEN';
        _v++;
      });
    }
  }

  Widget _catalogue(Session s) {
    final manage = s.can('lab:manage');
    return AppCard(
      title: 'Available tests',
      actions: [if (manage) FilledButton.tonalIcon(onPressed: () => _testForm(), icon: const Icon(Icons.add), label: const Text('Add test'))],
      child: Loader<dynamic>(
        key: ValueKey('t$_v'),
        load: () => api.get('/lab/tests', query: {'includeInactive': true}),
        builder: (context, list, _) => TableCard(
          columns: ['Code', 'Test', 'Sample', 'Unit', 'Reference range', 'Price', 'Status', if (manage) ''],
          rows: [
            for (final t in list)
              DataRow(
                cells: [
                  DataCell(Text(t['code'])),
                  DataCell(Text(t['name'])),
                  DataCell(Text(t['sampleType'])),
                  DataCell(Text(t['unit'] ?? '')),
                  DataCell(Text(t['referenceRange'] ?? '')),
                  DataCell(Text(Fmt.money(t['price'], s.currency))),
                  DataCell(StatusChip(t['active'] == true ? 'ACTIVE' : 'INACTIVE')),
                  if (manage) DataCell(IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _testForm(t))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _testForm([Map? t]) async {
    final c = {
      for (final k in ['code', 'name', 'sampleType', 'unit', 'referenceRange', 'price']) k: TextEditingController(text: t?[k]?.toString() ?? ''),
    };
    bool active = t?['active'] ?? true;
    final r = await showFormDialog(
      context,
      title: t == null ? 'Add test' : 'Edit ${t['name']}',
      body: (ctx, setState) => Column(
        children: [
          Row(
            children: [
              SizedBox(width: 140, child: Field(c['code']!, 'Code', required: true)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['name']!, 'Test name', required: true)),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['sampleType']!, 'Sample type', required: true, hint: 'Blood, Urine...')),
              const SizedBox(width: 12),
              Expanded(child: Field(c['unit']!, 'Unit')),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['referenceRange']!, 'Reference range')),
              const SizedBox(width: 12),
              Expanded(child: Field(c['price']!, 'Price', required: true, keyboard: TextInputType.number)),
            ],
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: active, onChanged: (v) => setState(() => active = v)),
        ],
      ),
      onSave: () {
        final body = <String, dynamic>{for (final e in c.entries) e.key: e.value.text.trim()}
          ..['price'] = num.parse(c['price']!.text)
          ..['active'] = active;
        return t == null ? api.post('/lab/tests', body) : api.put('/lab/tests/${t['id']}', body);
      },
    );
    if (r != null) _refresh();
  }
}
