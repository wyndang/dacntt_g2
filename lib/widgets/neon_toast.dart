import 'package:flutter/material.dart';

// Đã thêm Future<void> và async
Future<void> showNeonToast(BuildContext context, String message, {bool isSuccess = true}) async {
  await showDialog(
    context: context,
    barrierColor: Colors.black54,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) { // Đổi tên thành dialogContext

      // Tự động đóng sau 1.5 giây
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (dialogContext.mounted) {
          Navigator.of(dialogContext).pop();
        }
      });

      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF151515),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSuccess ? const Color(0xFF00E676) : const Color(0xFFFF007F),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isSuccess ? const Color(0xFF00E676) : const Color(0xFFFF007F)).withOpacity(0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSuccess ? Icons.check_circle_outline : Icons.error_outline,
                  color: isSuccess ? const Color(0xFF00E676) : const Color(0xFFFF007F),
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}