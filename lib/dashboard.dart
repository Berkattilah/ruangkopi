// Beranda admin: ringkasan hari ini, antrean konfirmasi, jadwal
import 'package:flutter/material.dart';
import 'db.dart';
import 'loyalty.dart';
import 'main.dart';
import 'reservasi.dart';
import 'ui.dart';

class DashboardTab extends StatefulWidget {
  final ValueChanged<int> onGoto; // 1 = Reservasi, 2 = Meja, 3 = Poin
  const DashboardTab({super.key, required this.onGoto});
  @override
  State<DashboardTab> createState() => _DT();
}

class _DT extends State<DashboardTab> {
  late Future<List<dynamic>> f = _load();
  Future<List<dynamic>> _load() async {
    final t = ymd(DateTime.now());
    return [await DB.adminById(adminId), await DB.stats(t), await DB.menunggu(t), await DB.jadwal(t)];
  }

  void reload() => setState(() => f = _load());

  Future<void> _ubah(Map<String, dynamic> r, String s) async {
    try {
      final bonus = await DB.setStatus(r['id'], s);
      Snd.play(s == 'Dibatalkan' ? 'error' : 'success');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Reservasi #${r['id']} → $s${bonus > 0 ? ' (+$bonus poin)' : ''}'),
        action: SnackBarAction(label: 'Kabari WA', onPressed: () => kabariWa(context, r, s)),
      ));
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    reload();
  }

  Future<void> _buka(Map<String, dynamic> r) async {
    Snd.play('click');
    await Navigator.push(context, route(DetailScreen(id: r['id'])));
    reload();
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<List<dynamic>>(
        future: f,
        builder: (_, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final Map<String, dynamic>? a = s.data![0];
          final Map<String, int> st = s.data![1];
          final List<Map<String, dynamic>> mn = s.data![2];
          final List<Map<String, dynamic>> jd = s.data![3];
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: [
              Text('Halo, ${a?['nama'] ?? 'Admin'} ☕', style: serif(30, c: gold)),
              Text('Hari ini • ${idn(ymd(DateTime.now()))}'),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: StatCard(icon: Icons.today, label: 'Reservasi hari ini', value: '${st['hariIni']}', onTap: () => widget.onGoto(1))),
                const SizedBox(width: 10),
                Expanded(child: StatCard(icon: Icons.hourglass_top, label: 'Perlu konfirmasi', value: '${st['menunggu']}', color: stCol['Menunggu']!, onTap: () => widget.onGoto(1))),
              ]),
              Row(children: [
                Expanded(child: StatCard(icon: Icons.table_restaurant, label: 'Meja aktif', value: '${st['mejaAktif']}', onTap: () => widget.onGoto(2))),
                const SizedBox(width: 10),
                Expanded(child: StatCard(icon: Icons.stars, label: 'Poin beredar', value: '${st['poin']}', color: emerald, onTap: () => widget.onGoto(3))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: FilledButton.icon(onPressed: () => widget.onGoto(2), icon: const Icon(Icons.add), label: const Text('Reservasi baru'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton.icon(onPressed: () => widget.onGoto(3), icon: const Icon(Icons.add_shopping_cart), label: const Text('Catat pembelian'))),
              ]),
              SecTitle('Perlu konfirmasi (${mn.length})'),
              if (mn.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('Tidak ada reservasi menunggu 🎉'))),
              for (var i = 0; i < mn.length; i++)
                Pop(i, Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                    title: Text('${mn[i]['meja']} • ${mn[i]['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${idn(mn[i]['tanggal'])} • ${mn[i]['jam']} • ${mn[i]['tamu']} tamu'),
                    onTap: () => _buka(mn[i]),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: 'Konfirmasi', icon: const Icon(Icons.check_circle, color: Color(0xFF6FBF8B)), onPressed: () => _ubah(mn[i], 'Dikonfirmasi')),
                      IconButton(
                        tooltip: 'Tolak',
                        icon: const Icon(Icons.cancel, color: Color(0xFFD9667A)),
                        onPressed: () async {
                          if (await konfirmasi(c, 'Tolak reservasi?', 'Reservasi #${mn[i]['id']} atas nama ${mn[i]['nama']} akan dibatalkan.', ya: 'Tolak')) _ubah(mn[i], 'Dibatalkan');
                        },
                      ),
                    ]),
                  ),
                )),
              const SecTitle('Jadwal hari ini'),
              if (jd.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('Belum ada jadwal hari ini'))),
              for (var i = 0; i < jd.length; i++)
                Pop(i, Card(
                  child: ListTile(
                    leading: Text(jd[i]['jam'], style: serif(26, c: gold)),
                    title: Text('${jd[i]['meja']} • ${jd[i]['nama']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${jd[i]['tamu']} tamu'),
                    trailing: statusChip(jd[i]['status']),
                    onTap: () => _buka(jd[i]),
                  ),
                )),
            ]),
          );
        },
      );
}
