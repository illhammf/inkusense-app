import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants/app_colors.dart';
import '../models/simbol_model.dart';

class SimbolCard extends StatelessWidget {
  final SimbolModel simbol;
  final VoidCallback onTap;

  const SimbolCard({
    super.key,
    required this.simbol,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (simbol.imageUrl != null && simbol.imageUrl!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: simbol.imageUrl!,
                  height: 56,
                  width: 56,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => const SizedBox(
                    height: 56,
                    width: 56,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  ),
                  errorWidget: (context, url, error) => Icon(
                    simbol.icon,
                    size: 56,
                    color: Colors.white,
                  ),
                ),
              )
            else
              Icon(
                simbol.icon,
                size: 56,
                color: Colors.white,
              ),
            const SizedBox(height: 12),
            Text(
              simbol.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
