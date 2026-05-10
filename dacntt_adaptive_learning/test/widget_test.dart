import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Import đúng package của dự án bạn
import 'package:dacntt_adaptive_learning/main.dart';

void main() {
  testWidgets('Kiểm tra hiển thị màn hình Login cơ bản', (WidgetTester tester) async {
    // 1. Build ứng dụng mới của chúng ta (EnglishNeonApp thay vì MyApp)
    await tester.pumpWidget(const EnglishNeonApp());

    // 2. Chờ một chút để các animation (nếu có) hoàn thành
    await tester.pumpAndSettle();

    // 3. Kiểm tra xem Tiêu đề của App có xuất hiện trên màn hình không
    expect(find.text('ADAPTIVE\nENGLISH AI'), findsOneWidget);

    // 4. Kiểm tra xem nút đăng nhập có xuất hiện không
    // (Lưu ý: Trong NeonButton, chúng ta đã dùng .toUpperCase() nên phải tìm chữ in hoa)
    expect(find.text('SIGN IN'), findsOneWidget);

    // 5. Kiểm tra xem các ô nhập liệu Email và Password có tồn tại không
    expect(find.byType(TextField), findsNWidgets(2));
  });
}