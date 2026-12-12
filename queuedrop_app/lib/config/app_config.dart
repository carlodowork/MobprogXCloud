class AppConfig {
  AppConfig._();

  static const String apiHost =
      'fkjfsfk8x3.execute-api.ap-southeast-1.amazonaws.com';
  static const String stagePrefix = '/dev';

  static const String awsRegion = 'ap-southeast-1';
  static const String cognitoAppClientId = '6fd0sfhrq131cra7d77moq7dn0';
  static const String cognitoEndpoint =
      'https://cognito-idp.ap-southeast-1.amazonaws.com/';

  static const String guestSessionsPath = '$stagePrefix/v1/guest/sessions';
  static const String ownerMePath = '$stagePrefix/v1/owner/me';
  static const String ownerOnboardingPath = '$stagePrefix/v1/owner/onboarding';

  static String roomByCodePath(String joinCode) =>
      '$stagePrefix/v1/rooms/code/$joinCode';
  static String roomServicesPath(String roomId) =>
      '$stagePrefix/v1/rooms/$roomId/services';
  static String roomPublicPath(String roomId) =>
      '$stagePrefix/v1/rooms/$roomId/public';
  static String roomTicketsPath(String roomId) =>
      '$stagePrefix/v1/rooms/$roomId/tickets';
  static String roomActiveTicketPath(String roomId) =>
      '$stagePrefix/v1/rooms/$roomId/tickets/active';
  static String callNextPath(String roomId) =>
      '$stagePrefix/v1/rooms/$roomId/call-next';

  static String ticketDetailsPath(String ticketId) =>
      '$stagePrefix/v1/tickets/$ticketId';
  static String ticketLeavePath(String ticketId) =>
      '$stagePrefix/v1/tickets/$ticketId/leave';
  static String startTicketPath(String ticketId) =>
      '$stagePrefix/v1/tickets/$ticketId/start';
  static String completeTicketPath(String ticketId) =>
      '$stagePrefix/v1/tickets/$ticketId/complete';
  static String noShowTicketPath(String ticketId) =>
      '$stagePrefix/v1/tickets/$ticketId/no-show';
}
