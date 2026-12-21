import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/fmt.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/site_chrome.dart';

/// The one sign-in page for every user. Each user is sent to their own work area after signing in.
const staffLoginPath = '/login';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false, _hide = true;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().login(_user.text.trim(), _pass.text);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final name = hospitalName(s);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;
    final compact = width < 700;

    final card = _SignInCard(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Brand.mint,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFCFE2FA)),
                ),
                child: const Icon(Icons.badge_outlined, color: Brand.teal, size: 30),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Sign In',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Brand.ink, height: 1.15),
            ),
            const SizedBox(height: 8),
            Text(
              'Staff, patients and administrators: sign in with your own username and password. You will see only what your role allows.',
              style: const TextStyle(color: AppColors.muted, fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 24),
            if (_error != null || s.expiredMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_error != null ? AppColors.danger : AppColors.warning).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(_error ?? s.expiredMessage!, style: TextStyle(color: _error != null ? AppColors.danger : const Color(0xFF8A5300))),
              ),
            Field(_user, 'Username', required: true, prefix: const Icon(Icons.person_outline)),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TextFormField(
                controller: _pass,
                obscureText: _hide,
                onFieldSubmitted: (_) => _submit(),
                validator: requiredField,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _hide ? 'Show password' : 'Hide password',
                    icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Amber button inside a soft halo
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Brand.amberHalo, borderRadius: BorderRadius.circular(22)),
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.amber,
                  foregroundColor: Brand.ink,
                  disabledBackgroundColor: Brand.amber.withValues(alpha: 0.6),
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                child: _busy
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Brand.ink))
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [Text('Sign In'), SizedBox(width: 10), Icon(Icons.login_rounded, size: 20)],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Accounts lock for 15 minutes after 5 wrong passwords. You are signed out after 15 minutes of inactivity.',
              style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );

    final align = compact ? TextAlign.center : TextAlign.start;
    final headline = Column(
      crossAxisAlignment: compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        HeroBadge(badge: 'Secure Portal', tagline: 'Trusted care, every day', center: compact),
        const SizedBox(height: 24),
        Text(
          'Hospital Care Made Easy\nfor Every Team',
          textAlign: align,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 34 : 56,
            fontWeight: FontWeight.w800,
            height: 1.12,
            letterSpacing: -1,
            shadows: const [Shadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 4))],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'One secure place for $name staff, patients and administrators. Staff manage care, patients see their own records and pay bills online.',
          textAlign: align,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: compact ? 16 : 19, height: 1.65),
        ),
        const SizedBox(height: 16),
        Text(
          'Everyone gets their own dashboard: Admin, Staff or Patient, with access limited to what their role needs.',
          textAlign: align,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: compact ? 15 : 17, height: 1.65),
        ),
        if (!compact) ...[
          const SizedBox(height: 30),
          Wrap(
            spacing: 26,
            runSpacing: 12,
            children: [
              for (final f in const [
                (Icons.verified_user_outlined, 'Role-based access'),
                (Icons.history_edu_outlined, 'Full audit trail'),
                (Icons.lock_outline_rounded, 'Secure online payments'),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(f.$1, color: Brand.tealLight, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      f.$2,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );

    final hero = Container(
      decoration: const BoxDecoration(gradient: Brand.heroGradient),
      child: Stack(
        children: [
          const Positioned(right: -120, top: -80, child: HeroRing(size: 420)),
          const Positioned(left: -160, bottom: -200, child: HeroRing(size: 460)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 20 : (wide ? 96 : 48), vertical: compact ? 36 : 64),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: wide
                    ? Row(
                        children: [
                          Expanded(child: headline),
                          const SizedBox(width: 64),
                          SizedBox(width: 470, child: card),
                        ],
                      )
                    : Column(
                        children: [
                          headline,
                          SizedBox(height: compact ? 28 : 44),
                          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: card),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFF061A3A),
      body: Column(
        children: [
          const InfoBar(),
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE6ECEE))),
            ),
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 40, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: LogoCard(small: compact),
                  ),
                ),
                if (wide)
                  for (final m in const ['Admin', 'Staff', 'Patients', 'Appointments', 'Payments'])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      child: Text(
                        m,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Brand.ink),
                      ),
                    ),
                const SizedBox(width: 12),
                OrangePill(label: compact ? 'Home' : 'Back to home', icon: Icons.home_outlined, onTap: () => context.go('/welcome')),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (ctx, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [Expanded(child: hero)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignInCard extends StatelessWidget {
  final Widget child;
  const _SignInCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 22,
          top: 22,
          right: -22,
          bottom: -22,
          child: Container(
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(32)),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF7FAFE),
            borderRadius: BorderRadius.circular(32),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 40, offset: Offset(0, 18))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              children: [
                Positioned(
                  right: -70,
                  top: -70,
                  child: Container(
                    width: 210,
                    height: 210,
                    decoration: const BoxDecoration(color: Color(0xFFDDEBFB), shape: BoxShape.circle),
                  ),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(36, 40, 36, 32), child: child),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  final bool forced;
  const ChangePasswordScreen({super.key, required this.forced});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => api.post('/auth/change-password', {'currentPassword': _current.text, 'newPassword': _next.text}).then((_) => true),
      success: 'Password changed',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok == true) {
      context.read<Session>().passwordChanged();
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: AppCard(
          title: widget.forced ? 'Set a new password' : 'Change password',
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.forced)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: Text('Your password was set by an administrator. Choose your own password to continue.', style: TextStyle(color: AppColors.muted)),
                  ),
                Field(_current, 'Current password', required: true, obscure: true),
                Field(
                  _next,
                  'New password',
                  required: true,
                  obscure: true,
                  hint: 'At least 8 characters with letters and numbers',
                  validator: (v) => (v!.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v))
                      ? 'At least 8 characters with letters and numbers'
                      : null,
                ),
                Field(_confirm, 'Confirm new password', required: true, obscure: true, validator: (v) => v != _next.text ? 'Passwords do not match' : null),
                FilledButton(onPressed: _busy ? null : _save, child: const Text('Save password')),
                if (widget.forced) TextButton(onPressed: () => context.read<Session>().logout(), child: const Text('Sign out')),
              ],
            ),
          ),
        ),
      ),
    );
    return widget.forced
        ? Scaffold(
            body: Padding(padding: const EdgeInsets.all(24), child: body),
          )
        : PageBody(children: [const PageHeader('My account'), body]);
  }
}

