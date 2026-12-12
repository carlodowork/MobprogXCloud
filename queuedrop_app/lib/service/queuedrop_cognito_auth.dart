import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';

typedef JsonMap = Map<String, dynamic>;

class QueueDropCognitoAuth {
  QueueDropCognitoAuth({
    this.clientId = AppConfig.cognitoAppClientId,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final String clientId;
  final http.Client _httpClient;

  Uri get _endpoint => Uri.parse(AppConfig.cognitoEndpoint);

  static String usernameFor(String email) =>
      'qd_${sha256.convert(utf8.encode(email.trim().toLowerCase()))}';

  Future<JsonMap> signIn({
    required String username,
    required String password,
  }) {
    return _call('InitiateAuth', {
      'AuthFlow': 'USER_PASSWORD_AUTH',
      'ClientId': clientId,
      'AuthParameters': {'USERNAME': username, 'PASSWORD': password},
    });
  }

  Future<JsonMap> refreshSession({required String refreshToken}) {
    return _call('InitiateAuth', {
      'AuthFlow': 'REFRESH_TOKEN_AUTH',
      'ClientId': clientId,
      'AuthParameters': {'REFRESH_TOKEN': refreshToken},
    });
  }

  Future<JsonMap> signUp({required String email, required String password}) {
    return _call('SignUp', {
      'ClientId': clientId,
      'Username': usernameFor(email),
      'Password': password,
      'UserAttributes': [
        {'Name': 'email', 'Value': email},
      ],
    });
  }

  Future<JsonMap> confirmSignUp({
    required String email,
    required String code,
  }) {
    return _call('ConfirmSignUp', {
      'ClientId': clientId,
      'Username': usernameFor(email),
      'ConfirmationCode': code,
    });
  }

  Future<JsonMap> resendConfirmationCode({required String email}) {
    return _call('ResendConfirmationCode', {
      'ClientId': clientId,
      'Username': usernameFor(email),
    });
  }

  Future<bool> isEmailVerified({required String accessToken}) async {
    final response = await _call('GetUser', {'AccessToken': accessToken});
    final attributes = response['UserAttributes'];
    return attributes is List &&
        attributes.any((a) =>
            a is Map && a['Name'] == 'email_verified' && a['Value'] == 'true');
  }

  Future<JsonMap> sendEmailVerificationCode({required String accessToken}) {
    return _call('GetUserAttributeVerificationCode', {
      'AccessToken': accessToken,
      'AttributeName': 'email',
    });
  }

  Future<JsonMap> verifyEmail({
    required String accessToken,
    required String code,
  }) {
    return _call('VerifyUserAttribute', {
      'AccessToken': accessToken,
      'AttributeName': 'email',
      'Code': code,
    });
  }

  Future<JsonMap> _call(String action, JsonMap body) async {
    if (clientId.isEmpty) {
      throw CognitoAuthException('The Cognito app client ID is not configured.', const {});
    }
    try {
      final response = await _httpClient
          .post(
            _endpoint,
            headers: {
              'Content-Type': 'application/x-amz-json-1.1',
              'X-Amz-Target': 'AWSCognitoIdentityProviderService.$action',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      return _parseResponse(response);
    } on SocketException {
      throw CognitoAuthException(
        'No internet connection. Check your network and try again.',
        const {},
      );
    } on http.ClientException {
      throw CognitoAuthException(
        'No internet connection. Check your network and try again.',
        const {},
      );
    } on TimeoutException {
      throw CognitoAuthException('The request timed out. Please try again.', const {});
    }
  }

  JsonMap _parseResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    } on FormatException {
      decoded = <String, dynamic>{};
    }

    final data = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{'response': decoded};

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = data['message'] ??
          data['Message'] ??
          data['__type'] ??
          'Cognito request failed (${response.statusCode}).';
      throw CognitoAuthException(message.toString(), data);
    }

    return data;
  }

  void close() => _httpClient.close();
}

class CognitoAuthException implements Exception {
  CognitoAuthException(this.message, this.response);

  final String message;
  final JsonMap response;

  String get code {
    final type = response['__type'];
    if (type is! String) return '';
    final hash = type.lastIndexOf('#');
    return hash >= 0 ? type.substring(hash + 1) : type;
  }

  @override
  String toString() => 'CognitoAuthException: $message';
}
