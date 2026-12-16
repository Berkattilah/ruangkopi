// RuangKopi ADMIN - Panel admin reservasi meja & poin loyalitas | Pemrograman Mobile UAS | Kelompok 8
// Struktur: main.dart (konstanta, util, suara, tema, splash, shell navigasi)
//   db.dart (SQLite & aturan data) | auth.dart (login/register) | dashboard.dart | reservasi.dart
//   meja.dart | loyalty.dart (poin pelanggan) | profil.dart | print.dart | widgets.dart | ui.dart
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'auth.dart';
import 'dashboard.dart';
import 'db.dart';
import 'loyalty.dart';
import 'meja.dart';
import 'profil.dart';
import 'reservasi.dart';
import 'widgets.dart';

// ===== [1] Konstanta & util =====
const maroon = Color(0xFF4A0E17), maroonL = Color(0xFF6E1B28), gold = Color(0xFFD9B77E), cream = Color(0xFFF5EBDD);
const emerald = Color(0xFF2E8B6E), wine = Color(0xFF260610);
const slots = ['10:00', '12:00', '14:00', '16:00', '18:00', '20:00'];
const statuses = ['Menunggu', 'Dikonfirmasi', 'Selesai', 'Dibatalkan'];
const stCol = {
  'Menunggu': Color(0xFFE0A84F), 'Dikonfirmasi': Color(0xFF6FBF8B),
  'Selesai': Color(0xFF8FA3C7), 'Dibatalkan': Color(0xFFD9667A),
};
const cafeWa = '081257295356';
const cafeLocationName = 'Politeknik Negeri Banjarmasin';
const cafeAddress = 'Jl. Brig Jend. Hasan Basri, Pangeran, Kec. Banjarmasin Utara, Kota Banjarmasin, Kalimantan Selatan 70124';
// Koordinat Politeknik Negeri Banjarmasin (3°17'44.880"S, 114°34'53.904"E -> -3.295800, 114.581640)
const cafeLat = -3.295800, cafeLng = 114.581640;
const cafeMaps = 'https://www.google.com/maps/search/?api=1&query=$cafeLat,$cafeLng';
const cafeRute = 'https://www.google.com/maps/dir/?api=1&destination=$cafeLat,$cafeLng&travelmode=driving';

// Kode rahasia untuk mendaftar sebagai admin (ganti sesuai keinginan; hanya orang yang tahu kode ini yang bisa daftar)
const adminKode = 'KELOMPOK8';
// Aturan poin loyalitas
const rpPerPoin = 10000; // Rp 10.000 = 1 poin
const poinBonus = 20; // reservasi selesai = +20 poin (sekali per reservasi)

late SharedPreferences prefs;
int get adminId => prefs.getInt('admin_id') ?? 0;

String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String idn(String s) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  final d = DateTime.parse(s);
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}
String rp(int v) => 'Rp ${v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';
// Slot berlangsung 2 jam: reservasi masih bisa dicatat (walk-in) sampai slot-nya berakhir
bool isPast(String t, String j) => DateTime.parse('$t $j:00').add(const Duration(hours: 2)).isBefore(DateTime.now());
void toast(BuildContext c, String m) => ScaffoldMessenger.of(c)
    .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
Future<void> open(BuildContext c, String u) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && c.mounted) toast(c, 'Tidak bisa membuka aplikasi. Pastikan WhatsApp / Google Maps terpasang');
}
TextStyle serif(double size, {Color? c, FontWeight w = FontWeight.w600, double? ls}) =>
    GoogleFonts.cormorantGaramond(fontSize: size, fontWeight: w, color: c, letterSpacing: ls);

// Normalisasi nomor HP ke format internasional tanpa "+" (contoh: 0812-3456-7890 -> 6281234567890)
String waNum(String s) {
  var d = s.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('620')) d = '62${d.substring(3)}'; // salah ketik +620812...
  if (d.startsWith('0')) d = '62${d.substring(1)}';
  if (d.startsWith('8')) d = '62$d';
  return d;
}
bool validWa(String s) => RegExp(r'^628\d{7,11}$').hasMatch(waNum(s));
// Tampilan lokal untuk kolom input (628xxx -> 08xxx)
String telpLokal(String s) {
  final d = waNum(s);
  return d.startsWith('62') ? '0${d.substring(2)}' : s;
}
String telpTampil(String s) {
  final d = waNum(s);
  return d.isEmpty ? s : '+$d';
}

