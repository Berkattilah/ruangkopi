// Meja: denah ketersediaan per tanggal & jam + kelola meja (tambah, ubah, nonaktifkan, hapus, foto)
import 'package:flutter/material.dart';
import 'db.dart';
import 'main.dart';
import 'reservasi.dart';
import 'ui.dart';
import 'widgets.dart';

class MejaTab extends StatefulWidget {
  const MejaTab({super.key});
  @override
  State<MejaTab> createState() => _MT();
}

class _MT extends State<MejaTab> {
  DateTime tgl = DateTime.now();
  String jam = '12:00';
  late Future<List<dynamic>> f = _load();
  Future<List<dynamic>> _load() async => [await DB.meja(), await DB.bookedSet(ymd(tgl), jam)];
  void reload() => setState(() => f = _load());

  @override
  Widget build(BuildContext c) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 104), children: [
      Row(children: [
        Expanded(child: Text('Denah & Meja', style: serif(30, c: gold))),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.add),
          label: const Text('Meja'),
          onPressed: () async {
            Snd.play('click');
            if (await mejaForm(c)) reload();
          },
        ),
      ]),
      const Text('Pilih tanggal & jam. Ketuk meja kosong untuk mencatat reservasi, meja terisi untuk melihat pemesannya.'),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        icon: const Icon(Icons.calendar_month),
        label: Text(idn(ymd(tgl))),
        onPressed: () async {
          Snd.play('click');
          final d = await showDatePicker(context: c, initialDate: tgl, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
          if (d != null) {
            tgl = d;
            reload();
          }
        },
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (final s in slots)
          ChoiceChip(label: Text(s), selected: jam == s, selectedColor: gold, labelStyle: TextStyle(color: jam == s ? maroon : cream),
              onSelected: (_) {
                Snd.play('click');
                jam = s;
                reload();
              })
      ]),
      const SizedBox(height: 8),
      FutureBuilder<List<dynamic>>(
        future: f,
        builder: (_, s) {
          if (!s.hasData) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          final List<Map<String, dynamic>> ms = s.data![0];
          final Set<int> bk = s.data![1];
          return Column(key: ValueKey('$tgl$jam${ms.length}'), children: [
            for (var i = 0; i < ms.length; i++) Pop(i, _card(c, ms[i], bk.contains(ms[i]['id']))),
          ]);
        },
      ),
    ]);
  }

  Widget _card(BuildContext c, Map<String, dynamic> m, bool terisi) {
    final aktif = (m['aktif'] ?? 1) == 1;
    final free = aktif && !terisi;
    final label = !aktif ? 'Nonaktif' : (terisi ? 'Terisi' : 'Tersedia');
    final col = !aktif ? Colors.grey : (terisi ? const Color(0xFFD9667A) : const Color(0xFF6FBF8B));
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          if (!aktif) {
            Snd.play('error');
            toast(c, '${m['nama']} nonaktif. Aktifkan lewat tombol ubah (pensil).');
          } else if (free) {
            Snd.play('click');
            await Navigator.push(c, route(BookingScreen(meja: m, tanggal: ymd(tgl), jam: jam)));
            reload();
          } else {
            final r = await DB.aktifDi(m['id'], ymd(tgl), jam);
            if (r != null && c.mounted) {
              Snd.play('click');
              await Navigator.push(c, route(DetailScreen(id: r['id'])));
              reload();
            }
          }
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(children: [
            GestureDetector(
              onTap: () async {
                if (await pickFoto(c, m['id'])) reload();
              },
              child: Hero(tag: 'meja${m['id']}', child: Stack(alignment: Alignment.bottomRight, children: [Opacity(opacity: free ? 1 : .5, child: MejaImg(m)), const Icon(Icons.photo_camera, size: 18, color: gold)])),
            ),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m['nama'], style: serif(22, c: cream)),
              Text('${m['area']} • ${m['kapasitas']} orang'),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(20)),
                child: Text(label, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 12)),
              ),
            ])),
            IconButton(
              tooltip: 'Ubah meja',
              icon: const Icon(Icons.edit, color: gold),
              onPressed: () async {
                Snd.play('click');
                if (await mejaForm(c, m)) reload();
              },
            ),
          ]),
        ),
      ),
    );
  }
}

// Form tambah / ubah meja. Mengembalikan true bila ada perubahan
Future<bool> mejaForm(BuildContext c, [Map<String, dynamic>? m]) async {
  final k = GlobalKey<FormState>();
  final nama = TextEditingController(text: m?['nama'] ?? 'Meja ${(await DB.meja()).length + 1}');
  final kap = TextEditingController(text: '${m?['kapasitas'] ?? 4}');
  var area = '${m?['area'] ?? 'Indoor'}';
  var aktif = (m?['aktif'] ?? 1) == 1;
  if (!c.mounted) return false;
  final hasil = await showDialog<bool>(
    context: c,
    builder: (dlg) => StatefulBuilder(
      builder: (_, setS) => AlertDialog(
        backgroundColor: maroonL,
        title: Text(m == null ? 'Tambah Meja' : 'Ubah ${m['nama']}'),
        content: Form(
          key: k,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextFormField(controller: nama, decoration: const InputDecoration(labelText: 'Nama meja'), validator: (v) => (v == null || v.trim().length < 3) ? 'Minimal 3 karakter' : null),
              const SizedBox(height: 10),
              TextFormField(
                controller: kap,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Kapasitas (orang)'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return (n == null || n < 1 || n > 20) ? 'Isi 1 - 20' : null;
                },
              ),
              const SizedBox(height: 12),
              const Text('Area'),
              Wrap(spacing: 8, children: [
                for (final a in ['Indoor', 'Outdoor', 'VIP'])
                  ChoiceChip(label: Text(a), selected: area == a, selectedColor: gold, labelStyle: TextStyle(color: area == a ? maroon : cream), onSelected: (_) => setS(() => area = a)),
              ]),
              if (m != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Meja aktif'),
                  subtitle: const Text('Nonaktif = tidak bisa dipesan'),
                  value: aktif,
                  activeColor: gold,
                  onChanged: (v) => setS(() => aktif = v),
                ),
            ]),
          ),
        ),
        actions: [
          if (m != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD9667A)),
              onPressed: () async {
                if (!await konfirmasi(dlg, 'Hapus ${m['nama']}?', 'Meja dihapus permanen (hanya bisa jika belum punya riwayat reservasi).', ya: 'Hapus')) return;
                try {
                  await DB.mejaHapus(m['id']);
                  Snd.play('error');
                  if (dlg.mounted) Navigator.pop(dlg, true);
                } catch (e) {
                  Snd.play('error');
                  if (dlg.mounted) toast(dlg, '$e');
                }
              },
              child: const Text('Hapus'),
            ),
          TextButton(onPressed: () => Navigator.pop(dlg, false), child: const Text('Batal')),
          TextButton(
            onPressed: () async {
              if (!k.currentState!.validate()) return;
              await DB.mejaSimpan(m?['id'], {'nama': nama.text.trim(), 'kapasitas': int.parse(kap.text), 'area': area, if (m != null) 'aktif': aktif ? 1 : 0});
              Snd.play('success');
              if (dlg.mounted) Navigator.pop(dlg, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
  nama.dispose();
  kap.dispose();
  return hasil == true;
}
