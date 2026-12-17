class Category {
  final int id;
  final String name;
  final int count;
  const Category(this.id, this.name, this.count);

  factory Category.fromJson(Map<String, dynamic> j) => Category(j['id'], j['name'], j['count'] ?? 0);
}
