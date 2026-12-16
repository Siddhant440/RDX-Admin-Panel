class CartOfferProgress {
  final bool isUnlocked;
  final String heading;
  final String subtitle;
  final double progress;

  const CartOfferProgress({
    required this.isUnlocked,
    required this.heading,
    required this.subtitle,
    required this.progress,
  });

  Map<String, Object> toMap() => {
        'available': true,
        'isUnlocked': isUnlocked,
        'heading': heading,
        'subtitle': subtitle,
        'progress': progress,
      };

  factory CartOfferProgress.fromMap(Map<dynamic, dynamic> data) {
    if (data['available'] != true) {
      throw const FormatException('No cart offer is available.');
    }

    final heading = data['heading'];
    final subtitle = data['subtitle'];
    final progress = data['progress'];
    if (heading is! String ||
        subtitle is! String ||
        progress is! num ||
        !progress.isFinite) {
      throw const FormatException(
        'The cart offer progress response is invalid.',
      );
    }

    return CartOfferProgress(
      isUnlocked: data['isUnlocked'] == true,
      heading: heading,
      subtitle: subtitle,
      progress: progress.toDouble().clamp(0.0, 1.0).toDouble(),
    );
  }
}
