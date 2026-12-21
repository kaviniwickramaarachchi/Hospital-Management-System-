import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/open_link.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/site_chrome.dart';
import 'login_screen.dart' show staffLoginPath;
import 'public_content.dart';

/// Public website shown to anyone who is not signed in.
/// It deliberately has no sign-in form and no link to the staff sign-in page.
/// All wording below is placeholder text: edit it to match the hospital.
class PublicHomeScreen extends StatefulWidget {
  const PublicHomeScreen({super.key});

  @override
  State<PublicHomeScreen> createState() => _PublicHomeScreenState();
}

enum _Section { about, centres, services, international, news, careers, contact }

/// A top menu. [columns] are the dropdown's groups of pages; an empty list means the menu just scrolls to its section.
class _Menu {
  final String label;
  final _Section section;
  final List<(String, List<InfoPage>)> columns;
  final int gridColumns;
  const _Menu(this.label, this.section, this.columns, {this.gridColumns = 1});
}

final _menus = [
  _Menu('About', _Section.about, [('About us', aboutPages)]),
  _Menu('Centres', _Section.centres, [('Centres of excellence', centrePages)], gridColumns: 3),
  _Menu('Services', _Section.services, [('Clinics', clinicPages), ('Hospital services', hospitalServicePages)]),
  const _Menu('International', _Section.international, []),
  _Menu('News', _Section.news, [('News and media', newsPages)]),
  const _Menu('Careers', _Section.careers, []),
  const _Menu('Contact', _Section.contact, []),
];

final _bookingTypes = [for (final p in bookingPages) (p.icon, p.title)];

class _PublicHomeScreenState extends State<PublicHomeScreen> {
  final _scroll = ScrollController();
  final _keys = {for (final s in _Section.values) s: GlobalKey()};
  final _pages = PageController();
  Timer? _auto;
  int _slide = 0;
  static const _slideCount = 3;

