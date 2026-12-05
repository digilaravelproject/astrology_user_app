import 'package:astro_user/core/services/network/response_model.dart';
import 'package:astro_user/features/profile/data/datasources/profile_service.dart';
import 'package:astro_user/features/profile/domain/usecases/submit_contact_us_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProfileService implements ProfileService {
  String? capturedName;
  String? capturedEmail;
  String? capturedPhone;
  String? capturedMessage;

  @override
  Future<ResponseModel> submitContactUs({
    required String name,
    required String email,
    required String phone,
    required String message,
  }) async {
    capturedName = name;
    capturedEmail = email;
    capturedPhone = phone;
    capturedMessage = message;
    return const ResponseModel(
      isSuccess: true,
      statusCode: 200,
      message:
          'Thank you for contacting us. We have received your query and will get back to you soon.',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeProfileService fakeService;
  late SubmitContactUsUseCase useCase;

  setUp(() {
    fakeService = _FakeProfileService();
    useCase = SubmitContactUsUseCase(fakeService);
  });

  test('rejects invalid input before calling service', () async {
    final emptyName = await useCase.execute(
      name: '   ',
      email: 'rahul@example.com',
      phone: '9876543210',
      message: 'Help needed',
    );
    expect(emptyName.isSuccess, isFalse);
    expect(emptyName.statusCode, 422);

    final badEmail = await useCase.execute(
      name: 'Rahul Sharma',
      email: 'not-an-email',
      phone: '9876543210',
      message: 'Help needed',
    );
    expect(badEmail.isSuccess, isFalse);
    expect(badEmail.statusCode, 422);

    final longPhone = await useCase.execute(
      name: 'Rahul Sharma',
      email: 'rahul@example.com',
      phone: '123456789012345678901',
      message: 'Help needed',
    );
    expect(longPhone.isSuccess, isFalse);
    expect(longPhone.statusCode, 422);

    final emptyMsg = await useCase.execute(
      name: 'Rahul Sharma',
      email: 'rahul@example.com',
      phone: '9876543210',
      message: '',
    );
    expect(emptyMsg.isSuccess, isFalse);
    expect(emptyMsg.statusCode, 422);
    expect(fakeService.capturedName, isNull);
  });

  test('trims inputs and forwards valid request to ProfileService', () async {
    final res = await useCase.execute(
      name: ' Rahul Sharma ',
      email: ' rahul@example.com ',
      phone: ' 9876543210 ',
      message: ' Need kundli consultation info ',
    );

    expect(res.isSuccess, isTrue);
    expect(res.statusCode, 200);
    expect(fakeService.capturedName, 'Rahul Sharma');
    expect(fakeService.capturedEmail, 'rahul@example.com');
    expect(fakeService.capturedPhone, '9876543210');
    expect(fakeService.capturedMessage, 'Need kundli consultation info');
  });
}
