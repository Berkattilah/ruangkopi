// Poin loyalitas PER PELANGGAN: saldo, level, catat pembelian, tukar reward (voucher), koreksi
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'db.dart';
import 'main.dart';
import 'reservasi.dart';
import 'ui.dart';

const rewards = [
  ('Diskon 10%', 100, Icons.percent),
  ('Gratis 1 Kopi', 150, Icons.coffee),
  ('Gratis Dessert', 200, Icons.cake),
  ('Diskon 25%', 400, Icons.local_offer),
];

// Level berdasarkan total poin yang pernah diperoleh (menukar reward tidak menurunkan level)
({String nama, int dari, int? ke}) tierOf(int earn) => earn >= 1500
    ? (nama: 'Platinum', dari: 1500, ke: null)
    : earn >= 500
        ? (nama: 'Gold', dari: 500, ke: 1500)
        : (nama: 'Silver', dari: 0, ke: 500);

Color tierColor(String t) => t == 'Platinum' ? const Color(0xFF9FB4D9) : (t == 'Gold' ? gold : const Color(0xFFB8B8B8));

int _angka(String s) => int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0;

// ---- Dialog catat pembelian. Jika pelanggan null: admin isi nama & WA (pelanggan baru dibuat otomatis) ----
Future<bool> catatPembelian(BuildContext c, [Map<String, dynamic>? pel]) async {
  final k = GlobalKey<FormState>();
  final nama = TextEditingController(text: pel?['nama'] ?? '');
  final telp = TextEditingController(text: pel == null ? '' : telpLokal('${pel['telp']}'));
  final item = TextEditingController(), tot = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (dlg) => StatefulBuilder(
      builder: (_, setS) {
        final poin = _angka(tot.text) ~/ rpPerPoin;
        return AlertDialog(
          backgroundColor: maroon,
          title: const Text('Catat Pembelian'),
          content: Form(
            key: k,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (pel == null) ...[
                  TextFormField(
                    controller: telp,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'No. WhatsApp pelanggan',
                      suffixIcon: IconButton(
                        tooltip: 'Pilih pelanggan terdaftar',
                        icon: const Icon(Icons.contacts, color: gold),
                        onPressed: () async {
                          final p = await pilihPelanggan(dlg);
                          if (p != null) setS(() {
                            nama.text = '${p['nama']}';
                            telp.text = telpLokal('${p['telp']}');
                          });
                        },
                      ),
                    ),
                    validator: (v) => validWa(v ?? '') ? null : 'Format: 08xxxxxxxxxx',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(controller: nama, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nama pelanggan'), validator: (v) => (v == null || v.trim().length < 3) ? 'Minimal 3 karakter' : null),
                ] else
                  Align(alignment: Alignment.centerLeft, child: Text('${pel['nama']} • ${telpTampil('${pel['telp']}')}', style: const TextStyle(color: gold))),
                const SizedBox(height: 10),
                TextFormField(controller: item, decoration: const InputDecoration(labelText: 'Menu / item'), validator: (v) => (v == null || v.trim().length < 3) ? 'Minimal 3 karakter' : null),
                const SizedBox(height: 10),
                TextFormField(
                  controller: tot,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setS(() {}),
                  decoration: const InputDecoration(labelText: 'Total (Rp)'),
                  validator: (v) => _angka(v ?? '') < rpPerPoin ? 'Minimal ${rp(rpPerPoin)}' : null,
                ),
                const SizedBox(height: 8),
                Text('Pelanggan mendapat +$poin poin', style: const TextStyle(color: gold)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dlg, false), child: const Text('Batal')),
            TextButton(
              onPressed: () async {
                if (!k.currentState!.validate()) return;
                try {
                  final pid = pel?['id'] as int? ?? await DB.pelangganUpsert(nama.text, telp.text);
                  final p = await DB.beli(pid, item.text.trim(), _angka(tot.text));
                  Snd.play('success');
                  if (dlg.mounted) {
                    toast(dlg, '+$p poin dicatat 🎉');
                    Navigator.pop(dlg, true);
                  }
                } catch (e) {
                  Snd.play('error');
                  if (dlg.mounted) toast(dlg, '$e');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    ),
  );
  for (final t in [nama, telp, item, tot]) {
    t.dispose();
  }
  return ok == true;
}

// ---- Tab Poin: daftar pelanggan ----
class PoinTab extends StatefulWidget {
  const PoinTab({super.key});
  @override
  State<PoinTab> createState() => _PT();
}

class _PT extends State<PoinTab> {
  String q = '';
  late Future<List<dynamic>> f = _l();
  Future<List<dynamic>> _l() async => [await DB.ringkasPoin(), await DB.pelanggan(q)];
  void reload() => setState(() => f = _l());

  @override
  Widget build(BuildContext c) => FutureBuilder<List<dynamic>>(
        future: f,
        builder: (_, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final Map<String, int> rg = s.data![0];
          final List<Map<String, dynamic>> l = s.data![1];
          return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 104), children: [
            Text('Poin Pelanggan', style: serif(30, c: gold)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: StatCard(icon: Icons.people, label: 'Pelanggan', value: '${rg['pelanggan']}')),
              const SizedBox(width: 10),
              Expanded(child: StatCard(icon: Icons.stars, label: 'Poin beredar', value: '${rg['beredar']}', color: emerald)),
              const SizedBox(width: 10),
              Expanded(child: StatCard(icon: Icons.local_activity, label: 'Voucher aktif', value: '${rg['voucher']}', color: stCol['Menunggu']!)),
            ]),
            const SizedBox(height: 4),
            Text('${rp(rpPerPoin)} = 1 poin  •  Reservasi selesai = +$poinBonus poin (sekali per reservasi)', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: emerald, foregroundColor: cream),
              onPressed: () async {
                Snd.play('click');
                if (await catatPembelian(c)) reload();
              },
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Catat Pembelian'),
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(hintText: 'Cari nama / no. WA pelanggan', prefixIcon: Icon(Icons.search)),
              onChanged: (v) {
                q = v;
                reload();
              },
            ),
            const SizedBox(height: 8),
            if (l.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Belum ada pelanggan. Pelanggan otomatis tercatat saat ada reservasi atau pembelian.', textAlign: TextAlign.center))),
            for (var i = 0; i < l.length; i++)
              Pop(i, Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  leading: CircleAvatar(backgroundColor: tierColor(tierOf(l[i]['seumur']).nama).withValues(alpha: .25), child: Icon(Icons.person, color: tierColor(tierOf(l[i]['seumur']).nama))),
                  title: Text('${l[i]['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${l[i]['telp'] == 'lama' ? 'Data transaksi lama' : telpTampil('${l[i]['telp']}')} • ${tierOf(l[i]['seumur']).nama}'),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${l[i]['saldo']}', style: serif(28, c: gold)),
                    const Text('poin', style: TextStyle(fontSize: 11)),
                  ]),
                  onTap: () async {
                    Snd.play('click');
                    await Navigator.push(c, route(PelangganScreen(id: l[i]['id'])));
                    reload();
                  },
                ),
              )),
          ]);
        },
      );
}

