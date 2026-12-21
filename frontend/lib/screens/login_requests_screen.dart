import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Patient login requests from the "Create an account" form.
/// Reception and the administrator accept or reject; only the administrator edits or deletes.
class LoginRequestsScreen extends StatefulWidget {
  const LoginRequestsScreen({super.key});
  @override
  State<LoginRequestsScreen> createState() => _LoginRequestsScreenState();
}

class _LoginRequestsScreenState extends State<LoginRequestsScreen> {
  final _loader = GlobalKey<LoaderState<dynamic>>();
  void _reload() => _loader.currentState?.reload();

  Future<void> _approve(dynamic r) async {
    final ok = await runAction(context, () => api.post('/patient-requests/${r['id']}/approve'),
        success: '${r['firstName']} ${r['lastName']} can now sign in as "${r['username']}"');
    if (ok != null) _reload();
  }

  Future<void> _reject(dynamic r) async {
    if (!await confirm(context, 'Reject request',
        'Reject the login request from ${r['firstName']} ${r['lastName']}? The request and its new patient record are removed.',
        ok: 'Reject', danger: true)) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () => api.post('/patient-requests/${r['id']}/reject'), success: 'Request rejected');
    if (ok != null) _reload();
  }

  Future<void> _delete(dynamic r) async {
    if (!await confirm(context, 'Delete request', 'Delete the login request from ${r['firstName']} ${r['lastName']}? This cannot be undone.',
        ok: 'Delete', danger: true)) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () => api.delete('/patient-requests/${r['id']}'), success: 'Request deleted');
    if (ok != null) _reload();
  }

  Future<void> _edit(dynamic r) async {
    final first = TextEditingController(text: r['firstName']);
    final last = TextEditingController(text: r['lastName']);
    final nic = TextEditingController(text: r['nic'] ?? '');
    final phone = TextEditingController(text: r['phone'] ?? '');
    final email = TextEditingController(text: r['email'] ?? '');
    final user = TextEditingController(text: r['username']);
    DateTime? dob = Fmt.parse(r['dob']);
    String? gender = r['gender'];
    final res = await showFormDialog(
      context,
      title: 'Edit login request',
      saveLabel: 'Update',
      body: (_, setState) => Column(
        children: [
          Field(first, 'First name', required: true),
          Field(last, 'Last name', required: true),
          DateField(label: 'Date of birth', required: true, value: dob, last: DateTime.now(), onChanged: (d) => setState(() => dob = d)),
          Dropdown<String>(
            label: 'Gender',
            required: true,
            value: gender,
            items: const [('MALE', 'Male'), ('FEMALE', 'Female'), ('OTHER', 'Other')],
            onChanged: (v) => setState(() => gender = v),
          ),
          Field(phone, 'Mobile number', required: true, keyboard: TextInputType.phone),
          Field(nic, 'NIC'),
          Field(email, 'Email', keyboard: TextInputType.emailAddress),
          Field(user, 'Username', required: true),
        ],
      ),
      onSave: () => api.put('/patient-requests/${r['id']}', {
        'firstName': first.text.trim(),
        'lastName': last.text.trim(),
        'dob': Fmt.iso(dob!),
        'gender': gender,
        'nic': nic.text.trim(),
        'phone': phone.text.trim(),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'username': user.text.trim(),
      }),
    );
    if (res != null && mounted) {
      showSnack(context, 'Request updated');
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<Session>().isAdmin;
    return PageBody(
      children: [
        PageHeader(
          'Patient login requests',
          subtitle: 'People who created an account on the Login page. Check their details, then accept to let them sign in.',
          actions: [
            FilledButton.tonalIcon(
              onPressed: () => context.go('/slot-requests'),
              icon: const Icon(Icons.event_note_outlined, size: 18),
              label: const Text('Appointment requests from the website'),
            ),
            OutlinedButton.icon(onPressed: _reload, icon: const Icon(Icons.refresh, size: 18), label: const Text('Refresh')),
          ],
        ),
        Loader<dynamic>(
          key: _loader,
          load: () => api.get('/patient-requests'),
          builder: (context, list, _) {
            if ((list as List).isEmpty) {
              return const AppCard(child: EmptyState('No login requests are waiting', icon: Icons.how_to_reg_outlined));
            }
            return Column(
              children: [
                for (final r in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: AppCard(
                      title: '${r['firstName']} ${r['lastName']}',
                      actions: [const StatusChip('PENDING')],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 28,
                            runSpacing: 6,
                            children: [
                              _info(Icons.person_outline, 'Username', r['username']),
                              _info(Icons.cake_outlined, 'Date of birth', Fmt.date(r['dob'])),
                              _info(Icons.wc_outlined, 'Gender', Fmt.label(r['gender'])),
                              _info(Icons.phone_outlined, 'Mobile', r['phone']),
                              _info(Icons.badge_outlined, 'NIC', r['nic']),
                              _info(Icons.mail_outline, 'Email', r['email']),
                              _info(Icons.schedule, 'Requested', Fmt.dateTime(r['requestedAt'])),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (admin) ...[
                                OutlinedButton.icon(onPressed: () => _edit(r), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')),
                                OutlinedButton.icon(
                                  onPressed: () => _delete(r),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  label: const Text('Delete'),
                                ),
                              ] else
                                OutlinedButton.icon(
                                  onPressed: () => _reject(r),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  label: const Text('Reject'),
                                ),
                              FilledButton.icon(
                                onPressed: () => _approve(r),
                                style: FilledButton.styleFrom(backgroundColor: AppColors.yellow, foregroundColor: const Color(0xFF0D2340)),
                                icon: const Icon(Icons.check_rounded, size: 18),
                                label: const Text('Accept'),
                              ),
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
