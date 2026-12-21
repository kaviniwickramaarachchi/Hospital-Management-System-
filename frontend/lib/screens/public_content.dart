import 'package:material_ui/material_ui.dart';

/// Content for the public website's menu pages (/info/slug).
/// All wording is placeholder text for City General Hospital: edit freely.
class InfoPage {
  final String slug, title, subtitle, group;
  final IconData icon;
  final String intro;
  final List<String> points;

  /// Booking pages show a "Request a slot" form that goes to the reception desk.
  final bool booking;
  const InfoPage(this.slug, this.title, this.subtitle, this.group, this.icon, this.intro, this.points, {this.booking = false});
}

const _centrePoints = [
  'Consultations with experienced specialist doctors',
  'Modern equipment and same-day investigations where possible',
  'Care plans explained clearly to you and your family',
  'Follow-up clinics and support after treatment',
];

InfoPage _centre(String slug, String title, IconData icon, String about) =>
    InfoPage(slug, title, 'Centre of excellence', 'Centres', icon, about, _centrePoints);

InfoPage _clinic(String slug, String title, IconData icon, String about, [List<String> points = _centrePoints]) =>
    InfoPage(slug, title, 'Clinic', 'Services', icon, about, points);

InfoPage _service(String slug, String title, IconData icon, String about, List<String> points) =>
    InfoPage(slug, title, 'Hospital service', 'Services', icon, about, points);

final bookingPages = [
  const InfoPage(
    'doctor-bookings',
    'Doctor Bookings',
    'Find your Doctor',
    'Bookings',
    Icons.medical_services_outlined,
    'Channel a specialist at a time that suits you. Tell us who you would like to see, or describe your problem and we will find the right doctor.',
    ['Specialists in many fields, every day of the week', 'Morning and evening clinic sessions', 'Reminder call before your appointment'],
    booking: true,
  ),
  const InfoPage(
    'admission-reservation',
    'Admission Reservation',
    'Reserve an Admission',
    'Bookings',
    Icons.bed_outlined,
    'Planning a surgery or a hospital stay? Reserve your room in advance so everything is ready when you arrive.',
    ['Standard, semi-private and private rooms', 'Help with insurance paperwork', 'Pre-admission tests arranged for you'],
    booking: true,
  ),
  const InfoPage(
    'service-bookings',
    'Service Bookings',
    'Book your service here',
    'Bookings',
    Icons.assignment_outlined,
    'Book scans, physiotherapy, dialysis sessions, health checks and other hospital services ahead of time.',
    ['Choose a date and time that suits you', 'Clear preparation instructions', 'Short waiting times on the day'],
    booking: true,
  ),
  const InfoPage(
    'lab-tests',
    'Lab Tests',
    'Pay your Lab test here',
    'Bookings',
    Icons.biotech_outlined,
    'Book blood tests and other laboratory investigations. You can pay at the laboratory counter when you come in.',
    ['Fasting and non-fasting tests', 'Home sample collection on request', 'Reports shared with your doctor'],
    booking: true,
  ),
];