// ---- Detail pelanggan: saldo, level, aksi, voucher, riwayat ----
class PelangganScreen extends StatefulWidget {
  final int id;
  const PelangganScreen({super.key, required this.id});
  @override
  State<PelangganScreen> createState() => _PLS();
}

class _PLS extends State<PelangganScreen> {
  late Future<List<dynamic>> f = _l();
  Future<List<dynamic>> _l() async => [await DB.pelangganById(widget.id), await DB.saldo(widget.id), await DB.trx(widget.id), await DB.vouchers(widget.id)];
  void reload() => setState(() => f = _l());

  Future<void> _tukar((String, int, IconData) r) async {
    if (!await konfirmasi(context, 'Tukar ${r.$1}?', 'Poin pelanggan dikurangi ${r.$2} dan voucher dibuat.', ya: 'Tukar')) return;
    try {
      final kode = await DB.tukar(widget.id, r.$1, r.$2);
      Snd.play('success');
      reload();
      if (mounted) {
        showDialog(
          context: context,
          builder: (d) => AlertDialog(
            backgroundColor: maroonL,
            title: const Text('Voucher Dibuat 🎁'),
            content: Text('${r.$1}\nKode: $kode\n\nTunjukkan kode ini di kasir saat dipakai.', style: const TextStyle(fontSize: 16)),
            actions: [
              TextButton(onPressed: () => Clipboard.setData(ClipboardData(text: kode)).then((_) => Navigator.pop(d)), child: const Text('Salin kode')),
              TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK')),
            ],
          ),
        );
      }
    } catch (e) {
      Snd.play('error');
      if (mounted) toast(context, '$e');
      reload();
    }
  }

