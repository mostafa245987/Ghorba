import 'package:flutter/material.dart';
import '../styles/global.dart';

/// Interactive 5-star rating selector for the Invoice & Rating screen.
class RatingStars extends StatelessWidget {
  final int rating;
  final ValueChanged<int> onChanged;

  const RatingStars({
    super.key,
    required this.rating,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final starNumber = index + 1;
        final isSelected = starNumber <= rating;
        return IconButton(
          onPressed: () => onChanged(starNumber),
          icon: Icon(
            isSelected ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 36,
            color: isSelected ? AppColors.gold : AppColors.border,
          ),
        );
      }),
    );
  }
}
