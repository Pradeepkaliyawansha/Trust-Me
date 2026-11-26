import '../../core/errors/app_exception.dart';

class SubmitState {
  const SubmitState({this.isSubmitting = false, this.error});

  final bool isSubmitting;
  final AppException? error;
}
