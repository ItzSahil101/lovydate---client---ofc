class WorldLanguageFilter {
  static const Set<String> _blocked = {
    'fuck',
    'fucking',
    'fucker',
    'motherfucker',
    'shit',
    'bullshit',
    'bitch',
    'bastard',
    'asshole',
    'dickhead',
    'dick',
    'cunt',
    'whore',
    'slut',
    'piss',
    'idiot',
    'moron',
    'loser',
    'retard',
    'killyourself',
    'goawayanddie',
    'sex',
    'muji',
    'mugi',
    'machikney',
    'machikne',
    'mug',
    'lado',
    'puti',
    'pussy',
    'randi',
    'radi',
  };

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('0', 'o')
        .replaceAll('1', 'i')
        .replaceAll('3', 'e')
        .replaceAll('4', 'a')
        .replaceAll('5', 's')
        .replaceAll('7', 't')
        .replaceAll('8', 'b')
        .replaceAll('@', 'a')
        .replaceAll(r'$', 's')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  static bool containsBlockedLanguage(String message) {
    final words = message
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .map(_normalize)
        .where((word) => word.isNotEmpty)
        .toList();

    for (var i = 0; i < words.length; i++) {
      var combined = '';
      for (var j = i; j < words.length && j < i + 5; j++) {
        combined += words[j];
        if (_blocked.contains(combined)) return true;
      }
    }
    return false;
  }
}
