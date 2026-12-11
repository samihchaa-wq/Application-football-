import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/season_wrapped/data/wrapped_music.dart';

void main() {
  test('AS Grinta a son morceau, les autres clubs la piste commune', () {
    expect(WrappedMusic.assetFor('AS Grinta'), WrappedMusic.asGrintaAssetPath);
    expect(WrappedMusic.assetFor('  as GRINTA 2 '),
        WrappedMusic.asGrintaAssetPath);
    expect(WrappedMusic.assetFor('FC Tests'), WrappedMusic.assetPath);
  });
}
