Set<int> parsePdfPageSelection(String input, int pageCount) {
  if (pageCount < 1) {
    throw ArgumentError.value(pageCount, 'pageCount');
  }
  if (input.trim().isEmpty) return {};

  final pages = <int>{};
  for (final part in input.split(',')) {
    final match = RegExp(r'^(\d+)\s*(?:-\s*(\d+))?$').firstMatch(part.trim());
    if (match == null) {
      throw const FormatException('Invalid page selection');
    }

    final start = int.parse(match[1]!);
    final end = int.parse(match[2] ?? match[1]!);
    if (start < 1 || end < start || end > pageCount) {
      throw const FormatException('Page selection is outside the document');
    }
    for (var page = start; page <= end; page++) {
      pages.add(page - 1);
    }
  }
  return pages;
}
