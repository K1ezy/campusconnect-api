class ApiResponse<T> {
  final T data;
  final String? message;
  final int? total;
  final int? lastPage;

  const ApiResponse({
    required this.data,
    this.message,
    this.total,
    this.lastPage,
  });
}
