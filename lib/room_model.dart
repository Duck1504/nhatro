class Room {
  String id;
  String name;
  double price;
  String area;
  String imageUrl;
  String status;

  Room({
    required this.id,
    required this.name,
    required this.price,
    required this.area,
    required this.imageUrl,
    required this.status,
  });

  factory Room.fromMap(String id, Map<String, dynamic> data) {
    return Room(
      id: id,
      name: data['name'] ?? '',
      price: (data['price'] ?? 0).toDouble(),
      area: data['area'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      status: data['status'] ?? 'Còn trống',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
      'area': area,
      'imageUrl': imageUrl,
      'status': status,
    };
  }
}
