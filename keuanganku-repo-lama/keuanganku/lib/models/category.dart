enum TransactionType { income, expense }

class CategoryModel {
  final int? id;
  final String name;
  final TransactionType type;
  final String icon;
  final int color;
  final int? parentId;

  const CategoryModel({
    this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    this.parentId,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type.name,
        'icon': icon,
        'color': color,
        'parent_id': parentId,
      };

  factory CategoryModel.fromMap(Map<String, Object?> map) => CategoryModel(
        id: map['id'] as int?,
        name: map['name'] as String,
        type: TransactionType.values.byName(map['type'] as String),
        icon: map['icon'] as String,
        color: map['color'] as int,
        parentId: map['parent_id'] as int?,
      );
}
