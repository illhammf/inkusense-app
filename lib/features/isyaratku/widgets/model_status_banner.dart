import 'package:flutter/material.dart';

import '../providers/isyaratku_provider.dart';

/// Memberi tahu pengguna bila model isyarat belum siap, supaya huruf "-"
/// tidak disangka sebagai hasil deteksi.
class ModelStatusBanner extends StatelessWidget {
  final ModelStatus status;
  final String modeName;
  final String? message;
  final VoidCallback? onRetry;

  const ModelStatusBanner({
    super.key,
    required this.status,
    required this.modeName,
    this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case ModelStatus.ready:
        return const SizedBox.shrink();
      case ModelStatus.loading:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                'Memuat model $modeName…',
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
            ],
          ),
        );
      case ModelStatus.failed:
        return Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message ?? 'Model $modeName gagal dimuat.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.red.shade900,
                      ),
                    ),
                  ),
                ],
              ),
              if (onRetry != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: onRetry,
                    child: const Text('Coba lagi'),
                  ),
                ),
            ],
          ),
        );
    }
  }
}
