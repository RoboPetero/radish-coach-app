enum AppErrorType {
  validation,
  network,
  permission,
  business,
  plugin,
  unknown,
}

class AppError {
  final AppErrorType type;
  final String message;
  final String? code;
  final Object? cause;
  final StackTrace? stackTrace;
  final Map<String, dynamic> context;

  const AppError({
    required this.type,
    required this.message,
    this.code,
    this.cause,
    this.stackTrace,
    this.context = const {},
  });

  factory AppError.validation(
    String message, {
    String? code,
    Map<String, dynamic> context = const {},
  }) {
    return AppError(
      type: AppErrorType.validation,
      message: message,
      code: code,
      context: context,
    );
  }

  factory AppError.network(
    String message, {
    String? code,
    Object? cause,
    StackTrace? stackTrace,
    Map<String, dynamic> context = const {},
  }) {
    return AppError(
      type: AppErrorType.network,
      message: message,
      code: code,
      cause: cause,
      stackTrace: stackTrace,
      context: context,
    );
  }

  factory AppError.business(
    String message, {
    String? code,
    Object? cause,
    Map<String, dynamic> context = const {},
  }) {
    return AppError(
      type: AppErrorType.business,
      message: message,
      code: code,
      cause: cause,
      context: context,
    );
  }

  factory AppError.permission(
    String message, {
    String? code,
    Object? cause,
    Map<String, dynamic> context = const {},
  }) {
    return AppError(
      type: AppErrorType.permission,
      message: message,
      code: code,
      cause: cause,
      context: context,
    );
  }

  factory AppError.unknown(
    String message, {
    String? code,
    Object? cause,
    StackTrace? stackTrace,
    Map<String, dynamic> context = const {},
  }) {
    return AppError(
      type: AppErrorType.unknown,
      message: message,
      code: code,
      cause: cause,
      stackTrace: stackTrace,
      context: context,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type.name,
      'message': message,
      'code': code,
      'cause': cause?.toString(),
      'context': context,
    };
  }
}
