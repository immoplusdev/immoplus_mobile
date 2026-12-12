import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

/// Pictogramme « nuit à l'hôtel », composé uniquement de glyphes Iconsax.
class HotelStayIcon extends StatelessWidget {
  const HotelStayIcon({
    super.key,
    this.size = 22,
    required this.color,
    this.backgroundColor,
  });

  final double size;
  final Color color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(Iconsax.building_4, size: size, color: color),
            Positioned(
              right: -size * 0.1,
              top: -size * 0.1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: backgroundColor ??
                      Theme.of(context).scaffoldBackgroundColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(Iconsax.moon, size: size * 0.43, color: color),
              ),
            ),
          ],
        ),
      );
}
