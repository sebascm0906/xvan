class VisitFailReason {
  final int id;
  final String displayName;

  VisitFailReason({required this.id, required this.displayName});

  factory VisitFailReason.fromJson(Map<String, dynamic> json) {
    return VisitFailReason(
      id: json['id'],
      displayName: json['display_name'],
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is VisitFailReason &&
              runtimeType == other.runtimeType &&
              id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => displayName;
}
