enum QueueStructure { multiple, single }


class RoomDraft {
  RoomDraft({this.name = '', this.minutes = 15});

  String name;
  int minutes;
}

class OwnerSetupDraft {
  String businessName = '';
  String businessType = '';
  String businessAddress = '';
  String contactNumber = '';
  String branchName = '';
  QueueStructure structure = QueueStructure.multiple;
  final List<RoomDraft> rooms = [RoomDraft()];

  /// Request body for POST /v1/owner/onboarding (multi-room form).
  Map<String, dynamic> toPayload() => {
        'businessName': businessName.trim(),
        'businessType': businessType.trim(),
        'businessAddress': businessAddress.trim(),
        'contactNumber': contactNumber.trim(),
        'branchName': branchName.trim(),
        'rooms': [
          for (final room in rooms)
            {
              'roomName': room.name.trim(),
              'services': [
                {
                  'name': room.name.trim(),
                  'averageDurationMinutes': room.minutes,
                },
              ],
            },
        ],
      };
}
