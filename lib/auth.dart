// Login & Register admin. Password disimpan sebagai hash SHA-256 + salt acak (tidak pernah disimpan polos)
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'db.dart';
import 'main.dart';
import 'widgets.dart';

String newSalt() {
  final r = Random.secure();
  return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
}

String hashPw(String pw, String salt) {
  List<int> h = utf8.encode('$salt:$pw');
  for (var i = 0; i < 2000; i++) {
    h = sha256.convert(h).bytes;
  }
  return base64Url.encode(h);
}

Future<void> masukHome(BuildContext c, int id) async {
  await prefs.setInt('admin_id', id);
  Snd.play('success');
  if (c.mounted) Navigator.pushAndRemoveUntil(c, route(const Home()), (_) => false);
}

Future<void> keluar(BuildContext c) async {
  await prefs.remove('admin_id');
  if (c.mounted) Navigator.pushAndRemoveUntil(c, route(const LoginScreen()), (_) => false);
}

// Latar & kartu kaca yang dipakai halaman login/register
class _AuthShell extends StatelessWidget {
  final String judul, sub;
  final Widget child;
  final bool back;
  const _AuthShell({required this.judul, required this.sub, required this.child, this.back = false});
  @override
  Widget build(BuildContext c) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(backgroundColor: Colors.transparent, leading: back ? const BackButton() : null, automaticallyImplyLeading: back),
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [maroon, wine])),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Logo(s: 96),
                    const SizedBox(height: 12),
                    Text(judul, style: GoogleFonts.cormorantGaramond(fontSize: 34, letterSpacing: 3, color: gold, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(sub, textAlign: TextAlign.center, style: TextStyle(color: cream.withValues(alpha: .8))),
                    const SizedBox(height: 22),
                    LiquidGlassPanel(borderRadius: 28, padding: const EdgeInsets.all(22), child: child),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LS();
}

class _LS extends State<LoginScreen> {
  final k = GlobalKey<FormState>();
  final u = TextEditingController(), p = TextEditingController();
  bool hide = true, busy = false, belumAda = false;
  int gagal = 0;
  DateTime? lock;

  @override
  void initState() {
    super.initState();
    DB.adminCount().then((n) {
      if (mounted) setState(() => belumAda = n == 0);
    });
  }

  @override
  void dispose() {
    u.dispose();
    p.dispose();
    super.dispose();
  }

  Future<void> _masuk() async {
    if (!k.currentState!.validate()) return;
    if (lock != null && DateTime.now().isBefore(lock!)) {
      Snd.play('error');
      toast(context, 'Terlalu banyak percobaan. Coba lagi ${lock!.difference(DateTime.now()).inSeconds + 1} detik lagi');
      return;
    }
    setState(() => busy = true);
    final a = await DB.adminByUsername(u.text);
    final ok = a != null && hashPw(p.text, a['salt'] as String) == a['hash'];
    if (!ok) {
      gagal++;
      if (gagal >= 5) {
        lock = DateTime.now().add(const Duration(seconds: 30));
        gagal = 0;
      }
      Snd.play('error');
      if (mounted) {
        setState(() => busy = false);
        toast(context, 'Username atau password salah');
      }
      return;
    }
    await masukHome(context, a['id'] as int);
  }

  @override
  Widget build(BuildContext c) => _AuthShell(
        judul: 'RuangKopi',
        sub: 'Masuk ke panel admin',
        child: Form(
          key: k,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (belumAda)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: gold.withValues(alpha: .16), borderRadius: BorderRadius.circular(14)),
                child: const Row(children: [
                  Icon(Icons.info_outline, color: gold),
                  SizedBox(width: 10),
                  Expanded(child: Text('Belum ada akun admin. Daftar dulu di bawah.')),
                ]),
              ),
            TextFormField(
              controller: u,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.person)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Username wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: p,
              obscureText: hide,
              onFieldSubmitted: (_) => _masuk(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Password wajib diisi' : null,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: busy ? null : _masuk,
              icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
              label: Text(busy ? 'Memeriksa...' : 'Masuk'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () {
                Snd.play('click');
                Navigator.push(c, route(const RegisterScreen()));
              },
              child: const Text('Belum punya akun? Daftar admin'),
            ),
          ]),
        ),
      );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RS();
}

class _RS extends State<RegisterScreen> {
  final k = GlobalKey<FormState>();
  final nama = TextEditingController(), user = TextEditingController(), telp = TextEditingController();
  final pw = TextEditingController(), pw2 = TextEditingController(), kode = TextEditingController();
  bool hide = true, busy = false;

  @override
  void dispose() {
    for (final t in [nama, user, telp, pw, pw2, kode]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _daftar() async {
    if (!k.currentState!.validate()) {
      Snd.play('error');
      return;
    }
    setState(() => busy = true);
    try {
      if (await DB.adminByUsername(user.text) != null) throw AppErr('Username sudah dipakai, pilih yang lain');
      final salt = newSalt();
      final id = await DB.addAdmin(nama.text, user.text, waNum(telp.text), salt, hashPw(pw.text, salt));
      if (mounted) toast(context, 'Akun admin berhasil dibuat 🎉');
      if (mounted) await masukHome(context, id);
    } catch (e) {
      Snd.play('error');
      if (mounted) {
        setState(() => busy = false);
        toast(context, e is AppErr ? e.msg : 'Gagal mendaftar, coba lagi');
      }
    }
  }

  @override
  Widget build(BuildContext c) => _AuthShell(
        judul: 'Daftar Admin',
        sub: 'Buat akun untuk mengelola RuangKopi',
        back: true,
        child: Form(
          key: k,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: nama,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nama lengkap', prefixIcon: Icon(Icons.badge)),
              validator: (v) => (v == null || v.trim().length < 3) ? 'Minimal 3 karakter' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: user,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9_.]'))],
              decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email), helperText: 'Huruf, angka, titik, underscore (4-20)'),
              validator: (v) => RegExp(r'^[a-zA-Z0-9_.]{4,20}$').hasMatch(v ?? '') ? null : 'Username 4-20 karakter',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: telp,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'No. WhatsApp', prefixIcon: Icon(Icons.phone)),
              validator: (v) => validWa(v ?? '') ? null : 'Format: 08xxxxxxxxxx',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: pw,
              obscureText: hide,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)),
              ),
              validator: (v) => (v == null || v.length < 6) ? 'Minimal 6 karakter' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: pw2,
              obscureText: hide,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Ulangi password', prefixIcon: Icon(Icons.lock_outline)),
              validator: (v) => v == pw.text ? null : 'Password tidak sama',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: kode,
              obscureText: true,
              autocorrect: false,
              onFieldSubmitted: (_) => _daftar(),
              decoration: const InputDecoration(labelText: 'Kode admin', prefixIcon: Icon(Icons.vpn_key), helperText: 'Kode rahasia dari pemilik kafe'),
              validator: (v) => (v ?? '').trim().toUpperCase() == adminKode ? null : 'Kode admin salah',
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: busy ? null : _daftar,
              icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.how_to_reg),
              label: Text(busy ? 'Mendaftarkan...' : 'Daftar & Masuk'),
            ),
          ]),
        ),
      );
}
