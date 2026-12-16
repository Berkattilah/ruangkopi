// Komponen UI kecil yang dipakai bersama
import 'package:flutter/material.dart';
import 'main.dart';

Widget statusChip(String s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: stCol[s] ?? Colors.grey, borderRadius: BorderRadius.circular(20)),
      child: Text(s, style: const TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.w600)),
    );

class SecTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SecTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Row(children: [Expanded(child: Text(text, style: serif(24, c: gold))), if (trailing != null) trailing!]),
      );
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  final VoidCallback? onTap;
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.color = gold, this.onTap});
  @override
  Widget build(BuildContext c) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 10),
              Text(value, style: serif(34, c: cream)),
              Text(label, style: TextStyle(color: cream.withValues(alpha: .75), fontSize: 12.5)),
            ]),
          ),
        ),
      );
}

// Dialog konfirmasi sederhana
Future<bool> konfirmasi(BuildContext c, String judul, String isi, {String ya = 'Ya'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: maroonL,
      title: Text(judul),
      content: Text(isi),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(ya)),
      ],
    ),
  );
  return r == true;
}
