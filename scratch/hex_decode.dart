void main() {
  int t1 = 0x6A2FC8E8;
  int t2 = 0x6A2FAC14;
  int t3 = 0x6A2A61A0;
  
  DateTime d1 = DateTime.fromMillisecondsSinceEpoch(t1 * 1000, isUtc: true);
  DateTime d2 = DateTime.fromMillisecondsSinceEpoch(t2 * 1000, isUtc: true);
  DateTime d3 = DateTime.fromMillisecondsSinceEpoch(t3 * 1000, isUtc: true);
  
  print('6A 2F C8 E8 -> $t1 -> $d1');
  print('6A 2F AC 14 -> $t2 -> $d2');
  print('6A 2A 61 A0 -> $t3 -> $d3');
}