Route<T> route<T>(Widget w) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => w,
      transitionsBuilder: (_, a, __, c) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
        child: SlideTransition(
            position: Tween(begin: const Offset(0, .05), end: Offset.zero)
                .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: c),
      ),
    );

// ===== [3] Suara =====
class Snd {
  static bool on = true;
  static final _p = AudioPlayer();
  static final _m = AudioPlayer();
  static bool music = prefs.getBool('musik') ?? true, started = false;
  static bool _ready = false, _bg = false;

  static Future<void> _init() async {
    if (_ready) return;
    _ready = true;
    final ctx = AudioContext(
      android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
      iOS: AudioContextIOS(category: AVAudioSessionCategory.playback, options: {AVAudioSessionOptions.mixWithOthers}),
    );
    try {
      await AudioPlayer.global.setAudioContext(ctx);
    } catch (_) {}
    try {
      await _p.setAudioContext(ctx);
      await _m.setAudioContext(ctx);
      await _p.setPlayerMode(PlayerMode.lowLatency);
    } catch (_) {}
    _m.onPlayerStateChanged.listen((st) async {
      if (!music || _bg) return;
      if (st == PlayerState.paused) {
        try {
          await _m.resume();
        } catch (_) {}
      } else if (st == PlayerState.stopped || st == PlayerState.completed) {
        started = false;
        startMusic();
      }
    });
  }

  static Future<void> startMusic() async {
    if (!music || started || _bg) return;
    started = true;
    try {
      await _init();
      await _m.setReleaseMode(ReleaseMode.loop);
      await _m.setVolume(.3);
      await _m.play(AssetSource('sounds/jazz.wav'));
    } catch (_) {
      started = false;
    }
  }

  static Future<void> toggleMusic(bool v) async {
    music = v;
    await prefs.setBool('musik', v);
    if (!v) {
      started = false;
      try {
        await _m.stop();
      } catch (_) {}
    } else {
      await startMusic();
    }
  }

  static Future<void> lifecycle(AppLifecycleState st) async {
    if (st == AppLifecycleState.resumed) {
      _bg = false;
      started = false;
      await startMusic();
    } else if (st == AppLifecycleState.paused || st == AppLifecycleState.hidden) {
      _bg = true;
      try {
        await _m.pause();
      } catch (_) {}
    }
  }

  static Future<void> play(String n) async {
    startMusic();
    if (!on) return;
    try {
      await _init();
      await _p.stop();
      await _p.play(AssetSource('sounds/$n.wav'));
    } catch (_) {}
  }
}

// ===== [4] UI =====
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  await DB.init();
  Snd.on = prefs.getBool('suara') ?? true;
  runApp(const App());
}

TextTheme _buildElegantTextTheme(TextTheme base) {
  final bodyTheme = GoogleFonts.plusJakartaSansTextTheme(base);
  return bodyTheme.copyWith(
    displayLarge: GoogleFonts.cormorantGaramond(textStyle: base.displayLarge, fontWeight: FontWeight.w500),
    displayMedium: GoogleFonts.cormorantGaramond(textStyle: base.displayMedium, fontWeight: FontWeight.w500),
    displaySmall: GoogleFonts.cormorantGaramond(textStyle: base.displaySmall, fontWeight: FontWeight.w500),
    headlineLarge: GoogleFonts.cormorantGaramond(textStyle: base.headlineLarge, fontWeight: FontWeight.w600),
    headlineMedium: GoogleFonts.cormorantGaramond(textStyle: base.headlineMedium, fontWeight: FontWeight.w600),
    headlineSmall: GoogleFonts.cormorantGaramond(textStyle: base.headlineSmall, fontWeight: FontWeight.w600),
    titleLarge: GoogleFonts.cormorantGaramond(textStyle: base.titleLarge, fontWeight: FontWeight.w600, letterSpacing: 1.2),
    titleMedium: GoogleFonts.plusJakartaSans(textStyle: base.titleMedium, fontWeight: FontWeight.w600),
    titleSmall: GoogleFonts.plusJakartaSans(textStyle: base.titleSmall, fontWeight: FontWeight.w500),
    bodyLarge: GoogleFonts.plusJakartaSans(textStyle: base.bodyLarge, height: 1.4),
    bodyMedium: GoogleFonts.plusJakartaSans(textStyle: base.bodyMedium, height: 1.35),
    bodySmall: GoogleFonts.plusJakartaSans(textStyle: base.bodySmall, height: 1.3),
    labelLarge: GoogleFonts.plusJakartaSans(textStyle: base.labelLarge, fontWeight: FontWeight.w600, letterSpacing: 0.4),
  );
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: maroon,
      colorScheme: const ColorScheme.dark(
          primary: gold, onPrimary: maroon, secondary: Color(0xFFB23A48), surface: maroon, onSurface: cream, error: Color(0xFFD9667A)),
      appBarTheme: const AppBarTheme(backgroundColor: maroon, foregroundColor: gold, elevation: 0),
      cardTheme: CardThemeData(color: maroonL, elevation: 2, margin: const EdgeInsets.symmetric(vertical: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      inputDecorationTheme: InputDecorationTheme(
          filled: true, fillColor: maroonL,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
    );
    return MaterialApp(
      title: 'RuangKopi Admin',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(textTheme: _buildElegantTextTheme(base.textTheme)),
      home: const Splash(),
    );
  }
}

// Animasi muncul bertahap (fade + slide)
class Pop extends StatelessWidget {
  final int i;
  final Widget child;
  const Pop(this.i, this.child, {super.key});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 400 + (i > 8 ? 8 : i) * 70),
        curve: Curves.easeOutCubic,
        builder: (_, v, ch) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 28 * (1 - v)), child: ch)),
        child: child,
      );
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashS();
}

