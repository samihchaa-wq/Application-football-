import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/live_notice_snack_bar.dart';

void main() {
  test('un message du Live reste 10 s et se ferme d’une touche', () {
    final bar = liveNoticeSnackBar('Action non confirmée.');
    expect(bar.duration, const Duration(seconds: 10));
    expect(bar.showCloseIcon, isTrue);
  });
}
