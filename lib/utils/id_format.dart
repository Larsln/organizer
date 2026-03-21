/// Converts a numeric ID to a base-36 alphanumeric display code.
///
/// Examples: 1→1, 9→9, 10→A, 35→Z, 36→10, 100→2S
String toAlphaCode(int number) {
  if (number <= 0) return '0';
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  final buffer = StringBuffer();
  var n = number;
  while (n > 0) {
    buffer.write(chars[n % 36]);
    n ~/= 36;
  }
  return buffer.toString().split('').reversed.join();
}

/// Parses a base-36 alphanumeric code back to an integer.
///
/// Returns null if the input is not a valid base-36 string.
/// Examples: 1→1, A→10, Z→35, 10→36, 2S→100
int? fromAlphaCode(String code) {
  if (code.isEmpty) return null;
  final upper = code.toUpperCase();
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  var result = 0;
  for (var i = 0; i < upper.length; i++) {
    final index = chars.indexOf(upper[i]);
    if (index < 0) return null;
    result = result * 36 + index;
  }
  return result > 0 ? result : null;
}

/// Converts a string container number to alphanumeric display code.
/// If already non-numeric (manual entry), returns as-is uppercased.
String containerAlphaCode(String containerNumber) {
  final n = int.tryParse(containerNumber);
  if (n != null) return toAlphaCode(n);
  return containerNumber.toUpperCase();
}