  Future<void> _koreksi() async {
    final k = GlobalKey<FormState>();
    final jml = TextEditingController(), alasan = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dlg) => AlertDialog(
        backgroundColor: maroon,
        title: const Text('Koreksi Poin'),
        content: Form(
          key: k,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: jml,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(labelText: 'Jumlah poin (+ tambah / - kurangi)', hintText: 'contoh: 20 atau -20'),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim().replaceFirst('+', ''));
                return (n == null || n == 0) ? 'Isi angka selain 0' : null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(controller: alasan, decoration: const InputDecoration(labelText: 'Alasan'), validator: (v) => (v == null || v.trim().length < 3) ? 'Minimal 3 karakter' : null),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dlg, false), child: const Text('Batal')),
          TextButton(
            onPressed: () async {
              if (!k.currentState!.validate()) return;
              try {
                await DB.koreksi(widget.id, int.parse(jml.text.trim().replaceFirst('+', '')), alasan.text.trim());
                Snd.play('success');
                if (dlg.mounted) Navigator.pop(dlg, true);
              } catch (e) {
                Snd.play('error');
                if (dlg.mounted) toast(dlg, '$e');
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    jml.dispose();
    alasan.dispose();
    if (ok == true) reload();
  }

  Future<void> _voucher(Map<String, dynamic> v, bool pakai) async {
    final y = pakai
        ? await konfirmasi(context, 'Tandai terpakai?', 'Voucher ${v['kode']} (${v['reward']}) dipakai di kasir.', ya: 'Terpakai')
        : await konfirmasi(context, 'Batalkan voucher?', 'Voucher ${v['kode']} dibatalkan dan ${v['poin']} poin dikembalikan ke pelanggan.', ya: 'Batalkan');
    if (!y) return;
    try {
      pakai ? await DB.voucherPakai(v['id']) : await DB.voucherBatal(v['id']);
      Snd.play('success');
    } catch (e) {
      Snd.play('error');
      if (mounted) toast(context, '$e');
    }
    reload();
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<List<dynamic>>(
        future: f,
        builder: (_, snap) {
          if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
          final Map<String, dynamic>? p = snap.data![0];
          if (p == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Pelanggan tidak ditemukan')));
          final Map<String, int> sd = snap.data![1];
          final List<Map<String, dynamic>> tr = snap.data![2], vs = snap.data![3];
          final saldo = sd['s']!, earn = sd['e']!;
          final t = tierOf(earn);
          final prog = t.ke == null ? 1.0 : ((earn - t.dari) / (t.ke! - t.dari)).clamp(0.0, 1.0).toDouble();
          final legacy = p['telp'] == 'lama';
          return Scaffold(
            appBar: AppBar(title: Text('${p['nama']}')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Pop(0, Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(colors: [Color(0xFFE6C98F), Color(0xFF9C7A45)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('POIN PELANGGAN', style: TextStyle(color: maroon, letterSpacing: 3, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Chip(label: Text(t.nama, style: const TextStyle(color: cream)), backgroundColor: emerald, side: BorderSide.none),
                  ]),
                  TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: saldo.toDouble()), duration: const Duration(milliseconds: 900), curve: Curves.easeOut,
                      builder: (_, v, __) => Text('${v.round()}', style: const TextStyle(fontSize: 56, color: maroon, fontWeight: FontWeight.w300))),
                  TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: prog), duration: const Duration(milliseconds: 900),
                      builder: (_, v, __) => LinearProgressIndicator(value: v, color: emerald, backgroundColor: Colors.black12, minHeight: 8, borderRadius: BorderRadius.circular(8))),
                  const SizedBox(height: 6),
                  Text(t.ke == null ? 'Level tertinggi 👑' : '${t.ke! - earn} poin lagi ke level berikutnya', style: const TextStyle(color: maroon)),
                  Text('Total diperoleh: $earn poin${legacy ? '' : ' • ${telpTampil('${p['telp']}')}'}', style: const TextStyle(color: maroon, fontSize: 12)),
                ]),
              )),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                if (!legacy)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: emerald, foregroundColor: cream),
                    onPressed: () async {
                      Snd.play('click');
                      if (await catatPembelian(c, p)) reload();
                    },
                    icon: const Icon(Icons.add_shopping_cart), label: const Text('Catat Pembelian'),
                  ),
                FilledButton.tonalIcon(onPressed: _koreksi, icon: const Icon(Icons.tune), label: const Text('Koreksi Poin')),
                if (!legacy)
                  FilledButton.tonalIcon(
                    onPressed: () => open(c, 'https://wa.me/${waNum('${p['telp']}')}?text=${Uri.encodeComponent('Halo ${p['nama']}, saldo poin RuangKopi kamu saat ini $saldo poin (level ${t.nama}) ☕')}'),
                    icon: const Icon(Icons.chat), label: const Text('Kabari saldo'),
                  ),
              ]),
              SecTitle('Tukar Reward'),
              for (var i = 0; i < rewards.length; i++)
                Pop(i + 1, Card(child: ListTile(
                  leading: Icon(rewards[i].$3, color: gold, size: 30),
                  title: Text(rewards[i].$1),
                  subtitle: Text('${rewards[i].$2} poin'),
                  trailing: FilledButton.tonal(onPressed: saldo >= rewards[i].$2 ? () => _tukar(rewards[i]) : null, child: const Text('Tukar')),
                ))),
              SecTitle('Voucher (${vs.where((v) => v['status'] == 'Aktif').length} aktif)'),
              if (vs.isEmpty) const Padding(padding: EdgeInsets.all(14), child: Center(child: Text('Belum ada voucher'))),
              for (final v in vs)
                Card(child: ListTile(
                  leading: Icon(Icons.local_activity, color: v['status'] == 'Aktif' ? gold : Colors.grey),
                  title: Text('${v['reward']} • ${v['kode']}', style: TextStyle(fontWeight: FontWeight.w600, decoration: v['status'] == 'Aktif' ? null : TextDecoration.lineThrough)),
                  subtitle: Text('${v['status']} • ${idn(v['tanggal'])}${v['tgl_pakai'] != null ? ' • dipakai ${idn(v['tgl_pakai'])}' : ''}'),
                  trailing: v['status'] == 'Aktif'
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(tooltip: 'Tandai terpakai', icon: const Icon(Icons.task_alt, color: Color(0xFF6FBF8B)), onPressed: () => _voucher(v, true)),
                          IconButton(tooltip: 'Batalkan & kembalikan poin', icon: const Icon(Icons.undo, color: Color(0xFFD9667A)), onPressed: () => _voucher(v, false)),
                        ])
                      : null,
                )),
              SecTitle('Riwayat Poin'),
              if (tr.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('Belum ada transaksi'))),
              for (var i = 0; i < tr.length; i++)
                Card(child: ListTile(
                  leading: Icon(tr[i]['poin'] > 0 ? Icons.arrow_circle_up : Icons.arrow_circle_down, color: tr[i]['poin'] > 0 ? const Color(0xFF6FBF8B) : const Color(0xFFD9667A)),
                  title: Text('${tr[i]['ket']}'),
                  subtitle: Text('${idn(tr[i]['tanggal'])}${tr[i]['total'] > 0 ? ' • ${rp(tr[i]['total'])}' : ''}'),
                  trailing: Text('${tr[i]['poin'] > 0 ? '+' : ''}${tr[i]['poin']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                )),
              const SizedBox(height: 24),
            ]),
          );
        },
      );
}
