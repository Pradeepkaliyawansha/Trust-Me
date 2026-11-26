import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/registration_request.dart';

part 'otp_challenge_model.freezed.dart';
part 'otp_challenge_model.g.dart';

@freezed
class OtpChallengeModel with _$OtpChallengeModel {
  const OtpChallengeModel._();

  const factory OtpChallengeModel({
    required String phone,
    required int otpExpiresInSeconds,
  }) = _OtpChallengeModel;

  factory OtpChallengeModel.fromJson(Map<String, dynamic> json) =>
      _$OtpChallengeModelFromJson(json);

  OtpChallenge toEntity() =>
      OtpChallenge(phone: phone, expiresInSeconds: otpExpiresInSeconds);
}