final aboutPages = [
  const InfoPage(
    'our-story',
    'Our Story',
    'Who we are',
    'About',
    Icons.auto_stories_outlined,
    'City General Hospital began as a small community clinic and has grown into a full general hospital caring for thousands of families every year.',
    ['Founded to bring quality care close to home', 'Grown step by step with our community', 'Still guided by the same patient-first values'],
  ),
  const InfoPage(
    'chairmans-message',
    "Chairman's Message",
    'A word from our chairman',
    'About',
    Icons.record_voice_over_outlined,
    'Thank you for trusting us with your health. Our promise is simple: safe, kind and affordable care for every patient, every day.',
    ['Investing in people and modern equipment', 'Listening to patients and improving every year', 'Working hand in hand with our community'],
  ),
  const InfoPage(
    'awards',
    'Awards & Recognitions',
    'Celebrating our teams',
    'About',
    Icons.emoji_events_outlined,
    'Our doctors, nurses and staff are proud of the recognition they have earned for quality, safety and patient care.',
    ['Quality and patient safety programmes', 'Clinical excellence by our specialists', 'Community service and health camps'],
  ),
  const InfoPage(
    'annual-reports',
    'Annual Reports',
    'Our performance',
    'About',
    Icons.description_outlined,
    'Our annual reports share how we performed, what we invested in and our plans for the year ahead. Ask our office for a copy.',
    ['Yearly financial and operating results', 'Growth in services and facilities', 'Our goals for the coming year'],
  ),
  const InfoPage(
    'resident-consultants',
    'Resident Consultants',
    'Specialists on site',
    'About',
    Icons.groups_outlined,
    'Our resident consultants are based at the hospital full time, so expert help is always close at hand for patients on the wards.',
    ['Available for inpatients day and night', 'Lead our specialist centres', 'Supported by experienced nursing teams'],
  ),
];

final centrePages = [
  _centre(
    'heart-centre',
    'Heart Centre',
    Icons.monitor_heart_outlined,
    'Complete heart care, from check-ups and ECGs to echocardiography and cardiology clinics.',
  ),
  _centre('neuro-centre', 'Neuro Centre', Icons.psychology_outlined, 'Diagnosis and treatment of brain, spine and nerve conditions by our neurology team.'),
  _centre(
    'rheumatology-sports',
    'Rheumatology & Sports Medicine',
    Icons.sports_handball_outlined,
    'Care for arthritis, joint pain and sports injuries, with rehabilitation to get you moving again.',
  ),
  _centre('ent', 'Ear Nose & Throat Treatment', Icons.hearing_outlined, 'Treatment for ear, nose and throat problems, hearing tests and ENT surgery.'),
  _centre('fertility-centre', 'Fertility Centre', Icons.child_care_outlined, 'Caring support and modern treatment for couples hoping to start a family.'),
  _centre('radiology-imaging', 'Radiology & Imaging', Icons.settings_overscan_outlined, 'X-ray, ultrasound, CT and other scans with quick, clear reports.'),
  _centre('mother-baby', 'Mother & Baby', Icons.child_friendly_outlined, 'Antenatal care, safe deliveries and newborn care in a family-friendly ward.'),
  _centre(
    'skin-cosmetic',
    'Skin Care & Cosmetic Centre',
    Icons.face_retouching_natural_outlined,
    'Treatment for skin conditions and cosmetic care by qualified specialists.',
  ),
  _centre('dental-unit', 'Dental Unit', Icons.mood_outlined, 'Check-ups, fillings, cleaning and dental surgery for the whole family.'),
  _centre('diabetes-centre', 'Diabetes Centre', Icons.bloodtype_outlined, 'Help to manage diabetes with regular reviews, education and diet advice.'),
  _centre('elite-vip', 'Elite VIP Centre', Icons.workspace_premium_outlined, 'Private, comfortable care with dedicated staff and priority appointments.'),
  _centre('elite-corporate', 'Elite Corporate Centre', Icons.business_center_outlined, 'Health checks and care packages for companies and their employees.'),
  _centre('cancer-blood', 'Cancer and Blood Disease', Icons.healing_outlined, 'Diagnosis, treatment and support for cancer and blood disorders.'),
  _centre('vaccination-centre', 'Vaccination Centre', Icons.vaccines_outlined, 'Childhood, adult and travel vaccines in a friendly clinic.'),
  _centre('bone-marrow', 'Bone Marrow Transplant Unit', Icons.biotech_outlined, 'Specialised transplant care in a protected, closely monitored unit.'),
  _centre(
    'lasik-eye',
    'Lasik & Advanced Eye Care Centre',
    Icons.visibility_outlined,
    'Eye tests, cataract surgery, laser vision correction and specialist eye care.',
  ),
];

