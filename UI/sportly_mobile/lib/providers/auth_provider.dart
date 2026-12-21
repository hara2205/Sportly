import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/profile.dart';
import 'base_provider.dart';

class AuthProvider extends BaseProvider<Profile> {
  AuthProvider(http.Client client) : super(client, 'auth', Profile.fromJson);
  String? _token;
  @override
  String? get token => _token;
  Profile? profile;
  Uint8List? photo;
  String? notice;
  bool _closed = false;
  void _update() {
    if (!_closed) notifyListeners();
  }

  @override
  void expired() => _clear('Sesija je istekla. Prijavite se ponovo.');
  void _clear(String? message) {
    _token = null;
    profile = null;
    photo = null;
    notice = message;
    _update();
  }

  Future<void> login(String username, String password) async {
    final j = read(
      await send(
        'login',
        authenticated: false,
        method: 'POST',
        body: {'username': username.trim(), 'password': password},
      ),
    );
    if (j['role'] != 'Client') {
      throw const ApiError('Mobilna aplikacija je namijenjena klijentima.');
    }
    profile = Profile.fromJson(j['profile']);
    _token = j['token'];
    notice = null;
    _update();
    if (profile!.hasPhoto) {
      try {
        await _readPhoto();
      } on ApiError {
        return;
      }
    }
  }

  Future<void> register(Json data) async {
    await send(
      'register',
      method: 'POST',
      authenticated: false,
      body: {
        for (final k in [
          'firstName',
          'lastName',
          'username',
          'email',
          'password',
        ])
          k: data[k],
      },
    );
  }

  Future<void> requestCode(String email) async {
    await send(
      'login/email',
      method: 'POST',
      authenticated: false,
      body: {'email': email},
    );
  }

  Future<void> reset(String code, String password, String confirmation) async {
    await send(
      'reset-password',
      method: 'POST',
      authenticated: false,
      code: code,
      body: {'newPassword': password, 'confirmPassword': confirmation},
    );
  }

  Future<void> edit(Json fields) async {
    profile = decode(read(await send('me', method: 'PUT', body: fields)));
    _update();
  }

  Future<void> change(
    String current,
    String password,
    String confirmation,
  ) async {
    await send(
      'password',
      method: 'PUT',
      body: {
        'currentPassword': current,
        'newPassword': password,
        'confirmPassword': confirmation,
      },
    );
    _clear('Lozinka je promijenjena. Prijavite se ponovo.');
  }

  Future<void> _readPhoto() async {
    photo = (await send('me/photo')).bodyBytes;
    _update();
  }

  Future<void> updatePhoto(Uint8List? bytes) async {
    if (bytes == null) {
      await send('me/photo', method: 'DELETE');
      photo = null;
    } else {
      final png =
          bytes.length >= 8 &&
          bytes.first == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71;
      final jpg =
          bytes.length >= 3 &&
          bytes.first == 255 &&
          bytes[1] == 216 &&
          bytes[2] == 255;
      if (!png && !jpg) {
        throw const ApiError('Odaberite JPEG ili PNG fotografiju.');
      }
      final type = png ? 'png' : 'jpeg';
      await send(
        'me/photo',
        method: 'PUT',
        photo: http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'profile.$type',
          contentType: http.MediaType('image', type),
        ),
      );
      photo = bytes;
    }
    _update();
    profile = await getByPath('me');
    _update();
  }

  Future<void> logout() async {
    await send('logout', method: 'POST');
    _clear(null);
  }

  @override
  void dispose() {
    _closed = true;
    client.close();
    super.dispose();
  }
}
