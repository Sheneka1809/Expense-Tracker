class CategoryModel {
  int? id;
  String name;
  String? icon;
  String? color;

  CategoryModel({
    this.id,
    required this.name,
    this.icon,
    this.color,
  });

  // Convert from DB Map to Dart object
  factory CategoryModel.fromMap(Map<String, dynamic> json) => CategoryModel(
        id: json['id'],
        name: json['name'],
        icon: json['icon'],
        color: json['color'],
      );

  // Convert Dart object to DB Map
  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
      };
}
