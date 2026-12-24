import 'package:flutter_test/flutter_test.dart';
import 'package:zhuanqiandazi/ui/features/conversation/views/cards/notice_cards.dart';

/// 实名卡认证通过后脱敏显示：姓名只露最后一个字，证件号露前 3 后 4（2026-12-09 用户定）。
void main() {
  test('姓名只露最后一个字', () {
    expect(maskName('王磊'), '*磊');
    expect(maskName('欧阳娜娜'), '***娜');
    expect(maskName('李'), '*');
    expect(maskName(''), '');
  });

  test('证件号露前 3 位和后 4 位', () {
    expect(maskIdCard('310101199001011234'), '310***********1234');
    expect(maskIdCard('31010119900101123X'), '310***********123X');
    expect(maskIdCard('1234'), '****');
    expect(maskIdCard(''), '');
  });
}
