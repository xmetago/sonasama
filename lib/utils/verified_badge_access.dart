/// WhoBoom logosuna uzun basınca mavi tik yönetimi.
///
/// Yayın derlemesinde kapalıdır. Debug'da yalnızca admin açabilir.
/// Yayın yöneticileri mavi tiki admin sayfasından yönetir.
bool canLongPressVerifiedManager({
  required bool debugMode,
  required bool isAdmin,
}) {
  return debugMode && isAdmin;
}