  @override
  void initState() {
    super.initState();
    _auto = Timer.periodic(const Duration(seconds: 7), (_) => _go(_slide + 1));
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pages.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (!_pages.hasClients) return;
    final next = (i + _slideCount) % _slideCount;
    _pages.animateToPage(next, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
  }

  void _restartAuto() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(seconds: 7), (_) => _go(_slide + 1));
  }

  void _scrollTo(_Section s) {
    final ctx = _keys[s]!.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
  }


  void _showBooking(String type) {
    final page = bookingPages.firstWhere((p) => p.title == type, orElse: () => bookingPages.first);
    context.go('/info/${page.slug}');
  }

  void _openAssistant() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close assistant',
      barrierColor: Colors.black26,
      pageBuilder: (ctx, _, _) => const Align(alignment: Alignment.bottomRight, child: _AssistantPanel()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1100;
    final compact = width < 700;

    return Scaffold(
      backgroundColor: Colors.white,
      drawer: wide ? null : Drawer(width: 290, child: _drawer()),
      body: Stack(
        children: [
          Column(
            children: [
              const InfoBar(showSocial: true),
              _navBar(wide: wide, compact: compact),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _hero(s, wide: wide, compact: compact),
                      _aboutSection(compact),
                      _centresSection(compact),
                      _servicesSection(compact),
                      _internationalSection(s, compact),
                      _newsSection(compact),
                      _careersSection(s, compact),
                      _SpecialistsSection(compact: compact, onRequest: () => context.go('/info/doctor-bookings')),
                      _contactSection(s, compact),
                      _footer(s),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Floating assistant button
          Positioned(
            right: compact ? 12 : 22,
            bottom: compact ? 16 : 26,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FloatingCircle(
                  tooltip: 'Ask our assistant',
                  onTap: _openAssistant,
                  border: Brand.teal,
                  label: 'ASK US',
                  child: const Icon(Icons.smart_toy_outlined, color: Brand.teal, size: 30),
                ),

              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Navigation ───────────────────────────────────────────────────────────

  Widget _navBar({required bool wide, required bool compact}) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE6ECEE))),
        boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 28, vertical: 10),
      child: Builder(
        builder: (context) => Row(
          children: [
            if (!wide) IconButton(tooltip: 'Menu', icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(context).openDrawer()),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: LogoCard(small: compact),
              ),
            ),
            if (!compact) _bookingsButton(),
            if (wide) ...[const SizedBox(width: 10), for (final m in _menus) _menuButton(m)],
            // Sign In sits in the top-right corner of the page
            const SizedBox(width: 12),
            _loginButton(compact),
          ],
        ),
      ),
    );
  }

  /// Opens a dropdown panel under [anchor] with any content, like the reference site's menus.
  Future<void> _openPanel(BuildContext anchor, double width, Widget Function(BuildContext) panel) async {
    final box = anchor.findRenderObject() as RenderBox;
    final overlay = Overlay.of(anchor).context.findRenderObject() as RenderBox;
    final pos = box.localToGlobal(Offset(0, box.size.height + 6), ancestor: overlay);
    final screenW = overlay.size.width;
    await showGeneralDialog<void>(
      context: anchor,
      barrierDismissible: true,
      barrierLabel: 'Close menu',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 150),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (ctx, _, _) => Stack(
        children: [
          Positioned(
            top: pos.dy,
            left: (pos.dx + width > screenW - 12 ? screenW - width - 12 : pos.dx).clamp(12.0, double.infinity),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: screenW - 24, maxHeight: overlay.size.height - pos.dy - 12),
              child: SingleChildScrollView(child: Builder(builder: panel)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelShell({required Widget child, double? width}) => Material(
    color: Colors.white,
    elevation: 14,
    shadowColor: const Color(0x33000000),
    borderRadius: BorderRadius.circular(18),
    child: Container(width: width, padding: const EdgeInsets.all(14), child: child),
  );

  void _goPage(BuildContext panelCtx, InfoPage p) {
    Navigator.pop(panelCtx);
    context.go('/info/${p.slug}');
  }

  /// The single Sign In entry for every user (admin, doctors, nurses, reception, lab, pharmacy, accounts).
  Widget _loginButton(bool compact) {
    return FilledButton.icon(
      onPressed: () => context.go(staffLoginPath),
      style: FilledButton.styleFrom(
        backgroundColor: Brand.teal,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
      ),
      icon: const Icon(Icons.login_rounded, size: 20),
      label: const Text('Sign In'),
    );
  }

  Widget _bookingsButton() {
    return Builder(
      builder: (anchor) => OrangePill(
        label: 'Bookings',
        icon: Icons.event_available_outlined,
        onTap: () => _openPanel(
          anchor,
          360,
          (ctx) => _panelShell(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final p in bookingPages)
                  _PanelTile(
                    onTap: () => _goPage(ctx, p),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(color: Brand.mint, borderRadius: BorderRadius.circular(12)),
                          child: Icon(p.icon, color: Brand.teal),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.title,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Brand.ink),
                              ),
                              const SizedBox(height: 2),
                              Text(p.subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuButton(_Menu m) {
    const style = TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Brand.ink);
    if (m.columns.isEmpty) {
      return TextButton(
        onPressed: () => _scrollTo(m.section),
        style: TextButton.styleFrom(foregroundColor: Brand.ink, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14)),
        child: Text(m.label, style: style),
      );
    }
    return Builder(
      builder: (anchor) => TextButton(
        onPressed: () => _openPanel(anchor, _panelWidth(m), (ctx) => _menuPanel(ctx, m)),
        style: TextButton.styleFrom(foregroundColor: Brand.ink, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(m.label, style: style),
            const Icon(Icons.expand_more, size: 18, color: Brand.ink),
          ],
        ),
      ),
    );
  }

  double _panelWidth(_Menu m) => m.gridColumns > 1 ? 290.0 * m.gridColumns + 28 : 270.0 * m.columns.length + 28;

  Widget _menuPanel(BuildContext ctx, _Menu m) {
    Widget heading(String h) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Text(
        h.toUpperCase(),
        style: const TextStyle(color: Color(0xFF4A5D65), fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
      ),
    );
    Widget item(InfoPage p) => _PanelTile(
      onTap: () => _goPage(ctx, p),
      child: Text(
        p.title,
        style: const TextStyle(fontSize: 15.5, color: Brand.ink, fontWeight: FontWeight.w500),
      ),
    );
    Widget seeAll() => Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () {
          Navigator.pop(ctx);
          _scrollTo(m.section);
        },
        icon: const Icon(Icons.arrow_downward, size: 16),
        label: Text('See ${m.label.toLowerCase()} on this page'),
      ),
    );

    if (m.gridColumns > 1) {
      final (h, pages) = m.columns.first;
      const colW = 290.0;
      return _panelShell(
        width: colW * m.gridColumns + 28,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            heading(h),
            Wrap(
              children: [for (final p in pages) SizedBox(width: colW, child: item(p))],
            ),
            seeAll(),
          ],
        ),
      );
    }
    return _panelShell(
      width: 270.0 * m.columns.length + 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (h, pages) in m.columns)
                SizedBox(
                  width: 270,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading(h), for (final p in pages) item(p)]),
                ),
            ],
          ),
          seeAll(),
        ],
      ),
    );
  }

  Widget _drawer() {
    const white = TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600);
    Widget pageTile(BuildContext context, InfoPage p) => ListTile(
      dense: true,
      contentPadding: const EdgeInsets.only(left: 28, right: 8),
      leading: Icon(p.icon, color: Brand.tealLight, size: 20),
      title: Text(p.title, style: const TextStyle(color: Color(0xFFDCE8EA))),
      onTap: () {
        Navigator.pop(context);
        this.context.go('/info/${p.slug}');
      },
    );
    return Container(
      color: Brand.navy,
      child: SafeArea(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const LogoCard(small: true),
              const SizedBox(height: 14),
              Builder(
                builder: (context) => ListTile(
                  leading: const Icon(Icons.login_rounded, color: Brand.tealLight),
                  title: const Text(
                    'Sign In',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    this.context.go(staffLoginPath);
                  },
                ),
              ),
              Builder(
                builder: (context) => ExpansionTile(
                  iconColor: Colors.white,
                  collapsedIconColor: Colors.white70,
                  leading: const Icon(Icons.event_available_outlined, color: Brand.orangeA),
                  title: const Text('Bookings', style: white),
                  children: [for (final p in bookingPages) pageTile(context, p)],
                ),
              ),
              for (final m in _menus)
                Builder(
                  builder: (context) => m.columns.isEmpty
                      ? ListTile(
                          dense: true,
                          title: Text(m.label, style: white),
                          trailing: const Icon(Icons.chevron_right, color: Colors.white54),
                          onTap: () {
                            Navigator.pop(context);
                            Future.delayed(const Duration(milliseconds: 250), () => _scrollTo(m.section));
                          },
                        )
                      : ExpansionTile(
                          iconColor: Colors.white,
                          collapsedIconColor: Colors.white70,
                          title: Text(m.label, style: white),
                          children: [
                            for (final (_, pages) in m.columns)
                              for (final p in pages) pageTile(context, p),
                          ],
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Hero slideshow ───────────────────────────────────────────────────────

  Widget _hero(Session s, {required bool wide, required bool compact}) {
    final name = hospitalName(s);
    final slides = [
      _SlideData(
        badge: '25th Anniversary',
        tagline: 'A legacy of care',
        title: 'Celebrating 25 Years of\nCaring for Our Community',
        text: 'A remarkable journey built on trust, compassion, innovation and excellence.',
        gradient: const LinearGradient(
          // Blue, purple and white mix (first slide only)
          colors: [Color(0xFF1E3A8A), Color(0xFF4338CA), Color(0xFF7C3AED), Color(0xFFDDD6FE), Color(0xFFFFFFFF)],
          stops: [0, 0.35, 0.65, 0.9, 1],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        visual: _BuildingPhoto(name: name),
      ),
      _SlideData(
        badge: 'Welcome',
        tagline: 'Caring for our community',
        title: 'Caring for You\nand Your Family',
        text: '$name brings experienced doctors, a modern laboratory, a full pharmacy and round-the-clock emergency care together under one roof.',
        gradient: Brand.heroGradient,
        visual: _VisitCard(s: s),
      ),
      _SlideData(
        badge: 'Bookings',
        tagline: 'Fast and simple',
        title: 'Book Your Doctor\nin Minutes',
        text: 'Channel a specialist, book lab tests or a full health check with a quick call, or send a Request a Slot form online.',
        gradient: const LinearGradient(colors: [Brand.navy, Color(0xFF0B3570), Color(0xFF1565C0)], begin: Alignment.centerLeft, end: Alignment.centerRight),
        visual: _BookingCard(onBook: _showBooking),
      ),
    ];

    final height = compact ? 520.0 : (wide ? 600.0 : 560.0);
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _slide = i),
            itemBuilder: (_, i) => _Slide(data: slides[i], wide: wide, compact: compact),
          ),
          // Arrows
          Positioned(
            left: compact ? 6 : 18,
            top: 0,
            bottom: 0,
            child: Center(
              child: _ArrowButton(
                icon: Icons.arrow_back,
                dark: true,
                onTap: () {
                  _go(_slide - 1);
                  _restartAuto();
                },
              ),
            ),
          ),
          Positioned(
            right: compact ? 6 : 18,
            top: 0,
            bottom: 0,
            child: Center(
              child: _ArrowButton(
                icon: Icons.arrow_forward,
                dark: false,
                onTap: () {
                  _go(_slide + 1);
                  _restartAuto();
                },
              ),
            ),
          ),
          // Dots
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < slides.length; i++)
                  GestureDetector(
                    onTap: () {
                      _go(i);
                      _restartAuto();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _slide ? 28 : 10,
                      height: 10,
                      decoration: BoxDecoration(color: i == _slide ? Brand.amber : Colors.white54, borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Sections ─────────────────────────────────────────────────────────────

  Widget _section({
    required _Section key,
    required String eyebrow,
    required String title,
    String? intro,
    required Widget child,
    Color color = Colors.white,
    bool compact = false,
  }) {
    return Container(
      key: _keys[key],
      color: color,
      padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 48, vertical: compact ? 40 : 64),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: const TextStyle(color: Brand.teal, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(fontSize: compact ? 24 : 34, fontWeight: FontWeight.w800, color: Brand.ink, letterSpacing: -0.5),
              ),
              if (intro != null) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Text(intro, style: const TextStyle(color: AppColors.muted, fontSize: 16, height: 1.6)),
                ),
              ],
              const SizedBox(height: 28),
              child,
            ],
          ),
        ),
      ),
    );
  }

  Widget _cards(List<(IconData, String, String)> items, bool compact, {double width = 280}) {
    return Wrap(
      spacing: 20,
      runSpacing: 20,
      children: [
        for (final it in items)
          SizedBox(
            width: compact ? double.infinity : width,
            child: _InfoCard(icon: it.$1, title: it.$2, text: it.$3),
          ),
      ],
    );
  }

  Widget _aboutSection(bool compact) => _section(
    key: _Section.about,
    compact: compact,
    eyebrow: 'About us',
    title: 'A hospital built around people',
    intro:
        'For over two decades we have cared for families in our community with skilled doctors, caring nurses and modern facilities, '
        'always putting the patient first.',
    child: _cards(
      const [
        (Icons.favorite_outline, 'Our story', 'From a small community clinic to a full general hospital serving thousands of families every year.'),
        (Icons.visibility_outlined, 'Vision and mission', 'To provide safe, affordable and compassionate care to everyone who walks through our doors.'),
        (Icons.handshake_outlined, 'Our values', 'Respect, honesty, teamwork and excellence in everything we do.'),
      ],
      compact,
      width: 380,
    ),
  );

  Widget _centresSection(bool compact) => _section(
    key: _Section.centres,
    compact: compact,
    color: const Color(0xFFF4F7FC),
    eyebrow: 'Centres of excellence',
    title: 'Specialised care centres',
    child: _cards(
      const [
        (Icons.monitor_heart_outlined, 'Heart Centre', 'Cardiology clinics, ECG, echocardiography and heart health check-ups.'),
        (Icons.child_friendly_outlined, 'Mother and Baby Centre', 'Antenatal care, safe deliveries and newborn care in a family-friendly ward.'),
        (Icons.water_drop_outlined, 'Kidney Care Centre', 'Nephrology clinics and dialysis care by an experienced team.'),
      ],
      compact,
      width: 380,
    ),
  );

  Widget _servicesSection(bool compact) => _section(
    key: _Section.services,
    compact: compact,
    eyebrow: 'Our services',
    title: 'Everything you need, in one place',
    child: _cards(const [
      (Icons.medical_services_outlined, 'Specialist clinics', 'Consultations with experienced doctors across many specialties.'),
      (Icons.biotech_outlined, 'Laboratory', 'Accurate tests with results shared quickly with your doctor.'),
      (Icons.medication_outlined, 'Pharmacy', 'Prescriptions filled on site by qualified pharmacists.'),
      (Icons.bed_outlined, 'Inpatient care', 'Comfortable wards with nursing care around the clock.'),
    ], compact),
  );

  Widget _internationalSection(Session s, bool compact) {
    return Container(
      key: _keys[_Section.international],
      decoration: const BoxDecoration(gradient: Brand.heroGradient),
      padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 48, vertical: compact ? 40 : 64),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Wrap(
            spacing: 40,
            runSpacing: 24,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const HeroBadge(badge: 'International', tagline: 'Patients from abroad'),
                    const SizedBox(height: 16),
                    Text(
                      'Care for international patients',
                      style: TextStyle(color: Colors.white, fontSize: compact ? 24 : 34, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Our international desk helps you plan treatment, arrange appointments and find accommodation, and stays in touch with your family.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 16, height: 1.6),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => showHospitalContacts(context, emergency: false),
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.amber,
                  foregroundColor: Brand.ink,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                ),
                icon: const Icon(Icons.public),
                label: const Text('Contact the international desk'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _newsSection(bool compact) => _section(
    key: _Section.news,
    compact: compact,
    eyebrow: 'News and health tips',
    title: 'What is happening at the hospital',
    child: _cards(
      const [
        (Icons.campaign_outlined, 'Free community health camp', 'Blood pressure, sugar and eye screening for everyone. Ask at reception for the next date.'),
        (Icons.vaccines_outlined, 'Vaccination clinic', 'Childhood and adult vaccines are available at our outpatient clinic every weekday.'),
        (Icons.tips_and_updates_outlined, 'Health tip: stay hydrated', 'Drink water through the day, especially in hot weather, and limit sugary drinks.'),
      ],
      compact,
      width: 380,
    ),
  );

  Widget _careersSection(Session s, bool compact) => _section(
    key: _Section.careers,
    compact: compact,
    color: const Color(0xFFF4F7FC),
    eyebrow: 'Careers',
    title: 'Join our team',
    intro:
        'We are always looking for caring doctors, nurses, technicians and support staff. Send us your CV and we will be in touch when a suitable role opens.',
    child: hospitalEmail(s).isEmpty
        ? const Text(
            'Please hand in your CV at the hospital front desk, addressed to the Human Resources office.',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Brand.ink),
          )
        : FilledButton.icon(
            onPressed: () {
              if (!openLink('mailto:${hospitalEmail(s)}?subject=Job%20application')) showHospitalContacts(context, emergency: false);
            },
            icon: const Icon(Icons.mail_outline),
            label: const Text('Email your CV'),
          ),
  );

  Widget _contactSection(Session s, bool compact) => _section(
    key: _Section.contact,
    compact: compact,
    eyebrow: 'Contact',
    title: 'We are here to help',
    child: Wrap(
      spacing: 20,
      runSpacing: 20,
      children: [
        if (hospitalPhone(s).isNotEmpty)
          SizedBox(
            width: compact ? double.infinity : 380,
            child: _InfoCard(icon: Icons.call_outlined, title: 'Phone', text: hospitalPhone(s)),
          ),
        if (hospitalEmail(s).isNotEmpty)
          SizedBox(
            width: compact ? double.infinity : 380,
            child: _InfoCard(icon: Icons.email_outlined, title: 'Email', text: hospitalEmail(s)),
          ),
        SizedBox(
          width: compact ? double.infinity : 380,
          child: const _InfoCard(icon: Icons.emergency_outlined, title: 'Emergency unit', text: 'Open 24 hours, every day'),
        ),
        if ('${s.settings['address'] ?? ''}'.isNotEmpty)
          SizedBox(
            width: compact ? double.infinity : 380,
            child: _InfoCard(icon: Icons.location_on_outlined, title: 'Address', text: '${s.settings['address']}'),
          ),
      ],
    ),
  );

  Widget _footer(Session s) => Container(
    color: Brand.navy,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
    child: Text(
      '© ${DateTime.now().year} ${hospitalName(s)}. All rights reserved.',
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white70, fontSize: 13),
    ),
  );
}

