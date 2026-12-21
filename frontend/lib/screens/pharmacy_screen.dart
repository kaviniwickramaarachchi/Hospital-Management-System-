import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class PharmacyScreen extends StatefulWidget {
  const PharmacyScreen({super.key});

  @override
  State<PharmacyScreen> createState() => _PharmacyScreenState();
}

class _PharmacyScreenState extends State<PharmacyScreen> {
  int _v = 0;
  String _q = '';
  void _refresh() => setState(() => _v++);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final manage = s.can('pharmacy:manage');
    return DefaultTabController(
      length: 5,
      child: PageBody(
        children: [
          PageHeader(
            'Pharmacy',
            subtitle: 'Prescriptions, medicine inventory, stock and expiry',
            actions: [
              if (manage) OutlinedButton.icon(onPressed: () => _receive(), icon: const Icon(Icons.add_box_outlined), label: const Text('Receive stock')),
              if (manage) FilledButton.icon(onPressed: () => _medicineForm(), icon: const Icon(Icons.add), label: const Text('Add medicine')),
            ],
          ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Prescriptions'),
              Tab(text: 'Medicines'),
              Tab(text: 'Stock batches'),
              Tab(text: 'Alerts'),
              Tab(text: 'Stock movements'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 1000,
            child: TabBarView(
              children: [
                SingleChildScrollView(child: _prescriptions(manage)),
                SingleChildScrollView(child: _medicines(s, manage)),
                SingleChildScrollView(child: _batches(manage)),
                SingleChildScrollView(child: _alerts(manage)),
                SingleChildScrollView(child: _movements()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _prescriptions(bool manage) => Loader<dynamic>(
    key: ValueKey('p$_v'),
    load: () => api.get('/pharmacy/prescriptions'),
    builder: (context, list, _) => (list as List).isEmpty
        ? const AppCard(child: EmptyState('No prescriptions waiting', icon: Icons.check_circle_outline))
        : Column(
            children: [
              for (final rx in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(rx['prescriptionNo'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            StatusChip(rx['status']),
                            Text('${Fmt.patientName(rx['patient'])} · ${rx['patient']['mrn']}'),
                            Text('${Fmt.doctorName(rx['doctor'])} · ${Fmt.dateTime(rx['createdAt'])}', style: const TextStyle(color: AppColors.muted)),
                            if (rx['encounter']?['type'] == 'IPD') const StatusChip('ADMITTED'),
                          ],
                        ),
                        if (rx['patient']['allergies'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'Allergies: ${rx['patient']['allergies']}',
                              style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                            ),
                          ),
                        const SizedBox(height: 8),
                        for (final i in rx['items'])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              '• ${i['medicine']['displayName']} — ${i['dose']}, ${i['frequency']}, ${i['durationDays']} days · qty ${i['quantity']} (dispensed ${i['dispensedQty']})',
                            ),
                          ),
                        if (manage)
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(onPressed: () => _dispense(rx), icon: const Icon(Icons.medication), label: const Text('Dispense')),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );

  Future<void> _dispense(Map rx) async {
    final items = (rx['items'] as List).where((i) => i['dispensedQty'] < i['quantity']).toList();
    final qty = {for (final i in items) i['id']: TextEditingController(text: '${i['quantity'] - i['dispensedQty']}')};
    final r = await showFormDialog(
      context,
      title: 'Dispense ${rx['prescriptionNo']}',
      saveLabel: 'Dispense & bill',
      width: 600,
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Patient: ${Fmt.patientName(rx['patient'])}', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text('Stock is taken from the batch that expires first. Enter 0 to skip an item.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 12),
          for (final i in items)
            Row(
              children: [
                Expanded(
                  child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('${i['medicine']['displayName']}\n${i['dose']} · ${i['frequency']}')),
                ),
                SizedBox(width: 110, child: Field(qty[i['id']]!, 'Quantity', keyboard: TextInputType.number, required: true)),
              ],
            ),
        ],
      ),
      onSave: () => api.post('/pharmacy/prescriptions/${rx['id']}/dispense', {
        'lines': [
          for (final i in items) {'itemId': i['id'], 'quantity': int.parse(qty[i['id']]!.text)},
        ],
      }),
    );
    if (r != null && mounted) {
      showSnack(context, r['status'] == 'DISPENSED' ? 'Prescription fully dispensed and billed' : 'Partially dispensed and billed');
      _refresh();
    }
  }

  Widget _medicines(Session s, bool manage) => AppCard(
    actions: [SearchBox(hint: 'Search medicines', onChanged: (v) => setState(() => _q = v))],
    title: 'Medicine inventory',
    child: Loader<dynamic>(
      key: ValueKey('m$_v$_q'),
      load: () => api.get('/pharmacy/medicines', query: {'q': _q}),
      builder: (context, list, _) => TableCard(
        columns: ['Code', 'Medicine', 'Brand', 'Unit price', 'In stock', 'Reorder level', 'Status', if (manage) ''],
        rows: [
          for (final m in list)
            DataRow(
              cells: [
                DataCell(Text(m['code'])),
                DataCell(Text(m['displayName'])),
                DataCell(Text(m['brandName'] ?? '')),
                DataCell(Text(Fmt.money(m['unitPrice'], s.currency))),
                DataCell(
                  Text(
                    '${m['stockOnHand']}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: m['stockOnHand'] <= m['reorderLevel'] ? AppColors.danger : null),
                  ),
                ),
                DataCell(Text('${m['reorderLevel']}')),
                DataCell(StatusChip(m['active'] != true ? 'INACTIVE' : (m['stockOnHand'] <= m['reorderLevel'] ? 'LOW' : 'OK'))),
                if (manage)
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _medicineForm(m)),
                        IconButton(tooltip: 'Receive stock', icon: const Icon(Icons.add_box_outlined), onPressed: () => _receive(m['id'])),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _batches(bool manage) => AppCard(
    title: 'Batches in stock (earliest expiry first)',
    child: Loader<dynamic>(
      key: ValueKey('b$_v'),
      load: () => api.get('/pharmacy/batches'),
      builder: (context, list, _) {
        final today = DateTime.now();
        return TableCard(
          columns: ['Medicine', 'Batch', 'Expiry', 'Quantity', 'Supplier', 'Status', if (manage) ''],
          rows: [
            for (final b in list)
              () {
                final exp = DateTime.parse(b['expiryDate']);
                final st = exp.isBefore(today) ? 'EXPIRED' : (exp.difference(today).inDays <= 90 ? 'PENDING' : 'OK');
                return DataRow(
                  cells: [
                    DataCell(Text(b['medicine']['displayName'])),
                    DataCell(Text(b['batchNo'])),
                    DataCell(Text(Fmt.date(b['expiryDate']))),
                    DataCell(Text('${b['qtyOnHand']}')),
                    DataCell(Text(b['supplier'] ?? '')),
                    DataCell(st == 'PENDING' ? const Chip(label: Text('Expiring soon'), visualDensity: VisualDensity.compact) : StatusChip(st)),
                    if (manage) DataCell(TextButton(onPressed: () => _adjust(b), child: const Text('Adjust'))),
                  ],
                );
              }(),
          ],
        );
      },
    ),
  );

  Widget _alerts(bool manage) => Loader<dynamic>(
    key: ValueKey('a$_v'),
    load: () => api.get('/pharmacy/alerts'),
    builder: (context, a, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          children: [
            StatCard(icon: Icons.block, label: 'Expired batches', value: '${(a['expired'] as List).length}', color: AppColors.danger),
            StatCard(icon: Icons.schedule, label: 'Expiring within 90 days', value: '${(a['expiringSoon'] as List).length}', color: AppColors.warning),
            StatCard(icon: Icons.trending_down, label: 'Below reorder level', value: '${(a['lowStock'] as List).length}', color: AppColors.info),
          ],
        ),
        const SizedBox(height: 16),
        AppCard(
          title: 'Expired stock',
          actions: [
            if (manage && (a['expired'] as List).isNotEmpty)
              FilledButton.tonal(
                onPressed: () async {
                  if (!await confirm(
                    context,
                    'Write off expired stock?',
                    'All expired batches will be removed from stock and recorded as write-offs.',
                    danger: true,
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  final r = await runAction(context, () => api.post('/pharmacy/stock/write-off-expired'));
                  if (r != null && context.mounted) {
                    showSnack(context, 'Wrote off ${r['units']} units from ${r['batches']} batches');
                    _refresh();
                  }
                },
                child: const Text('Write off expired'),
              ),
          ],
          child: _batchList(a['expired']),
        ),
        const SizedBox(height: 16),
        AppCard(title: 'Expiring within 90 days', child: _batchList(a['expiringSoon'])),
        const SizedBox(height: 16),
        AppCard(
          title: 'Low stock',
          child: TableCard(
            columns: const ['Medicine', 'In stock', 'Reorder level'],
            empty: 'All medicines are above reorder level',
            rows: [
              for (final l in a['lowStock'])
                DataRow(
                  cells: [
                    DataCell(Text(l['medicine']['displayName'])),
                    DataCell(
                      Text(
                        '${l['stock']}',
                        style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataCell(Text('${l['reorderLevel']}')),
                  ],
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _batchList(List l) => TableCard(
    columns: const ['Medicine', 'Batch', 'Expiry', 'Quantity'],
    empty: 'None',
    rows: [
      for (final b in l)
        DataRow(
          cells: [
            DataCell(Text(b['medicine']['displayName'])),
            DataCell(Text(b['batchNo'])),
            DataCell(Text(Fmt.date(b['expiryDate']))),
            DataCell(Text('${b['qtyOnHand']}')),
          ],
        ),
    ],
  );

  Widget _movements() => AppCard(
    title: 'Latest 100 stock movements',
    child: Loader<dynamic>(
      key: ValueKey('mv$_v'),
      load: () => api.get('/pharmacy/movements'),
      builder: (context, list, _) => TableCard(
        columns: const ['Time', 'Medicine', 'Batch', 'Type', 'Quantity', 'Reference', 'By'],
        rows: [
          for (final m in list)
            DataRow(
              cells: [
                DataCell(Text(Fmt.dateTime(m['createdAt']))),
                DataCell(Text(m['batch']['medicine']['displayName'])),
                DataCell(Text(m['batch']['batchNo'])),
                DataCell(Text(Fmt.label(m['type']))),
                DataCell(
                  Text(
                    '${m['qty'] > 0 ? '+' : ''}${m['qty']}',
                    style: TextStyle(color: m['qty'] > 0 ? AppColors.success : AppColors.danger, fontWeight: FontWeight.w700),
                  ),
                ),
                DataCell(Text(m['reference'] ?? '')),
                DataCell(Text(m['doneBy'] ?? '')),
              ],
            ),
        ],
      ),
    ),
  );

  Future<void> _medicineForm([Map? m]) async {
    final c = {
      for (final k in ['code', 'genericName', 'brandName', 'strength', 'unitPrice', 'reorderLevel']) k: TextEditingController(text: m?[k]?.toString() ?? ''),
    };
    String? form = m?['form'];
    bool active = m?['active'] ?? true;
    final r = await showFormDialog(
      context,
      title: m == null ? 'Add medicine' : 'Edit ${m['genericName']}',
      body: (ctx, setState) => Column(
        children: [
          Row(
            children: [
              SizedBox(width: 150, child: Field(c['code']!, 'Code', required: true)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['genericName']!, 'Generic name', required: true)),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['brandName']!, 'Brand name')),
              const SizedBox(width: 12),
              Expanded(child: Field(c['strength']!, 'Strength', hint: '500 mg')),
            ],
          ),
          Dropdown<String>(
            label: 'Form',
            required: true,
            value: form,
            items: [
              for (final f in ['Tablet', 'Capsule', 'Syrup', 'Injection', 'IV Infusion', 'Inhaler', 'Ointment', 'Drops', 'Sachet']) (f, f),
            ],
            onChanged: (v) => setState(() => form = v),
          ),
          Row(
            children: [
              Expanded(child: Field(c['unitPrice']!, 'Selling price per unit', required: true, keyboard: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['reorderLevel']!, 'Reorder level', required: true, keyboard: TextInputType.number)),
            ],
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: active, onChanged: (v) => setState(() => active = v)),
        ],
      ),
      onSave: () {
        final body = {
          'code': c['code']!.text.trim(),
          'genericName': c['genericName']!.text.trim(),
          'brandName': c['brandName']!.text.trim(),
          'strength': c['strength']!.text.trim(),
          'form': form,
          'unitPrice': num.parse(c['unitPrice']!.text),
          'reorderLevel': int.parse(c['reorderLevel']!.text),
          'active': active,
        };
        return m == null ? api.post('/pharmacy/medicines', body) : api.put('/pharmacy/medicines/${m['id']}', body);
      },
    );
    if (r != null) _refresh();
  }

  Future<void> _receive([int? medicineId]) async {
    final meds = await api.get('/pharmacy/medicines') as List;
    if (!mounted) return;
    int? med = medicineId;
    DateTime? expiry;
    final c = {
      for (final k in ['batchNo', 'quantity', 'costPrice', 'supplier']) k: TextEditingController(),
    };
    final r = await showFormDialog(
      context,
      title: 'Receive stock',
      saveLabel: 'Add to stock',
      body: (ctx, setState) => Column(
        children: [
          Dropdown<int>(
            label: 'Medicine',
            required: true,
            value: med,
            items: [for (final m in meds) (m['id'] as int, m['displayName'] as String)],
            onChanged: (v) => setState(() => med = v),
          ),
          Row(
            children: [
              Expanded(child: Field(c['batchNo']!, 'Batch number', required: true)),
              const SizedBox(width: 12),
              Expanded(
                child: DateField(label: 'Expiry date', required: true, value: expiry, first: DateTime.now(), onChanged: (d) => setState(() => expiry = d)),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Field(c['quantity']!, 'Quantity', required: true, keyboard: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(child: Field(c['costPrice']!, 'Cost per unit', keyboard: TextInputType.number)),
            ],
          ),
          Field(c['supplier']!, 'Supplier'),
        ],
      ),
      onSave: () => api.post('/pharmacy/stock/receive', {
        'medicineId': med,
        'batchNo': c['batchNo']!.text.trim(),
        'expiryDate': Fmt.iso(expiry!),
        'quantity': int.parse(c['quantity']!.text),
        'costPrice': num.tryParse(c['costPrice']!.text),
        'supplier': c['supplier']!.text.trim(),
      }),
    );
    if (r != null && mounted) {
      showSnack(context, 'Stock received');
      _refresh();
    }
  }

  Future<void> _adjust(Map b) async {
    final qty = TextEditingController();
    final reason = TextEditingController();
    final r = await showFormDialog(
      context,
      title: 'Adjust ${b['medicine']['displayName']} · ${b['batchNo']}',
      body: (ctx, setState) => Column(
        children: [
          KeyValue('Current quantity', '${b['qtyOnHand']}'),
          Field(qty, 'Change (+ or -)', required: true, keyboard: TextInputType.number, hint: '-5 for damaged, +10 for count correction'),
          Field(reason, 'Reason', required: true),
        ],
      ),
      onSave: () => api.post('/pharmacy/stock/adjust', {'batchId': b['id'], 'quantityChange': int.parse(qty.text), 'reason': reason.text}),
    );
    if (r != null) _refresh();
  }
}
