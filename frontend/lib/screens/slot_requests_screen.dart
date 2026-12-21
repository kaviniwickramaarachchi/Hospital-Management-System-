import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// "Request a slot" forms sent from the public website.
/// Reception, the patient manager and the administrator accept, reject or edit; only the administrator deletes.
class SlotRequestsScreen extends StatefulWidget {
  const SlotRequestsScreen({super.key});
  @override
  State<SlotRequestsScreen> createState() => _SlotRequestsScreenState();
}

class _SlotRequestsScreenState extends State<SlotRequestsScreen> {
  final _loader = GlobalKey<LoaderState<dynamic>>();
  bool _handled = false;
  void _reload() => _loader.currentState?.reload();

  Future<void> _decide(dynamic r, bool accept) async {
    final note = TextEditingController();
    final res = await showFormDialog(
      context,
      title: accept ? 'Accept request' : 'Reject request',
      saveLabel: accept ? 'Accept' : 'Reject',
      body: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            accept
                ? 'Accept the request from ${r['fullName']}. Call them on ${r['phone']} to confirm a time, then book it in Appointments.'
                : 'Reject the request from ${r['fullName']}.',
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 12),
          Field(note, accept ? 'Note (e.g. booked with Dr. Perera, 14 Dec 10 AM)' : 'Reason (optional)'),
        ],
      ),
      onSave: () => api.post('/slot-requests/${r['id']}/${accept ? 'accept' : 'reject'}', {'note': note.text.trim()}),
    );
    if (res != null && mounted) {
      showSnack(context, accept ? 'Request accepted' : 'Request rejected');
      _reload();
    }
  }

  Future<void> _edit(dynamic r) async {
    final name = TextEditingController(text: r['fullName']);
    final email = TextEditingController(text: r['email'] ?? '');
    final phone = TextEditingController(text: r['phone']);
    final service = TextEditingController(text: r['service'] ?? '');
    final msg = TextEditingController(text: r['message'] ?? '');
    DateTime? date = Fmt.parse(r['preferredDate']);
    final res = await showFormDialog(
      context,
      title: 'Edit request',
      saveLabel: 'Update',
      body: (_, setState) => Column(
        children: [
          Field(name, 'Full name', required: true),
          Field(phone, 'Phone number', required: true, keyboard: TextInputType.phone),
          Field(email, 'Email', keyboard: TextInputType.emailAddress),
          Field(service, 'Service'),
          DateField(label: 'Preferred date', value: date, first: DateTime(2020), onChanged: (d) => setState(() => date = d)),
          Field(msg, 'Message', maxLines: 4),
        ],
      ),
      onSave: () => api.put('/slot-requests/${r['id']}', {
        'fullName': name.text.trim(),
        'phone': phone.text.trim(),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'service': service.text.trim(),
        'preferredDate': date == null ? null : Fmt.iso(date!),
        'message': msg.text.trim(),
      }),
    );
    if (res != null && mounted) {
      showSnack(context, 'Request updated');
      _reload();
    }
  }

  Future<void> _delete(dynamic r) async {
    if (!await confirm(context, 'Delete request', 'Delete the request from ${r['fullName']}? This cannot be undone.', ok: 'Delete', danger: true)) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () => api.delete('/slot-requests/${r['id']}'), success: 'Request deleted');
    if (ok != null) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final admin = s.isAdmin;
    final canEdit = admin || s.role == 'RECEPTIONIST' || s.isPatientManager;
    return PageBody(
      children: [
        PageHeader(
          'Appointment slot requests',
          subtitle: 'Sent from the "Request a slot" form on the website. Call the person to confirm a time, then accept.',
          actions: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Waiting')),
                ButtonSegment(value: true, label: Text('Handled')),
              ],
              selected: {_handled},
              onSelectionChanged: (v) {
                setState(() => _handled = v.first);
                _reload();
              },
            ),
            OutlinedButton.icon(onPressed: _reload, icon: const Icon(Icons.refresh, size: 18), label: const Text('Refresh')),
          ],
        ),
        Loader<dynamic>(
          key: _loader,
          load: () => api.get('/slot-requests', query: {'status': _handled ? 'HANDLED' : 'NEW'}),
          builder: (context, list, _) {
            if ((list as List).isEmpty) {
              return AppCard(child: EmptyState(_handled ? 'No handled requests yet' : 'No slot requests are waiting', icon: Icons.event_note_outlined));
            }
            return Column(
              children: [
                for (final r in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: AppCard(
                      title: '${r['fullName']}',
                      actions: [StatusChip(r['status'] == 'NEW' ? 'PENDING' : r['status'])],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 28,
                            runSpacing: 6,
                            children: [
                              _info(Icons.phone_outlined, 'Phone', r['phone']),
                              _info(Icons.mail_outline, 'Email', r['email']),
                              _info(Icons.medical_services_outlined, 'Service', r['service']),
                              _info(Icons.event_outlined, 'Preferred date', r['preferredDate'] == null ? 'Any day' : Fmt.date(r['preferredDate'])),
                              _info(Icons.schedule, 'Sent', Fmt.dateTime(r['createdAt'])),
                              if (r['handledBy'] != null) _info(Icons.person_outline, 'Handled by', r['handledBy']),
                            ],
                          ),
                          if ((r['message'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: AppColors.blueSoft, borderRadius: BorderRadius.circular(10)),
                              child: Text('${r['message']}', style: const TextStyle(height: 1.5)),
                            ),
                          ],
                          if ((r['staffNote'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text('Note: ${r['staffNote']}', style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
                          ],
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (admin)
                                OutlinedButton.icon(
                                  onPressed: () => _delete(r),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  label: const Text('Delete'),
                                ),
                              if (canEdit) OutlinedButton.icon(onPressed: () => _edit(r), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')),
                              if (r['status'] == 'NEW') ...[
                                OutlinedButton.icon(
                                  onPressed: () => _decide(r, false),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  label: const Text('Reject'),
                                ),
                                FilledButton.icon(
                                  onPressed: () => _decide(r, true),
                                  style: FilledButton.styleFrom(backgroundColor: AppColors.yellow, foregroundColor: const Color(0xFF0D2340)),
                                  icon: const Icon(Icons.check_rounded, size: 18),
                                  label: const Text('Accept'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _info(IconData icon, String label, dynamic value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: AppColors.muted),
      const SizedBox(width: 6),
      Text('$label: ', style: const TextStyle(color: AppColors.muted)),
      Text(value == null || '$value'.isEmpty ? '-' : '$value', style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  );
}