/// Patient self-registration: creates a new patient record and a portal login, then signs in.
class RegisterPatientDialog extends StatefulWidget {
  const RegisterPatientDialog({super.key});
  @override
  State<RegisterPatientDialog> createState() => _RegisterPatientDialogState();
}

class _RegisterPatientDialogState extends State<RegisterPatientDialog> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController(), _last = TextEditingController(), _nic = TextEditingController();
  final _phone = TextEditingController(), _email = TextEditingController();
  final _user = TextEditingController(), _pass = TextEditingController(), _pass2 = TextEditingController();
  DateTime? _dob;
  String? _gender, _error;
  bool _busy = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await context.read<Session>().registerPatient({
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        'dob': Fmt.iso(_dob!),
        'gender': _gender,
        'nic': _nic.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        'username': _user.text.trim(),
        'password': _pass.text,
      });
      if (!mounted) return;
      final outer = Navigator.of(context).context; // the login page, still open after this dialog closes
      Navigator.pop(context);
      if (!outer.mounted) return;
      await showDialog<void>(
        context: outer,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.mark_email_read_outlined, color: AppColors.primary, size: 40),
          title: const Text('Request sent'),
          content: Text(msg),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e is ApiError ? e.message : '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final twoCol = MediaQuery.sizeOf(context).width > 640;
    Widget pair(Widget a, Widget b) => twoCol
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
          )
        : Column(children: [a, b]);
    return AlertDialog(
      title: const Row(children: [Icon(Icons.person_add_alt_1_rounded, color: AppColors.primary), SizedBox(width: 10), Text('Create your patient account')]),
      content: SizedBox(
        width: 600,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Text(
                    'See your appointments, lab reports and prescriptions, and pay bills online. Our reception desk checks each request before the login works. '
                    'If you have visited us before, ask the front desk to create your login so your records stay together.',
                    style: TextStyle(color: AppColors.muted, height: 1.4),
                  ),
                ),
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
                    child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
                  ),
                pair(Field(_first, 'First name', required: true), Field(_last, 'Last name', required: true)),
                pair(
                  DateField(label: 'Date of birth', required: true, value: _dob, last: DateTime.now().subtract(const Duration(days: 1)), onChanged: (d) => setState(() => _dob = d)),
                  Dropdown<String>(
                    label: 'Gender',
                    required: true,
                    value: _gender,
                    items: const [('MALE', 'Male'), ('FEMALE', 'Female'), ('OTHER', 'Other')],
                    onChanged: (v) => setState(() => _gender = v),
                  ),
                ),
                pair(
                  Field(
                    _phone,
                    'Mobile number',
                    required: true,
                    keyboard: TextInputType.phone,
                    validator: (v) => RegExp(r'^[+0-9 -]{7,20}$').hasMatch(v!.trim()) ? null : 'Enter a valid phone number',
                  ),
                  Field(_nic, 'NIC (optional)'),
                ),
                Field(_email, 'Email (optional, for payment receipts)', keyboard: TextInputType.emailAddress),
                const Divider(height: 24),
                Field(
                  _user,
                  'Choose a username',
                  required: true,
                  prefix: const Icon(Icons.person_outline),
                  validator: (v) => RegExp(r'^[A-Za-z0-9._-]{4,40}$').hasMatch(v!.trim()) ? null : '4 to 40 letters, numbers, dots, dashes or underscores',
                ),
                pair(
                  Field(
                    _pass,
                    'Password',
                    required: true,
                    obscure: true,
                    hint: '8+ characters, letters and numbers',
                    validator: (v) => (v!.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) ? 'At least 8 characters with letters and numbers' : null,
                  ),
                  Field(_pass2, 'Confirm password', required: true, obscure: true, validator: (v) => v != _pass.text ? 'Passwords do not match' : null),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Brand.amber, foregroundColor: Brand.ink),
          onPressed: _busy ? null : _save,
          icon: const Icon(Icons.check_rounded),
          label: Text(_busy ? 'Sendingâ€¦' : 'Send login request'),
        ),
      ],
    );
  }
}