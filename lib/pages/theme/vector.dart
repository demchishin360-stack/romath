import 'dart:ui';

/// Reads the path commands used by our own drawings: M L H V C Q Z and their
/// relative forms. Arcs are not supported.
Path parseVector(String source) {
  final tokens = RegExp(r'[a-zA-Z]|-?\d*\.?\d+')
      .allMatches(source)
      .map((match) => match[0]!)
      .toList();
  final path = Path();
  var index = 0, command = 'M';
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  double next() => double.parse(tokens[index++]);
  while (index < tokens.length) {
    if (RegExp('[a-zA-Z]').hasMatch(tokens[index])) command = tokens[index++];
    final relative = command == command.toLowerCase();
    final dx = relative ? x : 0.0, dy = relative ? y : 0.0;
    switch (command.toUpperCase()) {
      case 'M':
        x = next() + dx;
        y = next() + dy;
        path.moveTo(x, y);
        startX = x;
        startY = y;
        command = relative ? 'l' : 'L';
      case 'L':
        x = next() + dx;
        y = next() + dy;
        path.lineTo(x, y);
      case 'H':
        x = next() + dx;
        path.lineTo(x, y);
      case 'V':
        y = next() + dy;
        path.lineTo(x, y);
      case 'C':
        final a = next() + dx, b = next() + dy;
        final c = next() + dx, d = next() + dy;
        x = next() + dx;
        y = next() + dy;
        path.cubicTo(a, b, c, d, x, y);
      case 'Q':
        final a = next() + dx, b = next() + dy;
        x = next() + dx;
        y = next() + dy;
        path.quadraticBezierTo(a, b, x, y);
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Unsupported path command $command');
    }
  }
  return path;
}

/// Draws the cells of a text picture that hold one of [cells] as dots.
Path dotPicture(List<String> rows, String cells, double radius) {
  final path = Path();
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      if (!cells.contains(row[x])) continue;
      path.addOval(
        Rect.fromCircle(center: Offset(x + .5, y + .5), radius: radius),
      );
    }
  }
  return path;
}

/// The same cells as solid pixels, joined without seams.
Path pixelPicture(List<String> rows, String cells) {
  final path = Path();
  for (final (y, row) in rows.indexed) {
    for (var x = 0; x < row.length; x++) {
      if (cells.contains(row[x])) {
        path.addRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1.03, 1.03));
      }
    }
  }
  return path;
}
