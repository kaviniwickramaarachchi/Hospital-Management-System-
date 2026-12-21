import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/session.dart';
import '../core/theme.dart';

/// Shared "hospital website" look: navy info bar, white nav bar with a logo card,
/// orange highlighted buttons and deep teal hero areas.
class Brand {
  // White, blue and yellow theme. (The "teal" names are kept so older screens keep compiling; they are blue now.)
  static const navy = Color(0xFF0A2350);
  static const teal = Color(0xFF1565C0);
  static const tealLight = Color(0xFF9CC8FF);
  static const mint = Color(0xFFE8F1FD);
  static const ink = Color(0xFF0D2340);
  static const amber = Color(0xFFFFC72C);
  static const amberHalo = Color(0xFFFFF4D1);
  static const orangeA = Color(0xFFFFD54F);
  static const orangeB = Color(0xFFFFB300);
  static const emergency = Color(0xFFD32F2F);

  static const orangeGradient = LinearGradient(colors: [orangeA, orangeB]);
  static const heroGradient = LinearGradient(
    colors: [Color(0xFF061A3A), Color(0xFF0B3570), Color(0xFF1565C0), Color(0xFF4F8EDB)],
    stops: [0, 0.4, 0.75, 1],
    begin: Alignment.centerLeft,
    end: Alignment.topRight,
  );
}

/// The hospital's phone and email come only from the server settings
/// (HOSPITAL_PHONE / HOSPITAL_EMAIL). Empty means "not published": every
/// page hides the line instead of showing a sample number.
String hospitalPhone(Session s) => '${s.settings['phone'] ?? ''}'.trim();
String hospitalEmail(Session s) => '${s.settings['email'] ?? ''}'.trim();
String hospitalName(Session s) => '${s.settings['hospitalName'] ?? 'City General Hospital'}';

void showHospitalContacts(BuildContext context, {required bool emergency}) {
  final s = context.read<Session>();
  final phone = hospitalPhone(s);
  final email = hospitalEmail(s);
  final address = '${s.settings['address'] ?? ''}';
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(emergency ? Icons.emergency_outlined : Icons.contact_phone_outlined, color: emergency ? Brand.emergency : AppColors.primary, size: 36),
      title: Text(emergency ? 'Emergency' : 'Quick contacts'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (emergency)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                phone.isEmpty
                    ? 'For a medical emergency, come straight to our Emergency Unit. It is open 24 hours, every day.'
                    : 'For a medical emergency, call the hospital now:',
              ),
            ),
          if (phone.isNotEmpty) _ContactLine(Icons.phone_outlined, phone),
          if (!emergency) ...[
            if (email.isNotEmpty) _ContactLine(Icons.email_outlined, email),
            if (address.isNotEmpty) _ContactLine(Icons.location_on_outlined, address),
            if (phone.isEmpty && email.isEmpty && address.isEmpty) const Text('Please visit the hospital front desk for help.'),
          ],
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
    ),
  );
}

class _ContactLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _ContactLine(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Flexible(
          child: SelectableText(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

/// Dark navy strip: the hospital phone and email on the left (only when they are set
/// in the server settings), Emergency and Quick Contacts on the right.
class InfoBar extends StatelessWidget {
  /// Shows Facebook / X / Instagram style icons at the right end (public page).
  final bool showSocial;
  const InfoBar({super.key, this.showSocial = false});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final compact = MediaQuery.sizeOf(context).width < 760;
    const style = TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5);
    Widget item(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: 15),
        const SizedBox(width: 8),
        Text(text, style: style),
      ],
    );
    Widget divider() => Container(width: 1, height: 15, margin: const EdgeInsets.symmetric(horizontal: 18), color: Colors.white38);
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    return Container(
      color: Brand.navy,
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24, vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, it) in [
                    if (hospitalPhone(s).isNotEmpty) (Icons.phone_rounded, hospitalPhone(s)),
                    if (hospitalEmail(s).isNotEmpty && !compact) (Icons.email_rounded, hospitalEmail(s)),
                  ].indexed) ...[
                    if (i > 0) divider(),
                    item(it.$1, it.$2),
                  ],
                ],
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: () => showHospitalContacts(context, emergency: true),
            icon: const Icon(Icons.emergency_outlined, size: 17),
            label: const Text('Emergency'),
            style: FilledButton.styleFrom(
              backgroundColor: Brand.emergency,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              shape: buttonShape,
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: () => showHospitalContacts(context, emergency: false),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white38),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                shape: buttonShape,
              ),
              child: const Text('Quick Contacts'),
            ),
          ],
          if (showSocial && MediaQuery.sizeOf(context).width >= 1000) ...[
            const SizedBox(width: 10),
            for (final so in const [(Icons.facebook, 'Facebook'), (Icons.alternate_email, 'X (Twitter)'), (Icons.camera_alt_outlined, 'Instagram')])
              IconButton(
                tooltip: so.$2,
                visualDensity: VisualDensity.compact,
                icon: Icon(so.$1, color: Colors.white, size: 19),
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Our ${so.$2} page is coming soon.'))),
              ),
          ],
        ],
      ),
    );
  }
}

/// Rounded white card holding the hospital's own generic logo and name.
class LogoCard extends StatelessWidget {
  final bool small;
  const LogoCard({super.key, this.small = false});

  @override
  Widget build(BuildContext context) {
    final name = hospitalName(context.watch<Session>());
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 16, vertical: small ? 6 : 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6ECEE)),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: small ? 34 : 42,
            height: small ? 34 : 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1565C0), Color(0xFF0B3570)]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.local_hospital_rounded, color: Colors.white, size: small ? 21 : 26),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: small ? 14.5 : 16, color: Brand.ink),
                ),
                const Text(
                  'Hospital Management System',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Yellow gradient pill used for the highlighted menu entry, like the reference "Bookings" button.
class OrangePill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  const OrangePill({super.key, required this.label, this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          decoration: BoxDecoration(
            gradient: Brand.orangeGradient,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [BoxShadow(color: Color(0x33FFB300), blurRadius: 14, offset: Offset(0, 6))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, color: Brand.ink, size: 18), const SizedBox(width: 8)],
              Text(
                label,
                style: const TextStyle(color: Brand.ink, fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Faint decorative ring for hero backgrounds.
class HeroRing extends StatelessWidget {
  final double size;
  const HeroRing({super.key, required this.size});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.06), width: 60),
      ),
    ),
  );
}

/// Small pill badge followed by a teal capitals tagline, like "41st Anniversary  A LEGACY SINCE 1985".
class HeroBadge extends StatelessWidget {
  final String badge, tagline;
  final bool center;
  const HeroBadge({super.key, required this.badge, required this.tagline, this.center = false});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: center ? WrapAlignment.center : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 8,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white38),
          ),
          child: Text(
            badge,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ),
        Text(
          tagline.toUpperCase(),
          style: const TextStyle(color: Brand.tealLight, fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 2),
        ),
      ],
    );
  }
}
