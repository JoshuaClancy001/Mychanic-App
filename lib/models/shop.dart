import 'enums.dart';

class Shop {
  final String id;
  final String name;
  final String? slug;
  final String address;
  final String city;
  final String state;
  final String zipCode;
  final String country;
  final String? phoneNumber;
  final String? email;
  final String? website;
  final ShopStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? logoUrl;
  final Map<String, dynamic>? settings;
  final bool subscriptionActive;

  const Shop({
    required this.id,
    required this.name,
    this.slug,
    required this.address,
    required this.city,
    required this.state,
    required this.zipCode,
    required this.country,
    this.phoneNumber,
    this.email,
    this.website,
    this.status = ShopStatus.active,
    required this.createdAt,
    required this.updatedAt,
    this.logoUrl,
    this.settings,
    this.subscriptionActive = true,
  });

  String get fullAddress => '$address, $city, $state $zipCode, $country';
  String get shortAddress => '$city, $state';
  String get displayName => name;

  bool get isActive => status == ShopStatus.active;
  bool get isSuspended => status == ShopStatus.suspended;
  bool get isPending => status == ShopStatus.pending;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'address': address,
      'city': city,
      'state': state,
      'zip_code': zipCode,
      'country': country,
      'phone_number': phoneNumber,
      'email': email,
      'website': website,
      'status': status.toJson(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'logo_url': logoUrl,
      'settings': settings,
      'subscription_active': subscriptionActive,
    };
  }

  factory Shop.fromJson(Map<String, dynamic> json) {
    return Shop(
      id: json['id'] as String,
      name: json['name'] as String,
      slug: json['slug'] as String?,
      address: json['address'] as String,
      city: json['city'] as String,
      state: json['state'] as String,
      zipCode: json['zip_code'] as String,
      country: json['country'] as String,
      phoneNumber: json['phone_number'] as String?,
      email: json['email'] as String?,
      website: json['website'] as String?,
      status: ShopStatus.fromJson(json['status'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      logoUrl: json['logo_url'] as String?,
      settings: json['settings'] as Map<String, dynamic>?,
      subscriptionActive: json['subscription_active'] as bool? ?? true,
    );
  }

  Shop copyWith({
    String? id,
    String? name,
    String? slug,
    String? address,
    String? city,
    String? state,
    String? zipCode,
    String? country,
    String? phoneNumber,
    String? email,
    String? website,
    ShopStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? logoUrl,
    Map<String, dynamic>? settings,
    bool? subscriptionActive,
  }) {
    return Shop(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      zipCode: zipCode ?? this.zipCode,
      country: country ?? this.country,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      website: website ?? this.website,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      logoUrl: logoUrl ?? this.logoUrl,
      settings: settings ?? this.settings,
      subscriptionActive: subscriptionActive ?? this.subscriptionActive,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Shop && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'Shop(id: $id, name: $name, status: ${status.toJson()})';
  }
}

