import 'package:webinar/app/models/profile_model.dart';
import 'package:webinar/app/models/user_model.dart';

num? _cartNumber(dynamic value) {
  if (value == null) return null;
  final number = value is num ? value : num.tryParse(value.toString());
  if (number == null || !number.isFinite) {
    throw const FormatException('Invalid cart amount');
  }
  return number;
}

class CartModel {
  List<Items>? items;
  Amounts? amounts;
  var totalCashbackAmount;
  UserGroup? userGroup;

  CartModel({this.items, this.amounts});

  CartModel.fromJson(Map<String, dynamic> json) {
    if (json['items'] != null) {
      items = <Items>[];
      json['items'].forEach((v) {
        items!.add(Items.fromJson(v));
      });
    }
    totalCashbackAmount = _cartNumber(json['totalCashbackAmount']);
    amounts = json['amounts'] != null ? Amounts.fromJson(json['amounts']) : null;
    userGroup = json['user_group'] != null ? UserGroup.fromJson(json['user_group']) : null;
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    if (items != null) {
      data['items'] = items!.map((v) => v.toJson()).toList();
    }
    if (amounts != null) {
      data['amounts'] = amounts!.toJson();
    }
    return data;
  }
}

class Items {
  int? id;
  String? type;
  String? image;
  String? title;
  String? teacherName;
  String? rate;
  String? day;
  String? timezone;
  num? price;
  num? discount;
  int? quantity;
  Time? time;
  Time? timeUser;

  Items(
      {this.id,
      this.type,
      this.image,
      this.title,
      this.teacherName,
      this.rate,
      this.price,
      this.discount,
      this.quantity});

  Items.fromJson(Map<String, dynamic> json) {
    id = _cartNumber(json['id'])?.toInt();
    type = json['type'];
    image = json['image'];
    title = json['title'];
    day = json['day'];
    timezone = json['timezone'];
    teacherName = json['teacher_name'];
    rate = json['rate']?.toString();
    price = _cartNumber(json['price']);
    discount = _cartNumber(json['discountPrice']);
    quantity = _cartNumber(json['quantity'])?.toInt();
    time = json['time'] != null ? Time.fromJson(json['time']) : null;
    timeUser = json['time_user'] != null ? Time.fromJson(json['time_user']) : null;
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['type'] = type;
    data['image'] = image;
    data['title'] = title;
    data['teacher_name'] = teacherName;
    data['rate'] = rate;
    data['price'] = price;
    data['discountPrice'] = discount;
    data['quantity'] = quantity;
    data['time_user'] = timeUser;
    return data;
  }
}

class Amounts {
  var subTotal;
  var totalDiscount;
  dynamic tax;
  var taxPrice;
  var commission;
  var commissionPrice;
  var total;
  var productDeliveryFee;
  bool? taxIsDifferent;

  Amounts(
      {this.subTotal,
      this.totalDiscount,
      this.tax,
      this.taxPrice,
      this.commission,
      this.commissionPrice,
      this.total,
      this.productDeliveryFee,
      this.taxIsDifferent});

  Amounts.fromJson(Map<String, dynamic> json) {
    subTotal = _cartNumber(json['sub_total']);
    totalDiscount = _cartNumber(json['total_discount']);
    tax = _cartNumber(json['tax']);
    taxPrice = _cartNumber(json['tax_price']);
    commission = _cartNumber(json['commission']);
    commissionPrice = _cartNumber(json['commission_price']);
    total = _cartNumber(json['total']);
    productDeliveryFee = _cartNumber(json['product_delivery_fee']);
    taxIsDifferent = json['tax_is_different'] == true ||
        json['tax_is_different'] == 1 || json['tax_is_different'] == '1';
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['sub_total'] = subTotal;
    data['total_discount'] = totalDiscount;
    data['tax'] = tax;
    data['tax_price'] = taxPrice;
    data['commission'] = commission;
    data['commission_price'] = commissionPrice;
    data['total'] = total;
    data['product_delivery_fee'] = productDeliveryFee;
    data['tax_is_different'] = taxIsDifferent;
    return data;
  }
}