// ── Slides ─────────────────────────────────────────────────────────────────

class _SlideData {
  final String badge, tagline, title, text;
  final Gradient gradient;
  final Widget visual;
  const _SlideData({required this.badge, required this.tagline, required this.title, required this.text, required this.gradient, required this.visual});
}

class _Slide extends StatelessWidget {
  final _SlideData data;
  final bool wide, compact;
  const _Slide({required this.data, required this.wide, required this.compact});

  @override
  Widget build(BuildContext context) {
    final align = compact ? TextAlign.center : TextAlign.start;
    final text = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        HeroBadge(badge: data.badge, tagline: data.tagline, center: compact),
        const SizedBox(height: 22),
        Text(
          data.title,
          textAlign: align,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 32 : (wide ? 54 : 44),
            fontWeight: FontWeight.w800,
            height: 1.12,
            letterSpacing: -1,
            shadows: const [Shadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 4))],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          data.text,
          textAlign: align,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: compact ? 16 : 19, height: 1.6),
        ),
      ],
    );
    return Container(
      decoration: BoxDecoration(gradient: data.gradient),
      child: Stack(
        children: [
          const Positioned(right: -120, top: -80, child: HeroRing(size: 420)),
          const Positioned(left: -160, bottom: -200, child: HeroRing(size: 460)),
          Padding(
            padding: EdgeInsets.fromLTRB(compact ? 56 : (wide ? 130 : 90), 30, compact ? 56 : (wide ? 130 : 90), 50),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: wide
                    ? Row(
                        children: [
                          Expanded(flex: 6, child: text),
                          const SizedBox(width: 48),
                          Expanded(flex: 5, child: Center(child: data.visual)),
                        ],
                      )
                    : text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo of the hospital building with the hospital name laid over it as a
/// large, semi-transparent watermark (first hero slide).
class _BuildingPhoto extends StatelessWidget {
  final String name;
  const _BuildingPhoto({required this.name});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: AspectRatio(
        aspectRatio: 346 / 280,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 30, offset: Offset(0, 14))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/images/hospital_building.webp', fit: BoxFit.cover, filterQuality: FilterQuality.medium),
              // Soft shade so the watermark stays readable on the bright sky and walls
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0x33000000), Color(0x11000000), Color(0x44000000)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
              // Soft dark-teal glow behind the name so it reads on the bright building
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.62,
                    colors: [Color(0x99062A33), Color(0x4D062A33), Color(0x00061A3A)],
                    stops: [0, 0.55, 1],
                  ),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _NameWatermark(name: name),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Elegant see-through name mark: a bold first line, a light, widely spaced
/// last word, fine rules either side and a soft teal glow.
class _NameWatermark extends StatelessWidget {
  final String name;
  const _NameWatermark({required this.name});

  @override
  Widget build(BuildContext context) {
    final words = name.toUpperCase().split(' ');
    final top = words.length > 1 ? words.sublist(0, words.length - 1).join(' ') : words.first;
    final bottom = words.length > 1 ? words.last : '';
    const glow = [
      Shadow(color: Color(0x991565C0), blurRadius: 22),
      Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 2)),
    ];
    Widget rule() => Container(
      width: 46,
      height: 1.4,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.85)]),
      ),
    );
    return Opacity(
      opacity: 0.9,
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(
          colors: [Colors.white, Color(0xFFEAF3FF), Brand.tealLight],
          stops: [0, 0.55, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              top,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 7, height: 1.05, shadows: glow),
            ),
            if (bottom.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  rule(),
                  const SizedBox(width: 14),
                  Text(
                    bottom,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500, letterSpacing: 14, height: 1, shadows: glow),
                  ),
                  const SizedBox(width: 0),
                  Transform.flip(flipX: true, child: rule()),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  const _HeroCard({required this.icon, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF7FAFE),
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 40, offset: Offset(0, 18))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: Stack(
            children: [
              Positioned(
                right: -70,
                top: -70,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: const BoxDecoration(color: Color(0xFFDDEBFB), shape: BoxShape.circle),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 32, 32, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Brand.mint,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFCFE2FA)),
                        ),
                        child: Icon(icon, color: Brand.teal, size: 28),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: Brand.ink),
                    ),
                    const SizedBox(height: 14),
                    ...children,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  final Session s;
  const _VisitCard({required this.s});

  @override
  Widget build(BuildContext context) {
    return _HeroCard(
      icon: Icons.schedule_outlined,
      title: 'Visit Us',
      children: [
        const _InfoRow(Icons.medical_services_outlined, 'Outpatient clinics', 'Monday to Saturday, 8.00 AM to 8.00 PM'),
        const _InfoRow(Icons.emergency_outlined, 'Emergency unit', 'Open 24 hours, every day'),
        if (hospitalPhone(s).isNotEmpty) _InfoRow(Icons.call_outlined, 'Phone', hospitalPhone(s)),
      ],
    );
  }
}

