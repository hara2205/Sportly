typedef Json = Map<String, dynamic>;

class Profile {
  final String username, email, first, last;
  final num? min, max;
  final bool hasPhoto;
  Profile.fromJson(Json j)
    : username = j['username'],
      email = j['email'],
      first = j['firstName'],
      last = j['lastName'],
      min = j['minPrice'],
      max = j['maxPrice'],
      hasPhoto = j['photoPath'] != null;
}

class ApiError implements Exception {
  final String message;
  const ApiError(this.message);
  @override
  String toString() => message;
}
