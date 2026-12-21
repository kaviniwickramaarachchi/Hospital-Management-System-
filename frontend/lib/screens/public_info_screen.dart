import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/site_chrome.dart';
import 'public_content.dart';

/// One page of the public website, opened from the menus (e.g. /info/heart-centre).
class PublicInfoScreen extends StatelessWidget {
  final String slug;
  const PublicInfoScreen({super.key, required this.slug});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final page = infoPageFor(slug);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 700;

    if (page == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/welcome'));
      return const Scaffold(body: SizedBox.shrink());
    }

    final related = allInfoPages.where((p) => p.group == page.group && p.slug != page.slug).take(6).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const InfoBar(showSocial: true),
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE6ECEE))),
            ),
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 28, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => context.go('/welcome'),
                        child: LogoCard(small: compact),
                      ),
                    ),
                  ),
                ),
                OrangePill(label: compact ? 'Home' : 'Back to home', icon: Icons.home_outlined, onTap: () => context.go('/welcome')),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Banner
                  Container(
                    decoration: const BoxDecoration(gradient: Brand.heroGradient),
                    padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 64, vertical: compact ? 36 : 56),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  HeroBadge(badge: page.group, tagline: page.subtitle),
                                  const SizedBox(height: 18),
                                  Text(
                                    page.title,
                                    style: TextStyle(color: Colors.white, fontSize: compact ? 32 : 48, fontWeight: FontWeight.w800, letterSpacing: -0.8),
                                  ),
                                ],
                              ),
                            ),
                            if (!compact)
                              Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Icon(page.icon, color: Colors.white, size: 56),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Body
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 64, vertical: compact ? 28 : 48),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Wrap(
                          spacing: 40,
                          runSpacing: 32,
                          children: [
                            SizedBox(
                              width: compact ? double.infinity : 600,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(page.intro, style: const TextStyle(fontSize: 18, height: 1.7, color: Brand.ink)),
                                  const SizedBox(height: 22),
                                  for (final p in page.points)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.check_circle, color: Brand.teal, size: 22),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(p, style: const TextStyle(fontSize: 16, height: 1.5, color: Brand.ink)),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: compact ? double.infinity : 420,
                              child: page.booking ? _BookingForm(page: page) : _ContactBox(page: page, s: s),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (related.isNotEmpty)
                    Container(
                      color: const Color(0xFFF4F7FC),
                      padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 64, vertical: 40),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1100),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MORE IN ${page.group.toUpperCase()}',
                                style: const TextStyle(color: Brand.teal, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  for (final r in related)
                                    ActionChip(
                                      avatar: Icon(r.icon, size: 18, color: Brand.teal),
                                      label: Text(r.title),
                                      backgroundColor: Colors.white,
                                      onPressed: () => context.go('/info/${r.slug}'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Container(
                    color: Brand.navy,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                    child: Text(
                      '© ${DateTime.now().year} ${hospitalName(s)}. All rights reserved.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


/// Help box: the hospital phone number (no WhatsApp).
class _ContactBox extends StatelessWidget {
  final InfoPage page;
  final Session s;
  const _ContactBox({required this.page, required this.s});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFE),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE1EAEB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Need help?',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.ink),
          ),
          const SizedBox(height: 8),
          if (hospitalPhone(s).isEmpty)
            Text(
              'Visit our front desk and our team will help you with ${page.title}.',
              style: const TextStyle(color: AppColors.muted, height: 1.5),
            )
          else ...[
            Text('Call us about ${page.title}.', style: const TextStyle(color: AppColors.muted, height: 1.5)),
            const SizedBox(height: 18),
            Row(
              children: [
                const Icon(Icons.phone_outlined, color: Brand.teal),
                const SizedBox(width: 10),
                SelectableText(hospitalPhone(s), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "Request a slot" form: the request goes to the reception desk, who call back to confirm a time.
class _BookingForm extends StatefulWidget {
  final InfoPage page;
  const _BookingForm({required this.page});

  @override
  State<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<_BookingForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();
  DateTime? _date;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _message.dispose();
    super.dispose();
  }

  String get _heading => switch (widget.page.slug) {
    'doctor-bookings' => 'Doctor Appointments',
    'lab-tests' => 'Lab Test Bookings',
    'admission-reservation' => 'Admission Reservations',
    _ => widget.page.title,
  };

  String get _messageHint => switch (widget.page.slug) {
    'doctor-bookings' => 'Which doctor or speciality, and a short note about your health concern',
    'lab-tests' => 'Which tests you need',
    'admission-reservation' => 'Reason for admission and the room type you prefer',
    _ => 'Briefly tell us what you need',
  };

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await api.post('/public/slot-requests', {
        'fullName': _name.text.trim(),
        'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        'phone': _phone.text.trim(),
        'service': widget.page.title,
        'preferredDate': _date == null ? null : Fmt.iso(_date!),
        'message': _message.text.trim(),
      });
      if (!mounted) return;
      _form.currentState!.reset();
      for (final c in [_name, _email, _phone, _message]) {
        c.clear();
      }
      setState(() => _date = null);
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.event_available_rounded, color: Brand.teal, size: 40),
          title: const Text('Request sent'),
          content: Text('${r['message']}'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Could not send the request. Please try again or call us.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1.6, color: Color(0xFF5B6B82))),
  );

  InputDecoration _box(String hint, {Widget? icon}) => InputDecoration(
    hintText: hint,
    prefixIcon: icon,
    filled: true,
    fillColor: const Color(0xFFF4F7FB),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFDCE3EC))),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFDCE3EC))),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Brand.teal, width: 1.5)),
  );

  @override
  Widget build(BuildContext context) {
    final phone = hospitalPhone(context.watch<Session>());
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE1EAEB)),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header card
          Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(color: const Color(0xFFF2F5F9), borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: Color(0xFFDCE8F5), shape: BoxShape.circle),
                  child: const Icon(Icons.calendar_month_rounded, color: Brand.teal, size: 30),
                ),
                const SizedBox(height: 14),
                Text(_heading, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.ink)),
                const SizedBox(height: 6),
                const Text('Consultation bookings at City General Hospital', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 12),
                const Text('Request a Slot', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.teal)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 4, 26, 26),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('Full name'),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter your name' : null,
                    decoration: _box('Enter your name'),
                  ),
                  _label('Email address'),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => v != null && v.trim().isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())
                        ? 'Please check the email address'
                        : null,
                    decoration: _box('email@example.com (optional)'),
                  ),
                  _label('Phone number'),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    validator: (v) => (v == null || !RegExp(r'^[+0-9 -]{7,20}$').hasMatch(v.trim())) ? 'Please enter a phone number we can call' : null,
                    decoration: _box('+94 XX XXX XXXX'),
                  ),
                  _label('Preferred date'),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 180)), initialDate: _date ?? now);
                      if (d != null) setState(() => _date = d);
                    },
                    child: InputDecorator(
                      decoration: _box('', icon: const Icon(Icons.calendar_today_outlined, size: 20)),
                      child: Text(
                        _date == null ? 'Any day (optional)' : Fmt.date(Fmt.iso(_date!)),
                        style: TextStyle(color: _date == null ? AppColors.muted : Brand.ink),
                      ),
                    ),
                  ),
                  _label('Medical inquiry / message'),
                  TextFormField(
                    controller: _message,
                    minLines: 4,
                    maxLines: 6,
                    maxLength: 1000,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please tell us briefly what you need' : null,
                    decoration: _box(_messageHint),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                    ),
                  const SizedBox(height: 6),
                  FilledButton.icon(
                    onPressed: _busy ? null : _send,
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.amber,
                      foregroundColor: Brand.ink,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    icon: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_rounded),
                    label: Text(_busy ? 'Sending…' : 'Request a slot'),
                  ),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Urgent? Call $phone', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}