class _BookingCard extends StatelessWidget {
  final void Function(String) onBook;
  const _BookingCard({required this.onBook});

  @override
  Widget build(BuildContext context) {
    return _HeroCard(
      icon: Icons.event_available_outlined,
      title: 'Book an Appointment',
      children: [
        for (final b in _bookingTypes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: Brand.amberHalo, borderRadius: BorderRadius.circular(18)),
              child: FilledButton.icon(
                onPressed: () => onBook(b.$2),
                style: FilledButton.styleFrom(
                  backgroundColor: Brand.amber,
                  foregroundColor: Brand.ink,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                ),
                icon: Icon(b.$1),
                label: Text(b.$2),
              ),
            ),
          ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final bool dark;
  final VoidCallback onTap;
  const _ArrowButton({required this.icon, required this.dark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: dark ? const Color(0x55000000) : const Color(0x88FFFFFF),
      shape: CircleBorder(side: BorderSide(color: dark ? Colors.white38 : Colors.white)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 8 : 14),
          child: Icon(icon, color: Colors.white, size: MediaQuery.sizeOf(context).width < 700 ? 20 : 26),
        ),
      ),
    );
  }
}

// ── Small building blocks ──────────────────────────────────────────────────

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title, text;
  const _InfoCard({required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE1EAEB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: Brand.mint, borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: Brand.teal),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.ink),
          ),
          const SizedBox(height: 6),
          SelectableText(text, style: const TextStyle(color: AppColors.muted, height: 1.5)),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Brand.teal, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.ink),
              ),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(color: AppColors.muted, height: 1.4)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FloatingCircle extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  final Color border;
  final String? label;
  final Widget child;
  const _FloatingCircle({required this.tooltip, required this.onTap, required this.border, required this.child, this.label});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Material(
            color: Colors.white,
            shape: CircleBorder(side: BorderSide(color: border, width: 2.5)),
            elevation: 8,
            shadowColor: border.withValues(alpha: 0.5),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 66, height: 66, child: Center(child: child)),
            ),
          ),
          if (label != null)
            Positioned(
              bottom: -10,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFDDE5E7)),
                  ),
                  child: Text(
                    label!,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: Brand.ink),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Assistant ──────────────────────────────────────────────────────────────

