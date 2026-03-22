import 'package:radish_coach_app/core/error/app_error.dart';

abstract class AppResult<T> {
  final String traceId;

  const AppResult({required this.traceId});

  bool get isSuccess => this is AppSuccess<T>;

  bool get isFailure => this is AppFailure<T>;

  R when<R>({
    required R Function(AppSuccess<T> success) onSuccess,
    required R Function(AppFailure<T> failure) onFailure,
  }) {
    if (this is AppSuccess<T>) {
      return onSuccess(this as AppSuccess<T>);
    }
    return onFailure(this as AppFailure<T>);
  }
}

class AppSuccess<T> extends AppResult<T> {
  final T data;

  const AppSuccess({
    required this.data,
    required super.traceId,
  });
}

class AppFailure<T> extends AppResult<T> {
  final AppError error;

  const AppFailure({
    required this.error,
    required super.traceId,
  });
}
