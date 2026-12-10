import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart';
import 'package:webinar/app/models/cart_model.dart';
import 'package:webinar/app/models/checkout_model.dart';
import 'package:webinar/app/providers/user_provider.dart';
import 'package:webinar/common/components.dart';
import 'package:webinar/common/utils/app_text.dart';
import 'package:webinar/common/utils/error_handler.dart';
import 'package:webinar/locator.dart';

import '../../../common/enums/error_enum.dart';
import '../../../common/utils/constants.dart';
import '../../../common/utils/http_handler.dart';

class CartService {
  static Future<CartModel?> getCart() async {
    try {
      String url = '${Constants.baseUrl}panel/cart/list';
      Response res =
          await httpGetWithToken(url, isRedirectingStatusCode: false);
      var jsonResponse = jsonDecode(res.body);
      debugPrint("get cart response ==========> ${res.body}");
      if (jsonResponse['success']) {
        final cart = CartModel.fromJson(jsonResponse['data']?['cart'] ?? {});
        if ((cart.items?.isNotEmpty ?? false) &&
            (cart.amounts?.total == null || cart.amounts?.subTotal == null ||
             cart.items!.any((item) => item.price == null))) {
          throw const FormatException('Missing cart pricing');
        }
        locator<UserProvider>().setCartData(cart);
        return cart;
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return null;
      }
    } catch (e) {
      debugPrint("get cart response ==========> error");
      debugPrint("get cart response ==========> ${e.toString()}");
      return null;
    }
  }

  static Future<String?> webCheckout() async {
    try {
      String url = '${Constants.baseUrl}panel/cart/web_checkout';

      Response res =
          await httpPostWithToken(url, {}, isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        return jsonResponse['data']['link'];
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Future<String?> webCheckoutV2() async {
    try {
      String url = '${Constants.baseUrl}panel/cart/web_checkout_v2';

      Response res =
          await httpPostWithToken(url, {}, isRedirectingStatusCode: false);
      debugPrint("response from checkout api v2 ==========> ${res.body}");
      var jsonResponse = jsonDecode(res.body);
      debugPrint(
          "response from checkout api v2 jsonResponse ==========> $jsonResponse");
      if (jsonResponse['success']) {
        return jsonResponse['data']['link'];
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Future validateCoupon(String coupon) async {
    try {
      String url = '${Constants.baseUrl}panel/cart/coupon/validate';

      Response res = await httpPostWithToken(url, {"coupon": coupon},
          isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        return {
          'amount': Amounts.fromJson(jsonResponse['data']['amounts']),
          'discount_id': jsonResponse['data']['discount']['id']
        };
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Future<bool> store(int courseId, int ticketId) async {
    try {
      String url = '${Constants.baseUrl}panel/cart/store';

      Response res = await httpPostWithToken(url,
          {"webinar_id": courseId.toString(), "ticket_id": ticketId.toString()},
          isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        await getCart();
        showSnackBar(ErrorEnum.success, appText.successAddToCartDesc);
        return true;
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  static Future<dynamic> payRequest(int gatewayId, int orderId) async {
    try {
      String url = '${Constants.baseUrl}panel/payments/request';

      Response res = await httpPostWithToken(url,
          {"gateway_id": gatewayId.toString(), "order_id": orderId.toString()},
          isRedirectingStatusCode: false);

      var jsonResponse;
      try {
        jsonResponse = jsonDecode(res.body.toString());
      } catch (e) {}

      // print(res.statusCode);
      print(res.body);

      if (jsonResponse?['success'] ?? true) {
        return res.body;
      } else {
        ErrorHandler().showError(ErrorEnum.error, jsonResponse);
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Future<bool> credit(int orderId) async {
    try {
      String url = '${Constants.baseUrl}panel/payments/credit';

      Response res = await httpPostWithToken(
          url,
          {
            "order_id": orderId.toString(),
          },
          isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        return true;
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  static Future<bool> subscribeApplay(int courseId) async {
    try {
      String url = '${Constants.baseUrl}panel/subscribe/apply';

      Response res = await httpPostWithToken(
          url,
          {
            "webinar_id": courseId.toString(),
          },
          isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        return true;
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  static Future<bool> add(
      String itemId, String itemName, String? specifications, {int? ticketId}) async {
    try {
      String url = '${Constants.baseUrl}panel/cart';

      final String safeItemName =
          itemName.trim().isNotEmpty ? itemName.trim() : 'product';
      final String safeSpecifications = specifications ?? '';

      Response res = await httpPostWithToken(
        url,
        {
          "item_id": itemId,
          "item_name": safeItemName,
          "specifications": safeSpecifications,
          "quantity": "1",
          if (ticketId != null) "ticket_id": ticketId.toString()
        },
        isRedirectingStatusCode: false,
      );

      debugPrint(
        "add cart response ==========> status: ${res.statusCode} | body: ${res.body}",
      );

      final dynamic jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success'] == true) {
        // Wait until the cart/provider is refreshed so the basket count and
        // Cart page update immediately after adding the book.
        await getCart();
        showSnackBar(ErrorEnum.success, appText.successAddToCartDesc);
        return true;
      } else {
        ErrorHandler().showError(
          ErrorEnum.error,
          jsonResponse,
          readMessage: true,
        );
        return false;
      }
    } catch (e, stackTrace) {
      debugPrint("add cart response ==========> error: $e");
      debugPrintStack(stackTrace: stackTrace);
      showSnackBar(
        ErrorEnum.error,
        'Unable to add item to cart',
        desc: 'Please try again.',
      );
      return false;
    }
  }

  static Future<bool> deleteCourse(int id) async {
    try {
      String url = '${Constants.baseUrl}panel/cart/$id';

      Response res =
          await httpDeleteWithToken(url, {}, isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        return true;
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  static Future<CheckoutModel?> checkout() async {
    try {
      String url = '${Constants.baseUrl}panel/cart/checkout';

      Response res =
          await httpPostWithToken(url, {}, isRedirectingStatusCode: false);

      var jsonResponse = jsonDecode(res.body);

      if (jsonResponse['success']) {
        return CheckoutModel.fromJson(jsonResponse['data']);
      } else {
        ErrorHandler()
            .showError(ErrorEnum.error, jsonResponse, readMessage: true);
        return null;
      }
    } catch (e) {
      return null;
    }
  }
}