final clinicPages = [
  _clinic(
    'physiotherapy',
    'Physiotherapy',
    Icons.accessibility_new_outlined,
    'Exercise and hands-on therapy to reduce pain and help you recover after injury or surgery.',
  ),
  _clinic('blood-bank', 'Blood Bank', Icons.water_drop_outlined, 'Safe, tested blood for patients who need it. Donors are always welcome.', [
    'Blood donation every weekday',
    'Careful testing of every donation',
    'Blood ready for emergencies 24 hours a day',
  ]),
  _clinic('nutrition-dietetics', 'Nutrition & Dietetics', Icons.restaurant_outlined, 'Personal eating plans for weight, diabetes, heart health and recovery.'),
  _clinic('dialysis-unit', 'Dialysis Unit', Icons.opacity_outlined, 'Comfortable dialysis sessions with experienced kidney care nurses.'),
  _clinic('urology-kidney', 'Urology & Kidney Clinic', Icons.medication_liquid_outlined, 'Care for kidney stones, prostate and urinary problems.'),
];

final hospitalServicePages = [
  _service('emergency-care', 'Emergency Care', Icons.emergency_outlined, 'Our emergency unit is open 24 hours a day, every day, with doctors always on duty.', [
    'Open 24 hours, every day',
    'Ambulance service on call',
    'Direct links to theatre and intensive care',
  ]),
  _service('theater', 'Theater', Icons.local_hospital_outlined, 'Modern operating theatres for planned and emergency surgery.', [
    'Fully equipped operating theatres',
    'Experienced surgeons and anaesthetists',
    'Close care in recovery',
  ]),
  _service('laboratory', 'Laboratory', Icons.science_outlined, 'Accurate blood and other tests, with results shared quickly with your doctor.', [
    'Open for samples every day',
    'Home sample collection on request',
    'Quality-checked results',
  ]),
  _service('health-checks', 'Health Checks', Icons.fact_check_outlined, 'Full body check-up packages for men, women, children and seniors.', [
    'Packages for every age',
    'All tests completed in one visit',
    'Results explained by a doctor',
  ]),
  _service(
    'online-payments',
    'Online Payments',
    Icons.payments_outlined,
    'Please pay at the hospital cashier for now. Call us and we will help you with other ways to pay.',
    ['Cash and card payments at the cashier', 'Itemised bills for every visit', 'Help with insurance claims'],
  ),
];

final newsPages = [
  const InfoPage(
    'videos',
    'Videos',
    'Watch and learn',
    'News',
    Icons.smart_display_outlined,
    'Short videos from our doctors about staying healthy, preparing for tests and caring for loved ones.',
    ['Health talks by our specialists', 'Guides to our services', 'Patient stories'],
  ),
  const InfoPage(
    'promotions',
    'Ongoing Promotions',
    'Special offers',
    'News',
    Icons.local_offer_outlined,
    'Ask about our current health check and service offers at reception or by phone.',
    ['Seasonal health check packages', 'Family and senior citizen offers', 'Corporate wellness offers'],
  ),
  const InfoPage(
    'news-blogs',
    'News & Blogs',
    'Latest from the hospital',
    'News',
    Icons.newspaper_outlined,
    'Hospital news, new services and articles written by our doctors.',
    ['New services and facilities', 'Health camps and events', 'Articles by our specialists'],
  ),
  const InfoPage(
    'learnings',
    'Learnings',
    'Training and education',
    'News',
    Icons.school_outlined,
    'Training programmes and talks for healthcare workers and the public.',
    ['Nursing and allied health training', 'First aid and life support classes', 'Public health talks'],
  ),
];

final allInfoPages = [...bookingPages, ...aboutPages, ...centrePages, ...clinicPages, ...hospitalServicePages, ...newsPages];

InfoPage? infoPageFor(String slug) {
  for (final p in allInfoPages) {
    if (p.slug == slug) return p;
  }
  return null;
}
