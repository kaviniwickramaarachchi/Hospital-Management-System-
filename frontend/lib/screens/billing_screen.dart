import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/download.dart';
import '../core/fmt.dart';
import '../core/open_link.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'patients_screen.dart' show Pager;

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  String? _status;
  String _q = '';
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return PageBody(
      children: [
        PageHeader(
          'Billing',
          subtitle: 'Invoices for consultation, laboratory, pharmacy and admission charges',
          actions: [
            if (s.can('billing:write'))
              FilledButton.icon(
                onPressed: () async {
                  Map<String, dynamic>? p;
                  final inv = await showFormDialog(
                    context,
                    title: 'Generate bill',
                    saveLabel: 'Open bill',
                    body: (ctx, setState) => Column(
                      children: [
                        const Text(
                          'Opens the patient\'s current bill. Consultation, lab and pharmacy charges are added to it automatically.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 12),
                        PatientPicker(onSelected: (v) => p = v),
                      ],
                    ),
                    onSave: () {
                      if (p == null) throw ApiError(400, 'Select a patient');
                      return api.post('/invoices', {'patientId': p!['id']});
                    },
                  );
                  if (inv != null && context.mounted) context.go('/billing/${inv['id']}');
                },
                icon: const Icon(Icons.receipt_long),
                label: const Text('Generate bill'),
              ),
          ],
        ),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SearchBox(
                hint: 'Invoice no, MRN or patient name',
                onChanged: (v) => setState(() {
                  _q = v;
                  _page = 0;
                }),
              ),
              for (final st in [
                (null, 'All'),
                ('OPEN', 'Open'),
                ('ISSUED', 'Awaiting payment'),
                ('PARTIALLY_PAID', 'Partially paid'),
                ('PAID', 'Paid'),
                ('CANCELLED', 'Cancelled'),
              ])
                ChoiceChip(
                  label: Text(st.$2),
                  selected: _status == st.$1,
                  onSelected: (_) => setState(() {
                    _status = st.$1;
                    _page = 0;
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Loader<dynamic>(
            key: ValueKey('$_status$_q$_page'),
            load: () => api.get('/invoices', query: {'status': _status, 'q': _q, 'page': _page, 'size': 15}),
            builder: (context, d, _) => Column(
              children: [
                TableCard(
                  columns: const ['Invoice', 'Date', 'Patient', 'Items', 'Total', 'Paid', 'Balance', 'Status'],
                  empty: 'No invoices found',
                  rows: [
                    for (final i in d['content'])
                      DataRow(
                        onSelectChanged: (_) => context.go('/billing/${i['id']}'),
                        cells: [
                          DataCell(Text(i['invoiceNo'], style: const TextStyle(fontWeight: FontWeight.w600))),
                          DataCell(Text(Fmt.date(i['createdAt']))),
                          DataCell(Text('${Fmt.patientName(i['patient'])}\n${i['patient']['mrn']}')),
                          DataCell(Text('${(i['items'] as List).length}${i['admissionId'] != null ? ' · inpatient' : ''}')),
                          DataCell(Text(Fmt.money(i['total'], s.currency))),
                          DataCell(Text(Fmt.money(i['paidAmount'], s.currency))),
                          DataCell(
                            Text(
                              Fmt.money(i['balance'], s.currency),
                              style: TextStyle(fontWeight: FontWeight.w700, color: (i['balance'] as num) > 0 ? AppColors.danger : null),
                            ),
                          ),
                          DataCell(StatusChip(i['status'])),
                        ],
                      ),
                  ],
                ),
                Pager(page: _page, totalPages: d['totalPages'] ?? 1, total: d['totalElements'] ?? 0, onPage: (p) => setState(() => _page = p)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class InvoiceScreen extends StatefulWidget {
  final int id;
  const InvoiceScreen({super.key, required this.id});

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  int _v = 0;
  void _refresh() => setState(() => _v++);

  Future<void> _pdf(String path, String name) =>
      runAction(context, () async => saveFile(await api.bytes(path), '$name.pdf', 'application/pdf', open: true)).then((_) {});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final cur = s.currency;
    final write = s.can('billing:write');
    return Loader<dynamic>(
      key: ValueKey(_v),
      load: () => api.get('/invoices/${widget.id}'),
      builder: (context, d, _) {
        final inv = d['invoice'];
        final payments = d['payments'] as List;
        final st = inv['status'];
        final payable = st == 'OPEN' || st == 'ISSUED' || st == 'PARTIALLY_PAID';
        return PageBody(
          children: [
            PageHeader(
              'Invoice ${inv['invoiceNo']}',
              subtitle: '${Fmt.patientName(inv['patient'])} · ${inv['patient']['mrn']}${inv['admissionId'] != null ? ' · inpatient bill' : ''}',
              actions: [
                OutlinedButton.icon(onPressed: () => context.go('/billing'), icon: const Icon(Icons.arrow_back, size: 18), label: const Text('All invoices')),
                OutlinedButton.icon(
                  onPressed: () => _pdf('/invoices/${inv['id']}/pdf', inv['invoiceNo']),
                  icon: const Icon(Icons.print_outlined, size: 18),
                  label: const Text('Print invoice'),
                ),
                if (write && st == 'OPEN')
                  OutlinedButton.icon(onPressed: () => _issue(inv), icon: const Icon(Icons.task_alt, size: 18), label: const Text('Finalise bill')),
                if (write && payable && (inv['total'] as num) > 0)
                  OutlinedButton.icon(onPressed: () => _payOnline(inv), icon: const Icon(Icons.credit_card_rounded, size: 18), label: const Text('Pay by card (online)')),
                if (write && payable && (inv['total'] as num) > 0)
                  FilledButton.icon(onPressed: () => _pay(inv), icon: const Icon(Icons.payments_outlined, size: 18), label: const Text('Receive payment')),
              ],
            ),
            LayoutBuilder(
              builder: (context, c) {
                final items = AppCard(
                  title: 'Charges',
                  actions: [
                    if (write && st == 'OPEN')
                      TextButton.icon(onPressed: () => _addItem(inv), icon: const Icon(Icons.add, size: 18), label: const Text('Add charge')),
                  ],
                  child: TableCard(
                    columns: ['Description', 'Type', 'Qty', 'Unit price', 'Amount', if (write && st == 'OPEN') ''],
                    empty: 'No charges yet',
                    rows: [
                      for (final i in inv['items'])
                        DataRow(
                          cells: [
                            DataCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 240),
                                child: Text(i['description'], overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            DataCell(Text(Fmt.label(i['sourceType']))),
                            DataCell(Text('${i['qty']}')),
                            DataCell(Text(Fmt.money(i['unitPrice'], cur))),
                            DataCell(Text(Fmt.money(i['amount'], cur), style: const TextStyle(fontWeight: FontWeight.w600))),
                            if (write && st == 'OPEN')
                              DataCell(
                                IconButton(
                                  tooltip: 'Remove',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                                  onPressed: () async {
                                    if (await confirm(context, 'Remove charge?', i['description'], danger: true) && context.mounted) {
                                      if (await runAction(context, () => api.delete('/invoices/${inv['id']}/items/${i['id']}')) != null) _refresh();
                                    }
                                  },
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                );
                final summary = Column(
                  children: [
                    AppCard(
                      title: 'Summary',
                      actions: [StatusChip(st)],
                      child: Column(
                        children: [
                          _line('Subtotal', Fmt.money(inv['subtotal'], cur)),
                          _line('Discount', '- ${Fmt.money(inv['discount'], cur)}'),
                          const Divider(),
                          _line('Total', Fmt.money(inv['total'], cur), bold: true),
                          _line('Paid', Fmt.money(inv['paidAmount'], cur)),
                          _line(
                            'Balance due',
                            Fmt.money(inv['balance'], cur),
                            bold: true,
                            color: (inv['balance'] as num) > 0 ? AppColors.danger : AppColors.success,
                          ),
                          const SizedBox(height: 8),
                          KeyValue('Created', Fmt.dateTime(inv['createdAt'])),
                          KeyValue('Issued', inv['issuedAt'] == null ? 'Not yet' : '${Fmt.dateTime(inv['issuedAt'])} by ${inv['issuedBy']}'),
                          if (write && (st == 'OPEN' || st == 'ISSUED') && (inv['paidAmount'] as num) == 0)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                                onPressed: () async {
                                  if (await confirm(context, 'Cancel invoice?', 'This cannot be undone.', danger: true) && context.mounted) {
                                    if (await runAction(context, () => api.post('/invoices/${inv['id']}/cancel'), success: 'Invoice cancelled') != null) {
                                      _refresh();
                                    }
                                  }
                                },
                                child: const Text('Cancel invoice'),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      title: 'Payments',
                      child: payments.isEmpty
                          ? const EmptyState('No payments yet', icon: Icons.payments_outlined)
                          : Column(
                              children: [
                                for (final p in payments)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.check_circle, color: AppColors.success),
                                    title: Text('${Fmt.money(p['amount'], cur)} · ${Fmt.label(p['method'])}'),
                                    subtitle: Text(
                                      '${p['receiptNo']} · ${Fmt.dateTime(p['receivedAt'])} · ${p['receivedBy']}${p['reference'] != null ? ' · ${p['reference']}' : ''}',
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Print receipt',
                                      icon: const Icon(Icons.print_outlined),
                                      onPressed: () => _pdf('/payments/${p['id']}/receipt', p['receiptNo']),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                );
                if (c.maxWidth < 1000) return Column(children: [items, const SizedBox(height: 16), summary]);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: items),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: summary),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _line(String k, String v, {bool bold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(k, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.normal)),
        const Spacer(),
        Text(
          v,
          style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontSize: bold ? 16 : 14, color: color),
        ),
      ],
    ),
  );

  Future<void> _addItem(Map inv) async {
    final desc = TextEditingController();
    final qty = TextEditingController(text: '1');
    final price = TextEditingController();
    final r = await showFormDialog(
      context,
      title: 'Add charge',
      body: (ctx, setState) => Column(
        children: [
          Field(desc, 'Description', required: true, hint: 'e.g. Dressing, ECG, ambulance'),
          Row(
            children: [
              SizedBox(width: 100, child: Field(qty, 'Qty', required: true, keyboard: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(child: Field(price, 'Unit price', required: true, keyboard: TextInputType.number)),
            ],
          ),
        ],
      ),
      onSave: () => api.post('/invoices/${inv['id']}/items', {'description': desc.text, 'qty': int.parse(qty.text), 'unitPrice': num.parse(price.text)}),
    );
    if (r != null) _refresh();
  }

  Future<void> _issue(Map inv) async {
    final discount = TextEditingController(text: '0');
    final r = await showFormDialog(
      context,
      title: 'Finalise bill',
      saveLabel: 'Finalise',
      body: (ctx, setState) => Column(
        children: [
          KeyValue('Subtotal', Fmt.money(inv['subtotal'], context.read<Session>().currency)),
          Field(discount, 'Discount', keyboard: TextInputType.number),
          const Text('No more charges can be added after finalising.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
      onSave: () => api.post('/invoices/${inv['id']}/issue', {'discount': num.tryParse(discount.text) ?? 0}),
    );
    if (r != null) _refresh();
  }

  /// Card payment through the payment gateway (test checkout until PayHere is set up). The page opens in a new tab.
  Future<void> _payOnline(Map inv) async {
    final s = context.read<Session>();
    if (s.settings['onlinePayments'] != true) {
      showSnack(context, 'Online payments are not set up. Record the card payment with Receive payment instead.', error: true);
      return;
    }
    final test = s.settings['paymentMode'] == 'TEST';
    final amount = Fmt.money(inv['status'] == 'OPEN' ? inv['total'] : inv['balance'], s.currency);
    if (!await confirm(
      context,
      'Pay by card online',
      'Open the payment page for $amount on ${inv['invoiceNo']}${test ? '. Test mode: no real card is used and no money is taken' : ''}. The bill is marked paid when the payment is confirmed.',
      ok: 'Open payment page',
    )) {
      return;
    }
    if (!mounted) return;
    final r = await runAction(context, () => api.post('/invoices/${inv['id']}/online-payment'));
    if (r == null || !mounted) return;
    final fields = {for (final e in (r['fields'] as Map).entries) '${e.key}': '${e.value ?? ''}'};
    if (!postForm('${r['action']}', fields, newTab: true)) {
      showSnack(context, 'Online payment works in the web browser version only', error: true);
      return;
    }
    showSnack(context, 'The payment page opened in a new tab. This bill updates when the payment is confirmed. If nothing opened, allow pop-ups for this site.');
    for (var i = 0; i < 60 && mounted; i++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      try {
        final o = await api.get('/invoices/online/${r['orderId']}');
        final st = o['status'];
        if (st == 'SUCCESS' && mounted) {
          showSnack(context, 'Payment received. Receipt ${o['receiptNo']}');
          _refresh();
          return;
        }
        if ((st == 'FAILED' || st == 'CANCELLED') && mounted) {
          showSnack(context, 'The payment was not completed', error: true);
          return;
        }
      } catch (_) {
        return;
      }
    }
  }

  Future<void> _pay(Map inv) async {
    final amount = TextEditingController(text: '${inv['status'] == 'OPEN' ? inv['total'] : inv['balance']}');
    final ref = TextEditingController();
    String method = 'CASH';
    final p = await showFormDialog(
      context,
      title: 'Receive payment',
      saveLabel: 'Record payment',
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyValue('Balance due', Fmt.money(inv['status'] == 'OPEN' ? inv['total'] : inv['balance'], context.read<Session>().currency)),
          Field(amount, 'Amount', required: true, keyboard: TextInputType.number),
          Wrap(
            spacing: 6,
            children: [
              for (final m in [('CASH', 'Cash'), ('CARD', 'Card'), ('BANK_TRANSFER', 'Bank transfer'), ('INSURANCE', 'Insurance')])
                ChoiceChip(label: Text(m.$2), selected: method == m.$1, onSelected: (_) => setState(() => method = m.$1)),
            ],
          ),
          const SizedBox(height: 14),
          if (method != 'CASH') Field(ref, 'Reference', hint: 'Card slip / transfer / claim number'),
          if (inv['status'] == 'OPEN')
            const Text('The bill will be finalised before the payment is recorded.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
      onSave: () =>
          api.post('/invoices/${inv['id']}/payments', {'amount': num.parse(amount.text), 'method': method, 'reference': ref.text.isEmpty ? null : ref.text}),
    );
    if (p != null && mounted) {
      _refresh();
      final print = await confirm(
        context,
        'Payment recorded',
        'Receipt ${p['receiptNo']} for ${Fmt.money(p['amount'], context.read<Session>().currency)}. Print the receipt now?',
        ok: 'Print receipt',
      );
      if (print) _pdf('/payments/${p['id']}/receipt', p['receiptNo']);
    }
  }
}
