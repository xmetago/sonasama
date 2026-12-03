/// Dava açılırken gelen kutusu rolü.
///
/// Grup adı mevki değildir. Davacı ve davalı kilitlenir; yargıçların
/// mevkii boş kalır, kartta yalnızca alınmamış standart mevkiler görünür.
class IncomingRoleAssignment {
  IncomingRoleAssignment._();

  static const String davaciRole = 'Davacı';
  static const String davaliRole = 'Davalı';

  static bool sameEmail(String a, String b) =>
      a.trim().toLowerCase() == b.trim().toLowerCase();

  static Map<String, dynamic> fields({
    required String recipientEmail,
    required String openerEmail,
    required String? defendantEmail,
    required String groupName,
  }) {
    final lockedDavaci = sameEmail(recipientEmail, openerEmail);
    final defendant = defendantEmail?.trim() ?? '';
    final lockedDavali =
        defendant.isNotEmpty && sameEmail(recipientEmail, defendant);
    if (lockedDavaci) {
      return {
        'grup': groupName,
        'mevkii': davaciRole,
        'userRole': davaciRole,
        'roleLocked': true,
      };
    }
    if (lockedDavali) {
      return {
        'grup': groupName,
        'mevkii': davaliRole,
        'userRole': davaliRole,
        'roleLocked': true,
      };
    }
    return {
      'grup': groupName,
      'roleLocked': false,
    };
  }
}
