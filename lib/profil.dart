// Profil admin: data akun, ubah password, pengaturan suara, info kafe, keluar
import 'package:flutter/material.dart';
import 'auth.dart';
import 'db.dart';
import 'main.dart';
import 'ui.dart';
import 'widgets.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _PFT();
}

class _PFT extends State<ProfileTab> {
  late Future<Map<String, dynamic>?> f = DB.adminById(adminId);
  final n = TextEditingController(), t = TextEditingController();
  bool _isi = false;

  @override
  void dispose() {
    n.dispose();
    t.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (n.text.trim().length < 3) {
      Snd.play('error');
      toast(context, 'Nama minimal 3 karakter');
      return;
    }
    if (!validWa(t.text)) {
      Snd.play('error');
      toast(context, 'Format nomor WA salah. Contoh: 081234567890');
      return;
    }
    await DB.updateAdmin(adminId, n.text, waNum(t.text));
    Snd.play('success');
    if (mounted) toast(context, 'Profil tersimpan');
  }

  Future<void> _ubahPw() async {
    final k = GlobalKey<FormState>();
    final lama = TextEditingController(), baru = TextEditingController(), ulang = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dlg) => AlertDialog(
        backgroundColor: maroonL,
        title: const Text('Ubah Password'),
        content: Form(
          key: k,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: lama, obscureText: true, decoration: const InputDecoration(labelText: 'Password lama'), validator: (v) => (v == null || v.isEmpty) ? 'Wajib diisi' : null),
            const SizedBox(height: 10),
            TextFormField(controller: baru, obscureText: true, decoration: const InputDecoration(labelText: 'Password baru'), validator: (v) => (v == null || v.length < 6) ? 'Minimal 6 karakter' : null),
            const SizedBox(height: 10),
            TextFormField(controller: ulang, obscureText: true, decoration: const InputDecoration(labelText: 'Ulangi password baru'), validator: (v) => v == baru.text ? null : 'Password tidak sama'),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dlg, false), child: const Text('Batal')),
          TextButton(
            onPressed: () async {
              if (!k.currentState!.validate()) return;
              final a = await DB.adminById(adminId);
              if (a == null || hashPw(lama.text, a['salt'] as String) != a['hash']) {
                Snd.play('error');
                if (dlg.mounted) toast(dlg, 'Password lama salah');
                return;
              }
              final salt = newSalt();
              await DB.setPw(adminId, salt, hashPw(baru.text, salt));
              if (dlg.mounted) Navigator.pop(dlg, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    lama.dispose();
    baru.dispose();
    ulang.dispose();
    if (ok == true) {
      Snd.play('success');
      if (mounted) toast(context, 'Password diperbarui');
    }
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<Map<String, dynamic>?>(
        future: f,
        builder: (_, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final a = s.data!;
          if (!_isi) {
            n.text = '${a['nama']}';
            t.text = telpLokal('${a['telp'] ?? ''}');
            _isi = true;
          }
          return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 108), children: [
            const Center(child: Logo(s: 100)),
            const SizedBox(height: 8),
            Center(child: Text('@${a['username']}', style: serif(24, c: gold))),
            Center(child: Text('Admin sejak ${idn('${a['dibuat'] ?? ymd(DateTime.now())}')}', style: TextStyle(color: cream.withValues(alpha: .7), fontSize: 12))),
            const SizedBox(height: 16),
            TextField(controller: n, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nama lengkap', prefixIcon: Icon(Icons.person))),
            const SizedBox(height: 12),
            TextField(controller: t, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. WhatsApp', prefixIcon: Icon(Icons.phone))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)), icon: const Icon(Icons.save), label: const Text('Simpan'), onPressed: _simpan)),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)), icon: const Icon(Icons.password), label: const Text('Ubah password'), onPressed: _ubahPw)),
            ]),
            SecTitle('Pengaturan'),
            SwitchListTile(title: const Text('Musik jazz'), value: Snd.music, activeColor: gold, onChanged: (v) async {
              await Snd.toggleMusic(v);
              setState(() {});
            }),
            SwitchListTile(title: const Text('Efek suara'), value: Snd.on, activeColor: gold, onChanged: (v) async {
              setState(() => Snd.on = v);
              await prefs.setBool('suara', v);
            }),
            SecTitle('Info Kafe'),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const Icon(Icons.location_on, color: gold, size: 20), const SizedBox(width: 10), Expanded(child: Text('$cafeLocationName\n$cafeAddress'))]),
              const SizedBox(height: 10),
              Row(children: [const Icon(Icons.phone, color: gold, size: 20), const SizedBox(width: 10), Text(telpTampil(cafeWa))]),
              const SizedBox(height: 12),
              Wrap(spacing: 10, children: [
                FilledButton.tonalIcon(icon: const Icon(Icons.map), label: const Text('Lihat lokasi'), onPressed: () => open(c, cafeMaps)),
                FilledButton.tonalIcon(icon: const Icon(Icons.directions), label: const Text('Rute'), onPressed: () => open(c, cafeRute)),
              ]),
            ]))),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFD9667A), minimumSize: const Size.fromHeight(50)),
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
              onPressed: () async {
                if (await konfirmasi(c, 'Keluar dari akun?', 'Kamu perlu login lagi untuk membuka panel admin.', ya: 'Keluar')) {
                  if (c.mounted) await keluar(c);
                }
              },
            ),
            const SizedBox(height: 28),
            const Center(child: Text('RuangKopi Admin v2.0 • Kelompok 8\nPemrograman Mobile – Poliban', textAlign: TextAlign.center)),
            const SizedBox(height: 12),
            const Center(child: Text('Berkatilah\nSyahrida\nM Rega Wiguna\nAmelia Putri', textAlign: TextAlign.center, style: TextStyle(color: cream, height: 1.5))),
          ]);
        },
      );
}