/// A simple built-in helper that answers common visitor questions.
/// It does not give medical advice and does not use an AI service.
class _AssistantPanel extends StatefulWidget {
  const _AssistantPanel();

  @override
  State<_AssistantPanel> createState() => _AssistantPanelState();
}

class _AssistantPanelState extends State<_AssistantPanel> {
  final _input = TextEditingController();
  final _list = ScrollController();
  final List<(bool, String, InfoPage?)> _messages = [];

  static const _quick = ['Visiting hours', 'Book a doctor', 'Emergency', 'Our centres', 'Lab tests', 'Where are you?'];
  static const _stop = {'centre', 'unit', 'care', 'treatment', 'clinic', 'services', 'service', 'hospital', 'advanced', 'disease', 'your', 'here'};

  @override
  void initState() {
    super.initState();
    _messages.add((
      false,
      'Hello! I am the Care Assistant. Ask me about visiting hours, bookings, our centres and clinics, lab tests, emergencies or how to find us.',
      null,
    ));
  }

  @override
  void dispose() {
    _input.dispose();
    _list.dispose();
    super.dispose();
  }

  /// Finds the menu page that best matches the question, by the words in its title.
  InfoPage? _matchPage(String t) {
    InfoPage? best;
    var bestScore = 0;
    for (final p in allInfoPages) {
      final words = p.title.toLowerCase().split(RegExp(r'[^a-z]+')).where((w) => w.length >= 4 && !_stop.contains(w));
      var score = 0;
      for (final w in words) {
        final stem = w.length > 5 ? w.substring(0, w.length - 1) : w;
        if (t.contains(stem)) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best;
  }

  (String, InfoPage?) _answer(String q, Session s) {
    final t = q.toLowerCase();
    final phone = hospitalPhone(s);
    // "call +94 …" when a phone number is published, otherwise point to the front desk.
    final call = phone.isEmpty ? 'ask at our front desk' : 'call $phone';
    InfoPage? page(String slug) => infoPageFor(slug);
    if (t.contains('emerg') || t.contains('urgent') || t.contains('accident') || t.contains('ambulance')) {
      return (
        phone.isEmpty
            ? 'Our emergency unit is open 24 hours. For an emergency, come straight to the hospital.'
            : 'Our emergency unit is open 24 hours. For an emergency, call $phone right away or come straight to the hospital.',
        page('emergency-care'),
      );
    }
    final match = _matchPage(t);
    if (match != null) {
      return ('${match.title}: ${match.intro}', match);
    }
    if (t.contains('visit') || t.contains('hour') || t.contains('open') || t.contains('time')) {
      return ('Outpatient clinics are open Monday to Saturday, 8.00 AM to 8.00 PM. The emergency unit is open 24 hours, every day.', null);
    }
    if (t.contains('admi') || t.contains('room') || t.contains('ward') || t.contains('stay')) {
      return ('You can reserve a room in advance for a planned stay or surgery.', page('admission-reservation'));
    }
    if (t.contains('book') || t.contains('appoint') || t.contains('doctor') || t.contains('channel') || t.contains('consult')) {
      return (
        phone.isEmpty
            ? 'You can book a doctor at the hospital front desk. Open the page below to see our doctor bookings.'
            : 'Open Doctor Bookings and fill in the Request a Slot form. Our reception desk will call you to confirm a time. You can also call $phone.',
        page('doctor-bookings'),
      );
    }
    if (t.contains('lab') || t.contains('report') || t.contains('test') || t.contains('result') || t.contains('blood')) {
      return (
        'You can book lab tests ahead of time. Reports are shared with your doctor, and you can collect a printed copy at the laboratory counter.',
        page('lab-tests'),
      );
    }
    if (t.contains('pay') || t.contains('price') || t.contains('cost') || t.contains('bill') || t.contains('insur')) {
      return ('Payments are made at the hospital cashier. Please $call for prices or help with insurance.', page('online-payments'));
    }
    if (t.contains('centre') || t.contains('center') || t.contains('special')) {
      return ('Our centres of excellence include ${centrePages.take(6).map((p) => p.title).join(', ')} and more. Open the Centres menu to see them all.', null);
    }
    if (t.contains('service') || t.contains('clinic')) {
      return (
        'Our clinics include ${clinicPages.map((p) => p.title).join(', ')}. Hospital services include ${hospitalServicePages.map((p) => p.title).join(', ')}.',
        null,
      );
    }
    if (t.contains('where') || t.contains('address') || t.contains('locat') || t.contains('direction') || t.contains('find you')) {
      final addr = '${s.settings['address'] ?? ''}';
      return (
        addr.isEmpty
            ? (phone.isEmpty ? 'Please see the Contact section on the home page.' : 'Please call $phone for directions.')
            : (phone.isEmpty ? 'You can find us at $addr.' : 'You can find us at $addr. Call $phone if you need directions.'),
        null,
      );
    }
    if (t.contains('pharm') || t.contains('medicine') || t.contains('drug')) {
      return ('Our pharmacy is inside the hospital and fills prescriptions from our doctors during clinic hours.', null);
    }
    if (t.contains('job') || t.contains('career') || t.contains('vacanc') || t.contains('work')) {
      return ('We are always happy to hear from caring people. See the Careers section on the home page to find out how to send us your CV.', null);
    }
    if (t.contains('abroad') || t.contains('international') || t.contains('foreign')) {
      return ('Our international desk helps patients from abroad plan treatment and stay. See the International section on the home page.', null);
    }
    if (t.contains('hello') || t.contains('hi ') || t == 'hi' || t.contains('thank')) {
      return ('You are welcome! Ask me anything about the hospital.', null);
    }
    return (
      'Sorry, I can only answer common questions about the hospital. For anything else please $call. For medical advice, please speak to a doctor.',
      null,
    );
  }

  void _ask(String q) {
    final text = q.trim();
    if (text.isEmpty) return;
    final s = context.read<Session>();
    final (reply, link) = _answer(text, s);
    setState(() {
      _messages.add((true, text, null));
      _messages.add((false, reply, link));
    });
    _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_list.hasClients) _list.animateTo(_list.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Padding(
      padding: EdgeInsets.all(size.width < 500 ? 8 : 24),
      child: Material(
        elevation: 16,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        color: Colors.white,
        child: SizedBox(
          width: size.width < 500 ? size.width - 16 : 380,
          height: size.height < 700 ? size.height - 48 : 560,
          child: Column(
            children: [
              Container(
                decoration: const BoxDecoration(gradient: Brand.heroGradient),
                padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Icon(Icons.smart_toy_outlined, color: Brand.teal),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Care Assistant',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          Text('Answers common questions', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: _list,
                  padding: const EdgeInsets.all(14),
                  children: [
                    for (final m in _messages)
                      Align(
                        alignment: m.$1 ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 290),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(color: m.$1 ? Brand.teal : const Color(0xFFF0F5F5), borderRadius: BorderRadius.circular(16)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.$2, style: TextStyle(color: m.$1 ? Colors.white : Brand.ink, height: 1.4)),
                              if (m.$3 != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      GoRouter.of(context).go('/info/${m.$3!.slug}');
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: Icon(m.$3!.icon, size: 18),
                                    label: Text('Open ${m.$3!.title}'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final q in _quick)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(label: Text(q), onPressed: () => _ask(q)),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        onSubmitted: _ask,
                        decoration: const InputDecoration(hintText: 'Type your question'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(tooltip: 'Send', onPressed: () => _ask(_input.text), icon: const Icon(Icons.send)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A clickable row inside a dropdown panel, with a soft highlight on hover.
class _PanelTile extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  const _PanelTile({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      hoverColor: const Color(0xFFE8F1FD),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), child: child),
    ),
  );
}

// ── Find a specialist (doctors list by condition) ─────────────────────────────

/// One speciality: the conditions it treats, and which doctors in the system belong to it.
class _Speciality {
  final IconData icon;
  final String title, conditions;
  final List<String> match; // words in a doctor's speciality or department
  const _Speciality(this.icon, this.title, this.conditions, this.match);
}

const _specialities = [
  _Speciality(Icons.medical_services_outlined, 'General Medicine', 'Fever, infections, diabetes, high blood pressure, cholesterol and general check-ups',
      ['physician', 'general medicine', 'internal']),
  _Speciality(Icons.child_care_outlined, 'Paediatrics', "Children's illnesses, fever, asthma, growth and vaccinations", ['paediatric', 'pediatric']),
  _Speciality(Icons.pregnant_woman_outlined, 'Obstetrics & Gynaecology', "Pregnancy care, deliveries and women's health", ['obstetric', 'gynaec', 'gynec']),
  _Speciality(Icons.healing_outlined, 'Surgery', 'Appendicitis, hernia, gallstones, injuries and planned operations', ['surgeon', 'surgery']),
  _Speciality(Icons.monitor_heart_outlined, 'Cardiology', 'Chest pain, heart disease, palpitations and heart check-ups', ['cardio']),
  _Speciality(Icons.psychology_outlined, 'Neurology', 'Headaches, migraines, strokes, seizures and nerve problems', ['neuro']),
  _Speciality(Icons.accessibility_new_outlined, 'Orthopaedics', 'Bone fractures, joint pain, back pain and sports injuries', ['ortho']),
  _Speciality(Icons.water_drop_outlined, 'Nephrology', 'Kidney disease, kidney stones and dialysis care', ['nephro', 'kidney']),
  _Speciality(Icons.face_retouching_natural_outlined, 'Dermatology', 'Skin rashes, allergies, acne and eczema', ['dermat', 'skin']),
  _Speciality(Icons.visibility_outlined, 'Eye and ENT', 'Eye problems, ear, nose and throat conditions', ['eye', 'ophthal', 'ent ', 'otolaryng']),
];

class _SpecialistsSection extends StatefulWidget {
  final bool compact;
  final VoidCallback onRequest;
  const _SpecialistsSection({required this.compact, required this.onRequest});
  @override
  State<_SpecialistsSection> createState() => _SpecialistsSectionState();
}

class _SpecialistsSectionState extends State<_SpecialistsSection> {
  late final Future<dynamic> _doctors = api.get('/public/doctors');
  String _filter = '';

  static const _days = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String _time(String hhmm) {
    final p = hhmm.split(':');
    final h = int.parse(p[0]), m = p.length > 1 ? p[1] : '00';
    return '${h == 0 ? 12 : (h > 12 ? h - 12 : h)}.$m ${h < 12 ? 'AM' : 'PM'}';
  }

  String _clinics(List clinics) {
    if (clinics.isEmpty) return 'Clinic times on request';
    // Same hours on several days in a row are shown once, e.g. "Mon-Fri 8.00 AM-12.00 PM, 2.00 PM-5.00 PM".
    final byDay = <int, String>{};
    for (final c in clinics) {
      final d = (c['day'] as num).toInt().clamp(1, 7);
      final t = '${_time(c['start'])}-${_time(c['end'])}';
      byDay[d] = byDay[d] == null ? t : '${byDay[d]}, $t';
    }
    final days = byDay.keys.toList()..sort();
    final parts = <String>[];
    var i = 0;
    while (i < days.length) {
      var j = i;
      while (j + 1 < days.length && days[j + 1] == days[j] + 1 && byDay[days[j + 1]] == byDay[days[i]]) {
        j++;
      }
      final label = i == j ? _days[days[i]] : '${_days[days[i]]}-${_days[days[j]]}';
      parts.add('$label ${byDay[days[i]]}');
      i = j + 1;
    }
    return parts.join(' · ');
  }

  bool _belongs(dynamic d, _Speciality sp) {
    final text = '${d['specialization'] ?? ''} ${d['department'] ?? ''} '.toLowerCase();
    return sp.match.any(text.contains);
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    return Container(
      color: const Color(0xFFF4F7FC),
      padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 48, vertical: compact ? 40 : 64),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('FIND A SPECIALIST', style: TextStyle(color: Brand.teal, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 13)),
              const SizedBox(height: 8),
              Text('Doctors and specialists for every condition',
                  style: TextStyle(fontSize: compact ? 24 : 34, fontWeight: FontWeight.w800, color: Brand.ink, letterSpacing: -0.5)),
              const SizedBox(height: 10),
              const Text(
                'Choose your health concern to see which clinic treats it and our doctors there. Then send a Request a Slot form and our reception desk will call you.',
                style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.6),
              ),
              const SizedBox(height: 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: TextField(
                  onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search a condition or doctor, e.g. diabetes, fever, Dr. Fernando',
                    prefixIcon: const Icon(Icons.search_rounded, color: Brand.teal),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: Color(0xFFDCE3EC))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: Color(0xFFDCE3EC))),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FutureBuilder<dynamic>(
                future: _doctors,
                builder: (context, snap) {
                  final doctors = snap.hasData ? snap.data as List : const [];
                  final cards = <Widget>[];
                  for (final sp in _specialities) {
                    final docs = doctors.where((d) => _belongs(d, sp)).toList();
                    final hay = '${sp.title} ${sp.conditions} ${docs.map((d) => d['name']).join(' ')}'.toLowerCase();
                    if (_filter.isNotEmpty && !hay.contains(_filter)) continue;
                    cards.add(SizedBox(width: compact ? double.infinity : 395, child: _specialityCard(sp, docs, loading: !snap.hasData && !snap.hasError)));
                  }
                  if (cards.isEmpty) {
                    return const Text('No clinic matches that search. Please call us and we will guide you.', style: TextStyle(color: AppColors.muted));
                  }
                  return Wrap(spacing: 20, runSpacing: 20, children: cards);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _specialityCard(_Speciality sp, List docs, {required bool loading}) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE1EAEB)),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: Brand.mint, borderRadius: BorderRadius.circular(14)),
                child: Icon(sp.icon, color: Brand.teal),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(sp.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.ink))),
            ],
          ),
          const SizedBox(height: 10),
          Text(sp.conditions, style: const TextStyle(color: AppColors.muted, height: 1.5)),
          const SizedBox(height: 14),
          if (loading)
            const LinearProgressIndicator()
          else if (docs.isEmpty)
            const Text('Specialist clinic: request a slot and we will arrange a suitable doctor.',
                style: TextStyle(fontStyle: FontStyle.italic, color: AppColors.muted, fontSize: 13.5))
          else
            for (final d in docs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(radius: 16, backgroundColor: Brand.mint, child: Icon(Icons.person_rounded, size: 18, color: Brand.teal)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d['name']}', style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.ink)),
                          Text('${d['specialization'] ?? ''}', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                          Text(_clinics(d['clinics'] as List), style: const TextStyle(fontSize: 12.5, color: Brand.teal)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: widget.onRequest,
              style: FilledButton.styleFrom(backgroundColor: Brand.amber, foregroundColor: Brand.ink),
              icon: const Icon(Icons.event_available_rounded, size: 18),
              label: const Text('Request a slot'),
            ),
          ),
        ],
      ),
    );
  }
}