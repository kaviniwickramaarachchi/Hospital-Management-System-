import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/download.dart';
import '../core/fmt.dart';
import '../core/open_link.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'staff_screen.dart' show sectionLabels;

/// Recruitment for a section: vacancies, candidates and CVs, interview invitations and hiring.
/// A section administrator only sees their own section; the Super Administrator sees all.
class RecruitmentScreen extends StatefulWidget {
  const RecruitmentScreen({super.key});

  @override
  State<RecruitmentScreen> createState() => _RecruitmentScreenState();
}

class _RecruitmentScreenState extends State<RecruitmentScreen> {
  int _v = 0;
  Map? _open; // the vacancy whose candidates are shown
  void _refresh() => setState(() => _v++);

  static const _statuses = ['NEW', 'SHORTLISTED', 'INTERVIEW', 'OFFERED', 'HIRED', 'REJECTED'];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return PageBody(
      children: [
        PageHeader(
          'Recruitment',
          subtitle: s.isAdmin
              ? 'Vacancies, CVs, interviews and hiring for every section'
              : 'Vacancies, CVs, interviews and hiring for your section only',
          actions: [FilledButton.icon(onPressed: () => _vacancyForm(), icon: const Icon(Icons.add), label: const Text('New vacancy'))],
        ),
        Loader<dynamic>(
          key: ValueKey('v$_v'),
          load: () => api.get('/recruitment/vacancies'),
          builder: (context, list, _) => list.isEmpty
              ? const AppCard(title: 'Vacancies', child: EmptyState('No vacancies yet. Add one to start recruiting.', icon: Icons.work_outline_rounded))
              : AppCard(
                  title: 'Vacancies',
                  child: TableCard(
                    columns: ['Job', if (s.isAdmin) 'Section', 'Department', 'Positions', 'Closing', 'Candidates', 'Interviews', 'Hired', 'Status', ''],
                    rows: [
                      for (final row in list)
                        DataRow(
                          selected: _open?['id'] == row['vacancy']['id'],
                          cells: [
                            DataCell(Text(row['vacancy']['title'], style: const TextStyle(fontWeight: FontWeight.w600))),
                            if (s.isAdmin) DataCell(Text(sectionLabels[row['vacancy']['section']] ?? '')),
                            DataCell(Text(row['vacancy']['department']?['name'] ?? '-')),
                            DataCell(Text('${row['vacancy']['positions']}')),
                            DataCell(Text(row['vacancy']['closingDate'] == null ? '-' : Fmt.date(row['vacancy']['closingDate']))),
                            DataCell(Text('${row['candidates']}${(row['newCandidates'] ?? 0) > 0 ? '  (${row['newCandidates']} new)' : ''}')),
                            DataCell(Text('${row['interviews']}')),
                            DataCell(Text('${row['hired']}')),
                            DataCell(StatusChip(row['vacancy']['status'])),
                            DataCell(Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(onPressed: () => setState(() => _open = row['vacancy']), child: const Text('Candidates')),
                                IconButton(tooltip: 'Edit vacancy', icon: const Icon(Icons.edit_outlined), onPressed: () => _vacancyForm(row['vacancy'])),
                              ],
                            )),
                          ],
                        ),
                    ],
                  ),
                ),
        ),
        if (_open != null) ...[const SizedBox(height: 16), _candidates(_open!)],
      ],
    );
  }

  Widget _candidates(Map v) => AppCard(
    title: 'Candidates — ${v['title']}',
    actions: [
      if (v['status'] == 'OPEN')
        FilledButton.tonalIcon(onPressed: () => _addCandidate(v), icon: const Icon(Icons.person_add_alt), label: const Text('Add candidate and CV')),
      IconButton(tooltip: 'Close', onPressed: () => setState(() => _open = null), icon: const Icon(Icons.close)),
    ],
    child: Loader<dynamic>(
      key: ValueKey('c$_v${v['id']}'),
      load: () => api.get('/recruitment/vacancies/${v['id']}/candidates'),
      builder: (context, list, _) => list.isEmpty
          ? const EmptyState('No candidates yet', icon: Icons.description_outlined)
          : TableCard(
              columns: const ['Candidate', 'Contact', 'CV', 'Rating', 'Review notes', 'Interview', 'Status', ''],
              rows: [
                for (final c in list)
                  DataRow(
                    cells: [
                      DataCell(Text(c['fullName'], style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text([c['phone'], c['email']].where((x) => x != null).join('\n'))),
                      DataCell(c['cvFileName'] == null
                          ? const Text('-')
                          : TextButton.icon(
                              onPressed: () => runAction(
                                context,
                                () async => saveFile(await api.bytes('/recruitment/candidates/${c['id']}/cv'), c['cvFileName'], c['cvContentType'] ?? 'application/octet-stream', open: true),
                              ),
                              icon: const Icon(Icons.description_outlined, size: 18),
                              label: Text(c['cvFileName'], overflow: TextOverflow.ellipsis),
                            )),
                      DataCell(Text(c['rating'] == null ? '-' : '${'★' * (c['rating'] as int)}${'☆' * (5 - (c['rating'] as int))}')),
                      DataCell(ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(c['reviewNotes'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                      )),
                      DataCell(Text(c['interviewAt'] == null
                          ? '-'
                          : '${Fmt.dateTime(c['interviewAt'])}${c['interviewLocation'] != null ? '\n${c['interviewLocation']}' : ''}${c['contactedAt'] != null ? '\nContacted' : ''}')),
                      DataCell(StatusChip(c['status'])),
                      DataCell(c['status'] == 'HIRED'
                          ? Text(c['employee'] == null ? 'Hired' : 'Hired · ${c['employee']['employeeNo']}', style: const TextStyle(color: AppColors.success))
                          : PopupMenuButton<String>(
                              onSelected: (a) => switch (a) {
                                'review' => _review(c),
                                'interview' => _interview(c, v),
                                'cv' => _replaceCv(c),
                                'hire' => _hire(c, v),
                                'reject' => _setStatus(c, 'REJECTED'),
                                'delete' => _delete(c),
                                _ => null,
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(value: 'review', child: Text('Review CV (status, rating, notes)')),
                                const PopupMenuItem(value: 'interview', child: Text('Invite for interview')),
                                const PopupMenuItem(value: 'cv', child: Text('Upload / replace CV')),
                                if (c['status'] != 'REJECTED') const PopupMenuItem(value: 'hire', child: Text('Hire')),
                                if (c['status'] != 'REJECTED') const PopupMenuItem(value: 'reject', child: Text('Reject')),
                                const PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            )),
                    ],
                  ),
              ],
            ),
    ),
  );

  Future<void> _vacancyForm([Map? v]) async {
    final s = context.read<Session>();
    final depts = await api.get('/departments') as List;
    if (!mounted) return;
    final title = TextEditingController(text: v?['title'] ?? '');
    final positions = TextEditingController(text: '${v?['positions'] ?? 1}');
    final desc = TextEditingController(text: v?['description'] ?? '');
    int? dept = v?['department']?['id'];
    String? section = v?['section'];
    String status = v?['status'] ?? 'OPEN';
    DateTime? closing = Fmt.parse(v?['closingDate']);
    final r = await showFormDialog(
      context,
      title: v == null ? 'New vacancy' : 'Edit vacancy',
      width: 620,
      body: (ctx, setState) => Column(
        children: [
          Field(title, 'Job title', required: true, hint: 'e.g. Nursing Officer, Audit Accountant, IT Support Officer'),
          if (s.isAdmin)
            Dropdown<String>(
              label: 'Section',
              required: true,
              value: section,
              items: [for (final e in sectionLabels.entries) (e.key, e.value)],
              onChanged: (x) => setState(() => section = x),
            ),
          Row(
            children: [
              Expanded(
                child: Dropdown<int>(
                  label: 'Department',
                  value: dept,
                  items: [for (final d in depts) (d['id'] as int, d['name'] as String)],
                  onChanged: (x) => setState(() => dept = x),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(width: 120, child: Field(positions, 'Positions', keyboard: TextInputType.number)),
            ],
          ),
          Row(
            children: [
              Expanded(child: DateField(label: 'Closing date', value: closing, onChanged: (d) => setState(() => closing = d))),
              const SizedBox(width: 12),
              Expanded(
                child: Dropdown<String>(
                  label: 'Status',
                  value: status,
                  items: const [('OPEN', 'Open'), ('CLOSED', 'Closed')],
                  onChanged: (x) => setState(() => status = x!),
                ),
              ),
            ],
          ),
          Field(desc, 'Job description and requirements', maxLines: 4),
        ],
      ),
      onSave: () {
        final body = {
          'title': title.text.trim(),
          'section': section,
          'departmentId': dept,
          'positions': int.tryParse(positions.text) ?? 1,
          'description': desc.text.trim(),
          'closingDate': closing == null ? null : Fmt.iso(closing!),
          'status': status,
        };
        return v == null ? api.post('/recruitment/vacancies', body) : api.put('/recruitment/vacancies/${v['id']}', body);
      },
    );
    if (r != null) _refresh();
  }

  Future<PlatformFile?> _pickCv() =>
      FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png']);

  Future<void> _addCandidate(Map v) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final notes = TextEditingController();
    PlatformFile? cv;
    final r = await showFormDialog(
      context,
      title: 'Add candidate — ${v['title']}',
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Field(name, 'Full name', required: true),
          Row(
            children: [
              Expanded(child: Field(phone, 'Phone', hint: '07XXXXXXXX')),
              const SizedBox(width: 12),
              Expanded(child: Field(email, 'Email')),
            ],
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final f = await _pickCv();
              if (f != null) setState(() => cv = f);
            },
            icon: const Icon(Icons.upload_file),
            label: Text(cv == null ? 'Attach CV (PDF, Word, JPEG or PNG)' : cv!.name),
          ),
          const SizedBox(height: 14),
          Field(notes, 'First notes (optional)', maxLines: 2),
        ],
      ),
      onSave: () async {
        final bytes = cv == null ? null : await cv!.readAsBytes();
        return api.form('/recruitment/vacancies/${v['id']}/candidates', {
          'fullName': name.text.trim(),
          'phone': phone.text.trim(),
          'email': email.text.trim(),
          'reviewNotes': notes.text.trim(),
        }, file: bytes, filename: cv?.name, fileField: 'cv');
      },
    );
    if (r != null) _refresh();
  }

  Future<void> _replaceCv(Map c) async {
    final f = await _pickCv();
    if (f == null || !mounted) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    final ok = await runAction(context, () => api.form('/recruitment/candidates/${c['id']}/cv', {}, file: bytes, filename: f.name, fileField: 'cv'), success: 'CV uploaded');
    if (ok != null) _refresh();
  }

  Future<void> _review(Map c) async {
    final notes = TextEditingController(text: c['reviewNotes'] ?? '');
    int? rating = c['rating'];
    String status = _statuses.contains(c['status']) && c['status'] != 'HIRED' ? c['status'] : 'NEW';
    final r = await showFormDialog(
      context,
      title: 'Review — ${c['fullName']}',
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (c['cvFileName'] != null)
            OutlinedButton.icon(
              onPressed: () => runAction(
                context,
                () async => saveFile(await api.bytes('/recruitment/candidates/${c['id']}/cv'), c['cvFileName'], c['cvContentType'] ?? 'application/octet-stream', open: true),
              ),
              icon: const Icon(Icons.description_outlined),
              label: Text('Open CV: ${c['cvFileName']}'),
            )
          else
            const Text('No CV attached yet', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 14),
          const Text('Rating', style: TextStyle(fontWeight: FontWeight.w600)),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setState(() => rating = i),
                  icon: Icon(i <= (rating ?? 0) ? Icons.star_rounded : Icons.star_border_rounded, color: AppColors.warning),
                ),
            ],
          ),
          Dropdown<String>(
            label: 'Status',
            value: status,
            items: [for (final x in _statuses.where((x) => x != 'HIRED')) (x, Fmt.label(x))],
            onChanged: (x) => setState(() => status = x!),
          ),
          Field(notes, 'Review notes', maxLines: 4),
        ],
      ),
      onSave: () => api.patch('/recruitment/candidates/${c['id']}', {'status': status, 'rating': rating, 'reviewNotes': notes.text}),
    );
    if (r != null) _refresh();
  }

  /// Interview time and place, then call or email the candidate with the invitation.
  Future<void> _interview(Map c, Map v) async {
    final hospital = context.read<Session>().settings['hospitalName'] ?? 'City General Hospital';
    DateTime? day = Fmt.parse(c['interviewAt']) ?? DateTime.now().add(const Duration(days: 3));
    TimeOfDay time = c['interviewAt'] == null ? const TimeOfDay(hour: 10, minute: 0) : TimeOfDay.fromDateTime(DateTime.parse(c['interviewAt']));
    final place = TextEditingController(text: c['interviewLocation'] ?? '$hospital, Administration Office');
    final r = await showFormDialog(
      context,
      title: 'Invite for interview — ${c['fullName']}',
      saveLabel: 'Save invitation',
      body: (ctx, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: DateField(label: 'Interview date', value: day, first: DateTime.now(), onChanged: (d) => setState(() => day = d))),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: ctx, initialTime: time);
                    if (t != null) setState(() => time = t);
                  },
                  icon: const Icon(Icons.schedule),
                  label: Text('Time: ${time.format(ctx)}'),
                ),
              ),
            ],
          ),
          Field(place, 'Place', required: true),
          const Text('After saving you can call or email the candidate with this invitation.', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
      onSave: () {
        final at = DateTime(day!.year, day!.month, day!.day, time.hour, time.minute);
        return api.patch('/recruitment/candidates/${c['id']}', {'interviewAt': at.toIso8601String(), 'interviewLocation': place.text.trim()});
      },
    );
    if (r == null || !mounted) return;
    _refresh();
    await _contact(Map.from(r), v, hospital);
  }

  Future<void> _contact(Map c, Map v, String hospital) async {
    final when = Fmt.dateTime(c['interviewAt']);
    final message = 'Dear ${c['fullName']},\n\nThank you for applying for the position of ${v['title']} at $hospital. '
        'We are pleased to invite you for an interview on $when at ${c['interviewLocation']}.\n\n'
        'Please bring your original certificates and your National Identity Card. Kindly reply to confirm your attendance.\n\nThank you.';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Contact ${c['fullName']}'),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(message),
              const SizedBox(height: 12),
              if (c['phone'] != null) Text('Phone: ${c['phone']}'),
              if (c['email'] != null) Text('Email: ${c['email']}'),
            ],
          ),
        ),
        actions: [
          if (c['phone'] != null)
            TextButton.icon(onPressed: () => openLink('tel:${c['phone']}'), icon: const Icon(Icons.call_outlined), label: const Text('Call')),
          if (c['email'] != null)
            TextButton.icon(
              onPressed: () => openLink('mailto:${c['email']}?subject=${Uri.encodeComponent('Interview invitation - ${v['title']}')}&body=${Uri.encodeComponent(message)}'),
              icon: const Icon(Icons.email_outlined),
              label: const Text('Email'),
            ),
          FilledButton(
            onPressed: () async {
              await api.patch('/recruitment/candidates/${c['id']}', {'contacted': true});
              if (ctx.mounted) Navigator.pop(ctx);
              _refresh();
            },
            child: const Text('Mark as contacted'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _hire(Map c, Map v) async {
    final depts = await api.get('/departments') as List;
    if (!mounted) return;
    final designation = TextEditingController(text: v['title']);
    int? dept = v['department']?['id'];
    DateTime? join = DateTime.now();
    final r = await showFormDialog(
      context,
      title: 'Hire ${c['fullName']}',
      saveLabel: 'Hire',
      body: (ctx, setState) => Column(
        children: [
          Field(designation, 'Job / designation', required: true),
          Dropdown<int>(
            label: 'Department',
            value: dept,
            items: [for (final d in depts) (d['id'] as int, d['name'] as String)],
            onChanged: (x) => setState(() => dept = x),
          ),
          DateField(label: 'Join date', value: join, onChanged: (d) => setState(() => join = d)),
          const Text(
            'An employee record is created in this section. Add NIC and salary on the Staff page, and a login on the Administration page if needed.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
      onSave: () => api.post('/recruitment/candidates/${c['id']}/hire', {
        'designation': designation.text.trim(),
        'departmentId': dept,
        'joinDate': join == null ? null : Fmt.iso(join!),
      }),
    );
    if (r != null && mounted) {
      showSnack(context, '${c['fullName']} hired as ${r['employee']?['employeeNo'] ?? 'employee'}');
      _refresh();
    }
  }

  Future<void> _setStatus(Map c, String status) async {
    if (await runAction(context, () => api.patch('/recruitment/candidates/${c['id']}', {'status': status}), success: 'Updated') != null) _refresh();
  }

  Future<void> _delete(Map c) async {
    if (!await confirm(context, 'Delete ${c['fullName']}?', 'The candidate and their CV are removed.', danger: true)) return;
    if (!mounted) return;
    if (await runAction(context, () => api.delete('/recruitment/candidates/${c['id']}'), success: 'Deleted') != null) _refresh();
  }
}
