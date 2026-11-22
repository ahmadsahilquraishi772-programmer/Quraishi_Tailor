String normalizeNumber(String input) => input
    .trim()
    .replaceAll('٫', '.')
    .replaceAllMapped(RegExp('[۰-۹٠-٩]'), (match) {
      final code = match[0]!.codeUnitAt(0);
      return (code - (code >= 0x6f0 ? 0x6f0 : 0x660)).toString();
    });
