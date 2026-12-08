import 'package:flutter/material.dart';
import 'package:its19/theme/seyir_tokens.dart';

/// İkon ve sayaçtan oluşan küçük renkli rozet.
///
/// Kaydedilen haykır kartındaki beğeni, kına, yorum ve paylaşım sayaçları.
class AppStatBadge extends StatelessWidget {
  const AppStatBadge({
    super.key,
    required this.icon,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
              fontSize: SeyirTokens.typeBody,
            ),
          ),
        ],
      ),
    );
  }
}
