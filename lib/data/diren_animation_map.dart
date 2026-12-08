/// Diren metnini konuya göre bir Noto animasyonuna bağlar.
///
/// İlk uyan kural kazanır. Hiçbiri uymazsa barış işareti kullanılır.
class DirenMotion {
  final String asset;
  final String emoji;

  const DirenMotion({required this.asset, required this.emoji});
}

const String _peaceAsset = 'assets/diren/262e_fe0f.json';

class _DirenRule {
  final List<String> stems;
  final String asset;
  final String emoji;

  const _DirenRule(this.stems, this.asset, this.emoji);
}

const List<_DirenRule> _rules = [
  _DirenRule(['ateş', 'yak', 'alev'], 'assets/diren/1f525.json', '🔥'),
  _DirenRule(['serp', 'buz', 'su'], 'assets/diren/1f4a7.json', '💧'),
  _DirenRule(['yumruk', 'vur', 'kır'], 'assets/diren/270a.json', '✊'),
  _DirenRule(['kalp', 'öp', 'sev'], 'assets/diren/2764_fe0f.json', '❤️'),
  _DirenRule(['gül', 'neşe'], 'assets/diren/1f602.json', '😂'),
  _DirenRule(['halay', 'ritim', 'zil', 'dans'], 'assets/diren/1f941.json', '🥁'),
  _DirenRule(['simit', 'çay', 'yemek'], 'assets/diren/2615.json', '☕'),
  _DirenRule(['göz', 'bakış'], 'assets/diren/1f440.json', '👀'),
  _DirenRule(['fısılda', 'söyle', 'ses'], 'assets/diren/1f5e3_fe0f.json', '🗣️'),
  _DirenRule(
    ['yıldırım', 'şimşek', 'enerji', 'gök'],
    'assets/diren/26a1.json',
    '⚡',
  ),
  _DirenRule(['ağırlık', 'güç'], 'assets/diren/1f4aa.json', '💪'),
  _DirenRule(
    ['çarp', 'devir', 'fırlat', 'patla'],
    'assets/diren/1f4a5.json',
    '💥',
  ),
  _DirenRule(['demir', 'zincir', 'taş'], 'assets/diren/1faa8.json', '🪨'),
  _DirenRule(['hayal', 'yıldız', 'ruh'], 'assets/diren/2728.json', '✨'),
  _DirenRule(['köpek', 'kedi'], 'assets/diren/1f431.json', '🐱'),
];

/// İ → i, I → ı, sonra küçük harf. Türkçe kök eşlemesi için.
String normalizeDirenMatchText(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (char == 'İ') {
      buffer.write('i');
    } else if (char == 'I') {
      buffer.write('ı');
    } else {
      buffer.write(char.toLowerCase());
    }
  }
  return buffer.toString();
}

bool _isLetter(String text, int index) {
  if (index < 0 || index >= text.length) return false;
  final char = text[index];
  return RegExp(r'[a-zçğıöşü]').hasMatch(char);
}

/// Kök, bir kelimenin başında duruyorsa uyar. "ayak" içindeki "yak" uymaz.
bool _hasStem(String text, String stem) {
  var start = 0;
  while (start <= text.length - stem.length) {
    final index = text.indexOf(stem, start);
    if (index < 0) return false;
    if (index == 0 || !_isLetter(text, index - 1)) return true;
    start = index + 1;
  }
  return false;
}

DirenMotion direnAnimationFor(String text) {
  final normalized = normalizeDirenMatchText(text);
  for (final rule in _rules) {
    for (final stem in rule.stems) {
      if (_hasStem(normalized, stem)) {
        return DirenMotion(asset: rule.asset, emoji: rule.emoji);
      }
    }
  }
  return const DirenMotion(asset: _peaceAsset, emoji: '☮️');
}

String direnAnimationAsset(String text) => direnAnimationFor(text).asset;
