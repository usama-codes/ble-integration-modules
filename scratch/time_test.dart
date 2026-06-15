void main() {
  var timestamp = 1781157436;
  print('Timestamp 1781157436 UTC: ${DateTime.fromMillisecondsSinceEpoch(timestamp * 1000).toUtc()}');
  print('Timestamp 1781157436 Local: ${DateTime.fromMillisecondsSinceEpoch(timestamp * 1000).toLocal()}');
}