class _SplashS extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  @override
  void initState() {
    super.initState();
    _go();
  }

  // Sudah login -> langsung ke dashboard, belum -> halaman login
  Future<void> _go() async {
    await Future.delayed(const Duration(milliseconds: 2300));
    Widget next = const LoginScreen();
    final id = prefs.getInt('admin_id');
    if (id != null) {
      if (await DB.adminById(id) != null) {
        next = const Home();
      } else {
        await prefs.remove('admin_id');
      }
    }
    if (mounted) Navigator.pushReplacement(context, route(next));
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = CurvedAnimation(parent: a, curve: Curves.elasticOut);
    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: a,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ScaleTransition(scale: s, child: const Logo(s: 140)),
            const SizedBox(height: 24),
            Text('RuangKopi', style: GoogleFonts.cormorantGaramond(fontSize: 38, letterSpacing: 6, color: gold, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('PANEL ADMIN', style: TextStyle(color: cream.withValues(alpha: .8), letterSpacing: 5, fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

// ---- Shell admin: halaman + dock navigasi liquid glass yang bisa digeser ----
class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeS();
}

class _HomeS extends State<Home> with WidgetsBindingObserver {
  int i = 0;
  late final PageController _pageController = PageController(initialPage: i);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Snd.startMusic();
  }

  @override
  void dispose() {
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) => Snd.lifecycle(st);

  void _selectTab(int target) {
    if (target == i) return;
    setState(() => i = target);
    _pageController.animateToPage(target, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext c) {
    final pages = [DashboardTab(onGoto: _selectTab), const ReservasiTab(), const MejaTab(), const PoinTab(), const ProfileTab()];
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        centerTitle: true,
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          const Logo(s: 34),
          const SizedBox(width: 10),
          Text('RuangKopi', style: GoogleFonts.cormorantGaramond(fontSize: 26, letterSpacing: 3.5, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(border: Border.all(color: gold), borderRadius: BorderRadius.circular(8)),
            child: const Text('ADMIN', style: TextStyle(fontSize: 9, letterSpacing: 1.5, color: gold, fontWeight: FontWeight.w700)),
          ),
        ]),
        actions: [
          IconButton(tooltip: 'Musik jazz', icon: Icon(Snd.music ? Icons.music_note : Icons.music_off), onPressed: () async {
            await Snd.toggleMusic(!Snd.music);
            setState(() {});
          })
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [maroon, wine])),
        child: PageView(
          controller: _pageController,
          onPageChanged: (idx) {
            if (idx != i) {
              Snd.play('click');
              setState(() => i = idx);
            }
          },
          children: pages,
        ),
      ),
      bottomNavigationBar: LiquidGlassNavDock(
        currentIndex: i,
        onChanged: _selectTab,
        items: const [
          (Icons.dashboard_outlined, Icons.dashboard, 'Beranda'),
          (Icons.event_note_outlined, Icons.event_note, 'Reservasi'),
          (Icons.table_restaurant_outlined, Icons.table_restaurant, 'Meja'),
          (Icons.card_giftcard_outlined, Icons.card_giftcard, 'Poin'),
          (Icons.person_outline, Icons.person, 'Profil'),
        ],
      ),
    );
  }
}
